// Security-rules tests for ../firestore.rules.
//
// Run from the project root (needs Java; see README "Firestore rules tests"):
//   npm install --prefix firestore-tests
//   firebase emulators:exec --only firestore "npm test --prefix firestore-tests"

import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  deleteDoc,
  doc,
  collection,
  getDoc,
  getDocs,
  query,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
  where,
  writeBatch,
} from 'firebase/firestore';

let env;

// Signed-in users have a verified email unless a test says otherwise: the
// social rules require it (see verified() in firestore.rules).
const db = (uid, { verified = true } = {}) =>
  env.authenticatedContext(uid, { email_verified: verified }).firestore();
const unverifiedDb = (uid) => db(uid, { verified: false });

/** Writes profiles/{uid} and claims usernames/{username} in one batch. */
function claim(uid, username, { release } = {}) {
  const firestore = db(uid);
  const batch = writeBatch(firestore);
  batch.set(doc(firestore, `profiles/${uid}`), {
    uid,
    username,
    displayName: uid.toUpperCase(),
    updatedAt: serverTimestamp(),
  });
  batch.set(doc(firestore, `usernames/${username}`), { uid });
  if (release) batch.delete(doc(firestore, `usernames/${release}`));
  return batch.commit();
}

function follow(followerUid, followeeUid, id = `${followerUid}_${followeeUid}`) {
  return setDoc(doc(db(followerUid), `follows/${id}`), {
    followerId: followerUid,
    followeeId: followeeUid,
    createdAt: serverTimestamp(),
  });
}

/** A document as MediaEntry.toMap() writes it (minus 'id'). */
function mediaDoc(overrides = {}) {
  return {
    type: 'book',
    title: 'Dune',
    creator: 'Frank Herbert',
    image_path: null,
    image_url: '',
    genre: 'Science fiction',
    release_year: 1965,
    total_pages: 412,
    pages_read: 10,
    duration_minutes: 0,
    synopsis: '',
    total_seasons: 0,
    total_episodes: 0,
    current_season: 1,
    current_episode: 0,
    status: 'currentlyReading',
    rating: 4.5,
    notes: '',
    visibility: 'private',
    started_at: 1700000000000,
    completed_at: null,
    created_at: 1700000000000,
    updated_at: 1700000001000,
    ...overrides,
  };
}

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-myshelf-rules',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});

beforeEach(() => env.clearFirestore());

after(() => env.cleanup());

describe('profiles and usernames', () => {
  test('a user can create a profile together with its username', async () => {
    await assertSucceeds(claim('alice', 'alice_reads'));
    await assertSucceeds(getDoc(doc(db('bob'), 'profiles/alice')));
  });

  test('a username cannot be taken twice', async () => {
    await claim('alice', 'reader');
    await assertFails(claim('bob', 'reader'));
  });

  test('a profile needs a matching username claim', async () => {
    await assertFails(
      setDoc(doc(db('alice'), 'profiles/alice'), {
        uid: 'alice',
        username: 'alice',
        displayName: 'Alice',
        updatedAt: serverTimestamp(),
      }),
    );
  });

  test('invalid usernames are rejected', async () => {
    await assertFails(claim('alice', 'Al'));
    await assertFails(claim('alice', 'has space'));
    await assertFails(claim('alice', 'UPPER'));
  });

  test('nobody can write another user profile', async () => {
    const firestore = db('mallory');
    const batch = writeBatch(firestore);
    batch.set(doc(firestore, 'profiles/alice'), {
      uid: 'alice',
      username: 'alice',
      displayName: 'Hacked',
      updatedAt: serverTimestamp(),
    });
    batch.set(doc(firestore, 'usernames/alice'), { uid: 'alice' });
    await assertFails(batch.commit());
  });

  test('renaming releases the old username for others', async () => {
    await claim('alice', 'old_name');
    await assertSucceeds(claim('alice', 'new_name', { release: 'old_name' }));
    await assertSucceeds(claim('bob', 'old_name'));
  });

  test('a username cannot be released while still in use', async () => {
    await claim('alice', 'alice');
    await assertFails(deleteDoc(doc(db('alice'), 'usernames/alice')));
    await assertFails(deleteDoc(doc(db('bob'), 'usernames/alice')));
  });

  test('signed-out visitors cannot read profiles', async () => {
    await claim('alice', 'alice');
    await assertFails(
      getDoc(doc(env.unauthenticatedContext().firestore(), 'profiles/alice')),
    );
  });
});

describe('follows', () => {
  beforeEach(async () => {
    await claim('alice', 'alice');
    await claim('bob', 'bob');
  });

  test('a user can follow and unfollow someone with a profile', async () => {
    await assertSucceeds(follow('alice', 'bob'));
    await assertSucceeds(getDoc(doc(db('carol'), 'follows/alice_bob')));
    await assertSucceeds(deleteDoc(doc(db('alice'), 'follows/alice_bob')));
  });

  test('you cannot follow yourself', async () => {
    await assertFails(follow('alice', 'alice'));
  });

  test('you cannot follow someone without a profile', async () => {
    await assertFails(follow('alice', 'ghost'));
  });

  test('you cannot follow on behalf of someone else', async () => {
    await assertFails(
      setDoc(doc(db('mallory'), 'follows/alice_bob'), {
        followerId: 'alice',
        followeeId: 'bob',
        createdAt: serverTimestamp(),
      }),
    );
  });

  test('the document id must be follower_followee', async () => {
    await assertFails(follow('alice', 'bob', 'alice_somebody'));
  });

  test('you cannot remove someone else follow', async () => {
    await follow('alice', 'bob');
    await assertFails(deleteDoc(doc(db('bob'), 'follows/alice_bob')));
  });
});

describe('shelves', () => {
  test('a private shelf is only readable by its owner', async () => {
    await env.withSecurityRulesDisabled((context) =>
      setDoc(doc(context.firestore(), 'users/alice/media/m1'), { title: 'Dune' }),
    );
    await assertSucceeds(getDoc(doc(db('alice'), 'users/alice/media/m1')));
    await assertFails(getDoc(doc(db('bob'), 'users/alice/media/m1')));
  });

  test('deleting a public copy that does not exist is allowed', async () => {
    await assertSucceeds(deleteDoc(doc(db('alice'), 'public_media/alice_m1')));
  });

  test('you cannot delete someone else public copy', async () => {
    await env.withSecurityRulesDisabled((context) =>
      setDoc(doc(context.firestore(), 'public_media/alice_m1'), {
        owner_id: 'alice',
        title: 'Dune',
      }),
    );
    await assertFails(deleteDoc(doc(db('bob'), 'public_media/alice_m1')));
  });

  test('a private save batch (no public copy) succeeds', async () => {
    const firestore = db('alice');
    const batch = writeBatch(firestore);
    batch.set(doc(firestore, 'users/alice/media/m1'), mediaDoc({ visibility: 'private' }));
    await assertSucceeds(batch.commit());
  });
});

describe('public_media', () => {
  /** The document FirestoreMediaRepository._publicCopy() writes. */
  const publicCopy = (ownerId, overrides = {}) => ({
    owner_id: ownerId,
    type: 'book',
    title: 'Dune',
    creator: 'Frank Herbert',
    image_url: 'https://example.test/dune.jpg',
    genre: 'Science fiction',
    release_year: 1965,
    duration_minutes: 0,
    synopsis: 'Spice.',
    total_seasons: 0,
    total_episodes: 0,
    shared_at: serverTimestamp(),
    ...overrides,
  });

  const publicDoc = (uid, key) => doc(db(uid), `public_media/${key}`);

  const seedAlicePublicCopy = () =>
    env.withSecurityRulesDisabled((context) =>
      setDoc(doc(context.firestore(), 'public_media/alice_m1'), {
        ...publicCopy('alice'),
        shared_at: Timestamp.now(),
      }),
    );

  // ---- Positive ----------------------------------------------------------

  test('a user can create a public copy under their own uid', async () => {
    await assertSucceeds(setDoc(publicDoc('alice', 'alice_m1'), publicCopy('alice')));
  });

  test('an auto-generated entry id is an accepted key', async () => {
    await assertSucceeds(
      setDoc(
        publicDoc('alice', 'alice_Xy7Qp2LmN9aBcD3eF4gH'),
        publicCopy('alice', { type: 'series', total_seasons: 3, total_episodes: 24 }),
      ),
    );
  });

  test('a missing release year (null) is accepted', async () => {
    await assertSucceeds(
      setDoc(publicDoc('alice', 'alice_m1'), publicCopy('alice', { release_year: null })),
    );
  });

  test('the app save batch (private entry + public copy) succeeds', async () => {
    const firestore = db('alice');
    const batch = writeBatch(firestore);
    batch.set(doc(firestore, 'users/alice/media/m1'), mediaDoc({ visibility: 'public' }));
    batch.set(doc(firestore, 'public_media/alice_m1'), publicCopy('alice'));
    await assertSucceeds(batch.commit());
  });

  test('the owner can update their own public copy', async () => {
    await seedAlicePublicCopy();
    await assertSucceeds(
      setDoc(publicDoc('alice', 'alice_m1'), publicCopy('alice', { title: 'Dune Messiah' })),
    );
  });

  // ---- Negative: ownership -----------------------------------------------

  test('user A cannot create a public copy in user B namespace', async () => {
    await assertFails(setDoc(publicDoc('bob', 'alice_m1'), publicCopy('bob')));
    await assertFails(setDoc(publicDoc('bob', 'alice_m1'), publicCopy('alice')));
  });

  test('owner_id must be the signed-in user', async () => {
    await assertFails(setDoc(publicDoc('alice', 'alice_m1'), publicCopy('bob')));
  });

  test('a manipulated entry key is rejected', async () => {
    for (const key of [
      'alice',          // no entry id
      'alice_',         // empty entry id
      'alicex_m1',      // uid prefix of another account
      'xalice_m1',      // uid not at the start
      'm1_alice',       // swapped order
      'alice_m1.x',     // characters an auto id never has
      `alice_${'a'.repeat(129)}`, // longer than any entry id
    ]) {
      await assertFails(setDoc(publicDoc('alice', key), publicCopy('alice')));
    }
  });

  test('another user cannot take over an existing public copy', async () => {
    await seedAlicePublicCopy();
    await assertFails(setDoc(publicDoc('bob', 'alice_m1'), publicCopy('bob')));
    await assertFails(setDoc(publicDoc('bob', 'alice_m1'), publicCopy('alice')));
    await assertFails(updateDoc(publicDoc('bob', 'alice_m1'), { title: 'Hacked' }));
  });

  test('the owner cannot hand a public copy to someone else', async () => {
    await seedAlicePublicCopy();
    await assertFails(setDoc(publicDoc('alice', 'alice_m1'), publicCopy('bob')));
  });

  test('squatting is blocked, so the owner can still share the entry later', async () => {
    // Before the fix, bob could create alice_m1 with owner_id bob, and
    // alice's own save batch was then rejected forever.
    await assertFails(setDoc(publicDoc('bob', 'alice_m1'), publicCopy('bob')));
    await assertSucceeds(setDoc(publicDoc('alice', 'alice_m1'), publicCopy('alice')));
  });

  test('signed-out visitors cannot create, update or read public copies', async () => {
    await seedAlicePublicCopy();
    const anonymous = env.unauthenticatedContext().firestore();
    await assertFails(setDoc(doc(anonymous, 'public_media/alice_m2'), publicCopy('alice')));
    await assertFails(setDoc(doc(anonymous, 'public_media/alice_m1'), publicCopy('alice')));
    await assertFails(getDoc(doc(anonymous, 'public_media/alice_m1')));
  });

  // ---- Negative: shared_at -----------------------------------------------

  test('shared_at must be the server time of the write', async () => {
    const future = Timestamp.fromMillis(Date.now() + 365 * 24 * 60 * 60 * 1000);
    const past = Timestamp.fromMillis(Date.now() - 365 * 24 * 60 * 60 * 1000);
    await assertFails(
      setDoc(publicDoc('alice', 'alice_m1'), publicCopy('alice', { shared_at: future })),
    );
    await assertFails(
      setDoc(publicDoc('alice', 'alice_m1'), publicCopy('alice', { shared_at: past })),
    );
    await assertFails(
      setDoc(publicDoc('alice', 'alice_m1'), publicCopy('alice', { shared_at: 'now' })),
    );
  });

  test('an update cannot move shared_at into the future', async () => {
    await seedAlicePublicCopy();
    const future = Timestamp.fromMillis(Date.now() + 365 * 24 * 60 * 60 * 1000);
    await assertFails(
      setDoc(publicDoc('alice', 'alice_m1'), publicCopy('alice', { shared_at: future })),
    );
  });

  // ---- Negative: field types ---------------------------------------------

  test('invalid field types and values are rejected', async () => {
    for (const overrides of [
      { type: 'podcast' },
      { title: '' },
      { title: 42 },
      { title: 'x'.repeat(251) },
      { creator: null },
      { image_url: 7 },
      { genre: ['drama'] },
      { release_year: '1965' },
      { release_year: 1965.5 },
      { duration_minutes: '120' },
      { duration_minutes: -1 },
      { synopsis: 'x'.repeat(5001) },
      { total_seasons: 1.5 },
      { total_episodes: -3 },
      { rating: 5 },           // private fields must not leak into the copy
      { notes: 'secret' },
    ]) {
      await assertFails(
        setDoc(publicDoc('alice', 'alice_m1'), publicCopy('alice', overrides)),
      );
    }
  });

  test('every field of the public copy is required', async () => {
    const { genre, ...withoutGenre } = publicCopy('alice');
    const { shared_at, ...withoutSharedAt } = publicCopy('alice');
    await assertFails(setDoc(publicDoc('alice', 'alice_m1'), withoutGenre));
    await assertFails(setDoc(publicDoc('alice', 'alice_m1'), withoutSharedAt));
  });
});

describe('private media schema', () => {
  const media = (uid, id = 'm1') => doc(db(uid), `users/${uid}/media/${id}`);
  const seed = (data = mediaDoc()) =>
    env.withSecurityRulesDisabled((context) =>
      setDoc(doc(context.firestore(), 'users/alice/media/m1'), data),
    );

  // ---- Positive ----------------------------------------------------------

  test('the owner can create, read, update and delete a valid entry', async () => {
    await assertSucceeds(setDoc(media('alice'), mediaDoc()));
    await assertSucceeds(getDoc(media('alice')));
    await assertSucceeds(
      setDoc(media('alice'), mediaDoc({ pages_read: 200, updated_at: 1700000009000 })),
    );
    await assertSucceeds(deleteDoc(media('alice')));
  });

  test('every media type and status the app writes is accepted', async () => {
    await assertSucceeds(
      setDoc(media('alice', 'b'), mediaDoc({ status: 'wantToRead', rating: null })),
    );
    await assertSucceeds(
      setDoc(media('alice', 'm'), mediaDoc({
        type: 'movie', status: 'completed', duration_minutes: 155, total_pages: 0,
        pages_read: 0, completed_at: 1700000005000, rating: 5,
      })),
    );
    await assertSucceeds(
      setDoc(media('alice', 's'), mediaDoc({
        type: 'series', status: 'onHold', total_seasons: 3, total_episodes: 24,
        current_season: 2, current_episode: 7, total_pages: 0, pages_read: 0,
      })),
    );
  });

  test('optional values may be null, a cover may be a path or URL', async () => {
    await assertSucceeds(
      setDoc(media('alice'), mediaDoc({
        release_year: null, rating: null, started_at: null, completed_at: null,
        image_path:
          'https://firebasestorage.googleapis.com/v0/b/x/o/users%2Falice%2Fcovers%2Fa.jpg?alt=media',
      })),
    );
    await assertSucceeds(
      setDoc(media('alice', 'm2'), mediaDoc({ image_path: '/data/user/0/app/covers/cover_1.jpg' })),
    );
  });

  test('an older entry without created_at can be saved with one', async () => {
    const { created_at, ...legacy } = mediaDoc();
    await seed(legacy);
    await assertSucceeds(setDoc(media('alice'), mediaDoc()));
  });

  // ---- Negative ----------------------------------------------------------

  test('nobody can read or write another user shelf', async () => {
    await seed();
    await assertFails(getDoc(doc(db('bob'), 'users/alice/media/m1')));
    await assertFails(setDoc(doc(db('bob'), 'users/alice/media/m2'), mediaDoc()));
    await assertFails(setDoc(doc(db('bob'), 'users/alice/media/m1'), mediaDoc()));
    await assertFails(deleteDoc(doc(db('bob'), 'users/alice/media/m1')));
    await assertFails(
      setDoc(doc(env.unauthenticatedContext().firestore(), 'users/alice/media/m2'), mediaDoc()),
    );
  });

  test('unknown fields and missing fields are rejected', async () => {
    await assertFails(setDoc(media('alice'), mediaDoc({ owner_id: 'bob' })));
    await assertFails(setDoc(media('alice'), mediaDoc({ id: 'm1' })));
    const { status, ...withoutStatus } = mediaDoc();
    const { notes, ...withoutNotes } = mediaDoc();
    await assertFails(setDoc(media('alice'), withoutStatus));
    await assertFails(setDoc(media('alice'), withoutNotes));
  });

  test('wrong types, nulls and values are rejected', async () => {
    for (const overrides of [
      { type: 'podcast' },
      { type: null },
      { title: '' },
      { title: null },
      { title: 42 },
      { title: 'x'.repeat(501) },
      { creator: null },
      { image_path: 7 },
      { image_url: null },
      { genre: 3 },
      { release_year: '1965' },
      { total_pages: -1 },
      { total_pages: 1.5 },
      { pages_read: '10' },
      { duration_minutes: null },
      { current_season: -1 },
      { status: 'reading' },
      { status: null },
      { rating: 6 },
      { rating: -0.5 },
      { rating: '4' },
      { notes: 'x'.repeat(20001) },
      { synopsis: null },
      { visibility: 'friends' },
      { started_at: '2024-01-01' },
      { created_at: null },
      { updated_at: 1.5 },
    ]) {
      await assertFails(setDoc(media('alice'), mediaDoc(overrides)));
    }
  });

  test('an update cannot change the media type or the creation time', async () => {
    await seed();
    await assertFails(setDoc(media('alice'), mediaDoc({ type: 'movie' })));
    await assertFails(setDoc(media('alice'), mediaDoc({ created_at: 1600000000000 })));
    await assertFails(updateDoc(media('alice'), { created_at: 1600000000000 }));
  });

  test('a partial update must keep the document valid', async () => {
    await seed();
    await assertSucceeds(updateDoc(media('alice'), { pages_read: 20 }));
    await assertFails(updateDoc(media('alice'), { status: 'nope' }));
    await assertFails(updateDoc(media('alice'), { extra: true }));
  });
});

describe('account deletion', () => {
  /** alice and bob with profiles, follows both ways, shelves and tokens. */
  async function seedTwoUsers() {
    await env.withSecurityRulesDisabled(async (context) => {
      const firestore = context.firestore();
      const put = (path, data) => setDoc(doc(firestore, path), data);
      await put('profiles/alice', { uid: 'alice', username: 'alice_reads', displayName: 'Alice' });
      await put('usernames/alice_reads', { uid: 'alice' });
      await put('profiles/bob', { uid: 'bob', username: 'bob_reads', displayName: 'Bob' });
      await put('usernames/bob_reads', { uid: 'bob' });
      await put('follows/alice_bob', { followerId: 'alice', followeeId: 'bob' });
      await put('follows/bob_alice', { followerId: 'bob', followeeId: 'alice' });
      await put('follows/carol_bob', { followerId: 'carol', followeeId: 'bob' });
      await put('public_media/alice_m1', { owner_id: 'alice', title: 'Dune' });
      await put('public_media/bob_m1', { owner_id: 'bob', title: 'Emma' });
      await put('users/alice', { note: 'legacy parent document' });
      await put('users/alice/media/m1', mediaDoc());
      await put('users/alice/devices/tok1', { token: 'tok1', platform: 'android' });
      await put('users/bob/media/m1', mediaDoc());
    });
  }

  const exists = async (path) => {
    let found = false;
    await env.withSecurityRulesDisabled(async (context) => {
      found = (await getDoc(doc(context.firestore(), path))).exists();
    });
    return found;
  };

  test('the cleanup queries the app runs are allowed for the owner', async () => {
    await seedTwoUsers();
    const firestore = db('alice');
    const byField = (name, field) =>
      getDocs(query(collection(firestore, name), where(field, '==', 'alice')));
    await assertSucceeds(byField('usernames', 'uid'));
    await assertSucceeds(byField('follows', 'followerId'));
    await assertSucceeds(byField('follows', 'followeeId'));
    await assertSucceeds(byField('public_media', 'owner_id'));
    await assertSucceeds(getDocs(collection(firestore, 'users/alice/media')));
    await assertSucceeds(getDocs(collection(firestore, 'users/alice/devices')));
  });

  test('a user can delete all their own data, and only theirs', async () => {
    await seedTwoUsers();
    const firestore = db('alice');
    // Same order as AccountDeletionService / FirestoreAccountDataCleaner.
    const profileBatch = writeBatch(firestore);
    profileBatch.delete(doc(firestore, 'usernames/alice_reads'));
    profileBatch.delete(doc(firestore, 'profiles/alice'));
    await assertSucceeds(profileBatch.commit());
    await assertSucceeds(deleteDoc(doc(firestore, 'follows/alice_bob'))); // as follower
    await assertSucceeds(deleteDoc(doc(firestore, 'follows/bob_alice'))); // as followee
    await assertSucceeds(deleteDoc(doc(firestore, 'public_media/alice_m1')));
    await assertSucceeds(deleteDoc(doc(firestore, 'users/alice/media/m1')));
    await assertSucceeds(deleteDoc(doc(firestore, 'users/alice/devices/tok1')));
    await assertSucceeds(deleteDoc(doc(firestore, 'users/alice')));

    for (const path of [
      'profiles/alice', 'usernames/alice_reads', 'follows/alice_bob', 'follows/bob_alice',
      'public_media/alice_m1', 'users/alice/media/m1', 'users/alice/devices/tok1', 'users/alice',
    ]) {
      assert.equal(await exists(path), false, `${path} should be deleted`);
    }
    for (const path of [
      'profiles/bob', 'usernames/bob_reads', 'follows/carol_bob', 'public_media/bob_m1',
      'users/bob/media/m1',
    ]) {
      assert.equal(await exists(path), true, `${path} should be kept`);
    }
  });

  test('the cleanup can be repeated: deleting what is already gone is allowed', async () => {
    const firestore = db('alice');
    const batch = writeBatch(firestore);
    batch.delete(doc(firestore, 'usernames/alice_reads'));
    batch.delete(doc(firestore, 'profiles/alice'));
    await assertSucceeds(batch.commit());
    await assertSucceeds(deleteDoc(doc(firestore, 'follows/alice_bob')));
    await assertSucceeds(deleteDoc(doc(firestore, 'users/alice')));
  });

  test('a username that no longer exists can be released (no-op)', async () => {
    await assertSucceeds(deleteDoc(doc(db('alice'), 'usernames/never_existed')));
  });

  test('a left-over username claim without a profile can be released', async () => {
    await env.withSecurityRulesDisabled((context) =>
      setDoc(doc(context.firestore(), 'usernames/old_alice'), { uid: 'alice' }),
    );
    await assertSucceeds(deleteDoc(doc(db('alice'), 'usernames/old_alice')));
  });

  test('nobody can delete another user profile', async () => {
    await seedTwoUsers();
    const firestore = db('alice');
    await assertFails(deleteDoc(doc(firestore, 'profiles/bob')));
    const batch = writeBatch(firestore);
    batch.delete(doc(firestore, 'profiles/bob'));
    batch.delete(doc(firestore, 'usernames/bob_reads'));
    await assertFails(batch.commit());
    await assertFails(deleteDoc(doc(env.unauthenticatedContext().firestore(), 'profiles/bob')));
  });

  test('nobody can release another user username', async () => {
    await seedTwoUsers();
    await assertFails(deleteDoc(doc(db('alice'), 'usernames/bob_reads')));
    // Not even someone without a profile of their own.
    await assertFails(deleteDoc(doc(db('carol'), 'usernames/bob_reads')));
  });

  test('a profile cannot be deleted while its username claim stays', async () => {
    await seedTwoUsers();
    await assertFails(deleteDoc(doc(db('alice'), 'profiles/alice')));
  });

  test('a username cannot be released while the profile still uses it', async () => {
    await seedTwoUsers();
    await assertFails(deleteDoc(doc(db('alice'), 'usernames/alice_reads')));
  });

  test('a followee removes followers only after deleting their profile', async () => {
    await seedTwoUsers();
    // A third person can never remove it.
    await assertFails(deleteDoc(doc(db('alice'), 'follows/carol_bob')));
    // bob still has a profile: not allowed (see "you cannot remove someone
    // else follow").
    await assertFails(deleteDoc(doc(db('bob'), 'follows/carol_bob')));
    const firestore = db('bob');
    const batch = writeBatch(firestore);
    batch.delete(doc(firestore, 'usernames/bob_reads'));
    batch.delete(doc(firestore, 'profiles/bob'));
    await assertSucceeds(batch.commit());
    await assertSucceeds(deleteDoc(doc(firestore, 'follows/carol_bob')));
  });

  test('the followee cannot remove followers before the profile step', async () => {
    await seedTwoUsers();
    await assertFails(deleteDoc(doc(db('alice'), 'follows/bob_alice')));
  });

  test('the users/{uid} parent document cannot be written by the client', async () => {
    await assertFails(setDoc(doc(db('alice'), 'users/alice'), { anything: true }));
    await assertFails(setDoc(doc(db('bob'), 'users/alice'), { anything: true }));
    await assertFails(deleteDoc(doc(db('bob'), 'users/alice')));
  });
});

describe('email verification', () => {
  /** profile + username claim in one batch, like claim(), for [firestore]. */
  function claimWith(firestore, uid, username) {
    const batch = writeBatch(firestore);
    batch.set(doc(firestore, `profiles/${uid}`), {
      uid,
      username,
      displayName: uid,
      updatedAt: serverTimestamp(),
    });
    batch.set(doc(firestore, `usernames/${username}`), { uid });
    return batch.commit();
  }

  async function seed() {
    await env.withSecurityRulesDisabled(async (context) => {
      const firestore = context.firestore();
      const put = (path, data) => setDoc(doc(firestore, path), data);
      await put('profiles/bob', { uid: 'bob', username: 'bob_reads', displayName: 'Bob' });
      await put('usernames/bob_reads', { uid: 'bob' });
      await put('profiles/dana', { uid: 'dana', username: 'dana_reads', displayName: 'Dana' });
      await put('usernames/dana_reads', { uid: 'dana' });
      await put('follows/dana_bob', { followerId: 'dana', followeeId: 'bob' });
      await put('public_media/dana_m1', { owner_id: 'dana', title: 'Old share' });
      await put('users/dana/media/m1', mediaDoc());
    });
  }

  // ---- Unverified: blocked ---------------------------------------------

  test('an unverified user cannot create a public profile or username', async () => {
    await assertFails(claimWith(unverifiedDb('dana'), 'dana', 'dana_new'));
  });

  test('a token without the email_verified claim counts as unverified', async () => {
    const noClaim = env.authenticatedContext('erin').firestore();
    await assertFails(claimWith(noClaim, 'erin', 'erin_reads'));
  });

  test('an unverified user cannot change an existing profile or username', async () => {
    await seed();
    const firestore = unverifiedDb('dana');
    await assertFails(
      setDoc(doc(firestore, 'profiles/dana'), {
        uid: 'dana',
        username: 'dana_reads',
        displayName: 'New name',
        updatedAt: serverTimestamp(),
      }),
    );
    const rename = writeBatch(firestore);
    rename.set(doc(firestore, 'profiles/dana'), {
      uid: 'dana',
      username: 'dana_renamed',
      displayName: 'Dana',
      updatedAt: serverTimestamp(),
    });
    rename.set(doc(firestore, 'usernames/dana_renamed'), { uid: 'dana' });
    rename.delete(doc(firestore, 'usernames/dana_reads'));
    await assertFails(rename.commit());
  });

  test('an unverified user cannot follow anyone', async () => {
    await seed();
    await assertFails(
      setDoc(doc(unverifiedDb('erin'), 'follows/erin_bob'), {
        followerId: 'erin',
        followeeId: 'bob',
        createdAt: serverTimestamp(),
      }),
    );
  });

  // ---- Unverified: still allowed ------------------------------------------

  test('an unverified user can still unfollow', async () => {
    await seed();
    await assertSucceeds(deleteDoc(doc(unverifiedDb('dana'), 'follows/dana_bob')));
  });

  test('an unverified user keeps the full private shelf', async () => {
    await seed();
    const firestore = unverifiedDb('dana');
    await assertSucceeds(getDoc(doc(firestore, 'users/dana/media/m1')));
    await assertSucceeds(setDoc(doc(firestore, 'users/dana/media/m2'), mediaDoc()));
    await assertSucceeds(
      setDoc(doc(firestore, 'users/dana/media/m1'), mediaDoc({ pages_read: 99 })),
    );
    await assertSucceeds(deleteDoc(doc(firestore, 'users/dana/media/m2')));
  });

  test('an unverified user can still read what signed-in users may read', async () => {
    await seed();
    const firestore = unverifiedDb('erin');
    await assertSucceeds(getDoc(doc(firestore, 'profiles/bob')));
    await assertSucceeds(getDoc(doc(firestore, 'usernames/bob_reads')));
    await assertSucceeds(getDoc(doc(firestore, 'follows/dana_bob')));
    await assertSucceeds(getDoc(doc(firestore, 'public_media/dana_m1')));
  });

  test('public sharing is not gated by verification (product decision)', async () => {
    const firestore = unverifiedDb('dana');
    const batch = writeBatch(firestore);
    batch.set(doc(firestore, 'users/dana/media/m3'), mediaDoc({ visibility: 'public' }));
    batch.set(doc(firestore, 'public_media/dana_m3'), {
      owner_id: 'dana',
      type: 'book',
      title: 'Dune',
      creator: '',
      image_url: '',
      genre: '',
      release_year: null,
      duration_minutes: 0,
      synopsis: '',
      total_seasons: 0,
      total_episodes: 0,
      shared_at: serverTimestamp(),
    });
    await assertSucceeds(batch.commit());
  });

  test('older public content of an unverified user stays readable', async () => {
    await seed();
    await assertSucceeds(getDoc(doc(db('bob'), 'public_media/dana_m1')));
    await assertSucceeds(getDoc(doc(db('bob'), 'profiles/dana')));
  });

  test('an unverified user can delete their account data', async () => {
    await seed();
    const firestore = unverifiedDb('dana');
    const batch = writeBatch(firestore);
    batch.delete(doc(firestore, 'usernames/dana_reads'));
    batch.delete(doc(firestore, 'profiles/dana'));
    await assertSucceeds(batch.commit());
    await assertSucceeds(deleteDoc(doc(firestore, 'follows/dana_bob')));
    await assertSucceeds(deleteDoc(doc(firestore, 'public_media/dana_m1')));
    await assertSucceeds(deleteDoc(doc(firestore, 'users/dana/media/m1')));
  });

  // ---- Verified: allowed -------------------------------------------------

  test('a verified user can create a profile, rename and follow', async () => {
    await seed();
    const firestore = db('erin');
    await assertSucceeds(claimWith(firestore, 'erin', 'erin_reads'));
    await assertSucceeds(
      setDoc(doc(firestore, 'follows/erin_bob'), {
        followerId: 'erin',
        followeeId: 'bob',
        createdAt: serverTimestamp(),
      }),
    );
  });
});

describe('push notification devices', () => {
  const device = (token) => ({
    token,
    platform: 'android',
    updatedAt: serverTimestamp(),
  });

  test('a user can save and delete their own device token', async () => {
    const ref = doc(db('alice'), 'users/alice/devices/tok1');
    await assertSucceeds(setDoc(ref, device('tok1')));
    await assertSucceeds(getDoc(ref));
    await assertSucceeds(deleteDoc(ref));
  });

  test('nobody else can read or write a user device token', async () => {
    await env.withSecurityRulesDisabled((context) =>
      setDoc(doc(context.firestore(), 'users/alice/devices/tok1'), {
        token: 'tok1',
        platform: 'android',
      }),
    );
    await assertFails(getDoc(doc(db('bob'), 'users/alice/devices/tok1')));
    await assertFails(
      setDoc(doc(db('bob'), 'users/alice/devices/tok2'), device('tok2')),
    );
    await assertFails(deleteDoc(doc(db('bob'), 'users/alice/devices/tok1')));
  });

  test('the document id must match the token and extra fields are rejected', async () => {
    await assertFails(
      setDoc(doc(db('alice'), 'users/alice/devices/tok1'), device('other')),
    );
    await assertFails(
      setDoc(doc(db('alice'), 'users/alice/devices/tok1'), {
        ...device('tok1'),
        admin: true,
      }),
    );
  });
});
