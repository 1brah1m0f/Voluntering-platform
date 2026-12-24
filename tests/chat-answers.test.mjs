import test from 'node:test';
import assert from 'node:assert/strict';
import { answers } from '../src/app/chat/answers.ts';

test('each quick question has a bilingual answer and only local navigation links', () => {
  assert.equal(new Set(answers.map(answer => answer.id)).size, answers.length);
  for (const answer of answers) {
    for (const lang of ['az', 'en']) {
      assert.ok(answer.question[lang].trim());
      assert.ok(answer.answer[lang].trim());
    }
    if (answer.link) assert.match(answer.link.to, /^\/app(?:\/|$)/);
  }
});
