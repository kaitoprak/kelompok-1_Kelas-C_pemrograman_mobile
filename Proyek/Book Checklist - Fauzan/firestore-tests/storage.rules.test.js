// Security-rules tests for ../storage.rules (cover images).
//
// Run from the project root (needs Java; see README "Test security rules"):
//   npm ci --prefix firestore-tests
//   firebase emulators:exec --only firestore,storage --project demo-myshelf-rules \
//     "npm test --prefix firestore-tests"

import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';

let env;

const storage = (uid) => env.authenticatedContext(uid).storage();
const anonymous = () => env.unauthenticatedContext().storage();

const JPEG = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3, 4]);
// Every test gets its own 20-character file id (letters/digits, like
// CoverStorage), so no test can see a file another test left behind: the
// emulator's clearStorage() turned out not to be a reliable reset.
let testCount = 0;
let ID;
const nextId = () => `T${String(++testCount).padStart(4, '0')}${Date.now()}`.padEnd(20, 'x').slice(0, 20);
const coverPath = (uid, name = `${ID}.jpg`) => `users/${uid}/covers/${name}`;

/** Uploads [bytes] (default: a tiny JPEG) and resolves when done. */
function upload(store, path, { bytes = JPEG, contentType = 'image/jpeg' } = {}) {
  return store.ref(path).put(bytes, { contentType }).then((snapshot) => snapshot);
}

async function seedAliceCover() {
  await env.withSecurityRulesDisabled((context) =>
    context.storage().ref(coverPath('alice')).put(JPEG, { contentType: 'image/jpeg' }),
  );
}

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-myshelf-rules',
    storage: { rules: readFileSync(new URL('../storage.rules', import.meta.url), 'utf8') },
  });
});

beforeEach(async () => {
  ID = nextId();
  await env.clearStorage();
});

after(() => env.cleanup());

describe('cover uploads', () => {
  test('a user can upload a JPEG, PNG or WebP cover to their own folder', async () => {
    await assertSucceeds(upload(storage('alice'), coverPath('alice')));
    await assertSucceeds(
      upload(storage('alice'), coverPath('alice', `${ID}.png`), { contentType: 'image/png' }),
    );
    await assertSucceeds(
      upload(storage('alice'), coverPath('alice', `${ID}.webp`), { contentType: 'image/webp' }),
    );
  });

  test('a user can read and delete their own cover', async () => {
    await seedAliceCover();
    await assertSucceeds(storage('alice').ref(coverPath('alice')).getMetadata());
    await assertSucceeds(storage('alice').ref(coverPath('alice')).delete());
  });

  test('nobody can upload into another user folder', async () => {
    await assertFails(upload(storage('bob'), coverPath('alice')));
  });

  test('nobody can read or delete another user cover', async () => {
    await seedAliceCover();
    await assertFails(storage('bob').ref(coverPath('alice')).getMetadata());
    await assertFails(storage('bob').ref(coverPath('alice')).delete());
  });

  test('signed-out visitors cannot upload, read or delete covers', async () => {
    await seedAliceCover();
    await assertFails(upload(anonymous(), coverPath('alice', `${nextId()}.jpg`)));
    await assertFails(anonymous().ref(coverPath('alice')).getMetadata());
    await assertFails(anonymous().ref(coverPath('alice')).delete());
  });

  test('unsupported content types are rejected', async () => {
    for (const contentType of ['image/gif', 'image/svg+xml', 'text/html', 'application/pdf']) {
      await assertFails(upload(storage('alice'), coverPath('alice'), { contentType }));
    }
  });

  test('the extension must match the content type', async () => {
    await assertFails(
      upload(storage('alice'), coverPath('alice', `${ID}.jpg`), { contentType: 'image/png' }),
    );
    await assertFails(
      upload(storage('alice'), coverPath('alice', `${ID}.png`), { contentType: 'image/jpeg' }),
    );
  });

  test('unsafe or unexpected file names are rejected', async () => {
    for (const name of [
      'cover.jpg', // not a generated id
      `${ID}.jpeg`, // extension the app never uses
      `${ID}.JPG`,
      `${ID}.jpg.html`,
      `${ID}`,
      `${ID}x.jpg`, // 21 characters
      `../${ID}.jpg`,
    ]) {
      await assertFails(upload(storage('alice'), `users/alice/covers/${name}`));
    }
  });

  test('files larger than 2 MB are rejected, 2 MB is accepted', async () => {
    const limit = 2 * 1024 * 1024;
    const tooLarge = new Uint8Array(limit + 1);
    tooLarge.set(JPEG);
    const atLimit = new Uint8Array(limit);
    atLimit.set(JPEG);
    await assertFails(upload(storage('alice'), coverPath('alice'), { bytes: tooLarge }));
    await assertSucceeds(upload(storage('alice'), coverPath('alice'), { bytes: atLimit }));
  });

  test('an empty file is rejected', async () => {
    await assertFails(upload(storage('alice'), coverPath('alice'), { bytes: new Uint8Array(0) }));
  });

  test('an existing cover cannot be overwritten', async () => {
    await seedAliceCover();
    await assertFails(upload(storage('alice'), coverPath('alice')));
  });

  test('paths outside users/{uid}/covers are closed', async () => {
    await assertFails(upload(storage('alice'), `users/alice/${ID}.jpg`));
    await assertFails(upload(storage('alice'), `covers/${ID}.jpg`));
    await assertFails(upload(storage('alice'), `users/alice/other/${ID}.jpg`));
  });
});
