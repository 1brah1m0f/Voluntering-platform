import test from 'node:test';
import assert from 'node:assert/strict';
import { createHandler } from '../supabase/functions/ai/handler.ts';
import { validate } from '../supabase/functions/ai/validation.ts';
import { readJson, PayloadTooLarge } from '../supabase/functions/ai/http.ts';

const id = '00000000-0000-0000-0000-000000000001';
const request = (body) => new Request('https://example.test/ai', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) });

function setup({ signedIn = true, visible = true, allowed = true, rpcError = false, answer = { questions: [] } } = {}) {
  let calls = 0, reservations = 0, publicReads = 0, reserved, prompt;
  function query(data) {
    return { select() { return this; }, eq() { return this; }, gte() { return this; }, order() { return this; }, async limit() { return { data: data ? [{ id, ...data }] : [] }; }, async single() { return { data }; }, async maybeSingle() { return { data }; } };
  }
  const user = { auth: { async getUser() { return { data: { user: signedIn ? { id } : null } }; } }, from() { publicReads++; return query(visible ? { published: true, interests: [] } : null); } };
  const admin = {
    from(table) {
      if (table === 'opportunities') throw new Error('Privileged opportunity reads are forbidden');
      return query(table === 'profiles' ? { plan: 'basic', account_type: 'regular', interests: [] } : { count: 0 });
    },
    async rpc(_, args) { reservations++; reserved = args.request_action; return { data: { allowed, remaining: 0, error: 'question_limit' }, error: rpcError ? {} : null }; },
  };
  const handler = createHandler({ configured: true, userClient: () => user, adminClient: () => admin, generate: async (_, text) => { calls++; prompt = text; return answer; } });
  return { handler, stats: () => ({ calls, reservations, publicReads }), sent: () => ({ reserved, prompt }) };
}

test('anonymous, malformed, unavailable and denied requests never reach the provider', async () => {
  const cases = [
    [{ signedIn: false }, { action: 'questions', opportunityId: id }, 401],
    [{}, null, 400], [{}, [], 400],
    [{ visible: false }, { action: 'questions', opportunityId: id }, 404],
    [{ allowed: false }, { action: 'questions', opportunityId: id }, 429],
    [{ rpcError: true }, { action: 'questions', opportunityId: id }, 500],
  ];
  for (const [options, body, status] of cases) {
    const app = setup(options);
    assert.equal((await app.handler(request(body))).status, status);
    assert.equal(app.stats().calls, 0);
  }
});

test('a question request uses caller RLS and reserves capacity before calling Gemini', async () => {
  const app = setup();
  const response = await app.handler(request({ action: 'questions', opportunityId: id, lang: 'az' }));
  assert.equal(response.status, 200);
  assert.deepEqual(app.stats(), { calls: 1, reservations: 1, publicReads: 1 });
  assert.equal(response.headers.get('cache-control'), 'no-store');
});

test('question lengths, languages and PDF payloads are validated', () => {
  assert.ok(validate({ action: 'draft', opportunityId: id, answers: [{ question: 'a'.repeat(601), answer: 'valid' }] }));
  assert.ok(validate({ action: 'questions', opportunityId: id, lang: 'anything' }));
  assert.ok(validate({ action: 'review', opportunityId: id, docType: 'cv', file: { mimeType: 'application/pdf', data: 'JVBERi!evil' } }));
  assert.equal(validate({ action: 'questions', opportunityId: id }), null);
});

test('streamed payloads are bounded even without Content-Length', async () => {
  const body = new ReadableStream({ start(controller) { controller.enqueue(new Uint8Array(4 * 1024 * 1024 + 32769)); controller.close(); } });
  const req = new Request('https://example.test/ai', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body, duplex: 'half' });
  await assert.rejects(readJson(req), PayloadTooLarge);
});

const chat = (text, more = {}) => ({ action: 'chat', messages: [{ role: 'user', text }], ...more });

test('the chat reads openings as the caller, counts as a daily use and returns only real openings', async () => {
  const app = setup({ answer: { answer: 'Salam', opportunity_ids: [id, 'made-up'], follow_up: [] } });
  const response = await app.handler(request(chat('Almaniyada nə var?')));
  assert.equal(response.status, 200);
  assert.deepEqual((await response.json()).result.opportunity_ids, [id]);
  assert.deepEqual(app.stats(), { calls: 1, reservations: 1, publicReads: 1 });
  // The live database refuses names it doesn't know.
  assert.equal(app.sent().reserved, 'review');
  assert.match(app.sent().prompt, /Almaniyada nə var\?/);
});

test('chat messages are validated and limited', async () => {
  assert.equal(validate(chat('Salam')), null);
  assert.equal(validate(chat('Salam', { opportunityId: id })), null);
  assert.ok(validate({ action: 'chat', messages: [] }));
  assert.ok(validate(chat('a'.repeat(601))));
  assert.ok(validate(chat('Salam', { opportunityId: 'x' })));
  assert.ok(validate({ action: 'chat', messages: [{ role: 'user', text: 'a' }, { role: 'assistant', text: 'b' }] }));
  assert.ok(validate({ action: 'chat', messages: [{ role: 'system', text: 'a' }] }));
  assert.ok(validate({ action: 'chat', messages: Array(13).fill({ role: 'user', text: 'a' }) }));
  const app = setup({ allowed: false });
  assert.equal((await app.handler(request(chat('Salam')))).status, 429);
  assert.equal(app.stats().calls, 0);
});
