import test from 'node:test';
import assert from 'node:assert/strict';
import { createHandler } from '../supabase/functions/account/handler.ts';

const post = (body) => new Request('https://example.test/account', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) });

function setup({ user = { id: 'me' }, admin = false, files = [{ name: '1.jpg' }], removeError = null } = {}) {
  const done = [];
  const handler = createHandler({
    userClient: () => ({ auth: { getUser: async () => ({ data: { user } }) } }),
    adminClient: () => ({
      from: () => ({ select() { return this; }, eq() { return this; }, maybeSingle: async () => ({ data: { is_admin: admin } }) }),
      storage: { from: () => ({ list: async () => ({ data: files }), remove: async (paths) => { done.push(['files', ...paths]); return { error: removeError }; } }) },
      auth: { admin: { deleteUser: async (id) => { done.push(['user', id]); return {}; } } },
    }),
  });
  return { handler, done };
}
const wish = { action: 'delete', confirm: true };

test('deletes the photos and then the account of the caller, whatever id the request names', async () => {
  const { handler, done } = setup();
  assert.equal((await handler(post({ ...wish, id: 'someone-else' }))).status, 200);
  assert.deepEqual(done, [['files', 'me/1.jpg'], ['user', 'me']]);
});

test('nothing is deleted without a session, a confirmation, or for an admin', async () => {
  for (const [options, body, status] of [[{ user: null }, wish, 401], [{}, { action: 'delete' }, 400], [{}, null, 400], [{ admin: true }, wish, 403]]) {
    const { handler, done } = setup(options);
    assert.equal((await handler(post(body))).status, status);
    assert.deepEqual(done, []);
  }
});

test('the account stays when its files could not be removed', async () => {
  const { handler, done } = setup({ removeError: new Error('storage') });
  assert.equal((await handler(post(wish))).status, 500);
  assert.deepEqual(done, [['files', 'me/1.jpg']]);
});
