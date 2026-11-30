// Security-rules tests for ../firestore.rules.
//
// Run from the project root (needs Java; see README "Firestore rules tests"):
//   npm install --prefix firestore-tests
//   firebase emulators:exec --only firestore "npm test --prefix firestore-tests"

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
  getDoc,
  serverTimestamp,
  setDoc,
  writeBatch,
} from 'firebase/firestore';

let env;

const db = (uid) => env.authenticatedContext(uid).firestore();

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
    batch.set(doc(firestore, 'users/alice/media/m1'), { title: 'Dune', visibility: 'private' });
    await assertSucceeds(batch.commit());
  });

  test('a user can create a valid public_media copy under their own uid prefix', async () => {
    await assertSucceeds(
      setDoc(doc(db('alice'), 'public_media/alice_m1'), {
        owner_id: 'alice',
        type: 'book',
        title: 'Dune',
        creator: 'Frank Herbert',
        image_url: 'https://example.com/dune.jpg',
        genre: 'Sci-Fi',
        release_year: 1965,
        duration_minutes: 0,
        synopsis: 'Desert planet.',
        total_seasons: 0,
        total_episodes: 0,
        shared_at: serverTimestamp(),
      }),
    );
  });

  test('a user cannot squat on another user public_media document id', async () => {
    await assertFails(
      setDoc(doc(db('mallory'), 'public_media/alice_m1'), {
        owner_id: 'mallory',
        type: 'book',
        title: 'Spoofed',
        creator: '',
        image_url: '',
        genre: '',
        release_year: null,
        duration_minutes: 0,
        synopsis: '',
        total_seasons: 0,
        total_episodes: 0,
        shared_at: serverTimestamp(),
      }),
    );
  });

  test('public_media rejects forged shared_at timestamps', async () => {
    await assertFails(
      setDoc(doc(db('alice'), 'public_media/alice_m2'), {
        owner_id: 'alice',
        type: 'book',
        title: 'Future Book',
        creator: '',
        image_url: '',
        genre: '',
        release_year: null,
        duration_minutes: 0,
        synopsis: '',
        total_seasons: 0,
        total_episodes: 0,
        shared_at: new Date('2099-01-01T00:00:00Z'),
      }),
    );
  });

  test('public_media rejects non-http(s) image_url schemes', async () => {
    await assertFails(
      setDoc(doc(db('alice'), 'public_media/alice_m3'), {
        owner_id: 'alice',
        type: 'book',
        title: 'Bad Image',
        creator: '',
        image_url: 'javascript:alert(1)',
        genre: '',
        release_year: null,
        duration_minutes: 0,
        synopsis: '',
        total_seasons: 0,
        total_episodes: 0,
        shared_at: serverTimestamp(),
      }),
    );
  });
});
