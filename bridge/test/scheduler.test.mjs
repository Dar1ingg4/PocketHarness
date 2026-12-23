// Tests for delayed sends (scheduler.mjs) and queue reorder helper.
// Run with: node --test bridge/test/*.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { createScheduler } from '../scheduler.mjs';
import { reorderQueueItems } from '../adapters/bionic.mjs';

test('scheduler stores a job, runs it when due and removes it', async () => {
  const home = fs.mkdtempSync(path.join(os.tmpdir(), 'pocketharness-sched-'));
  const file = path.join(home, 'scheduled.json');
  let t = 1_000_000;
  const sent = [];
  const s = createScheduler({
    file,
    now: () => t,
    tickMs: 60_000,
    run: async (job) => { sent.push(job); return { ok: true }; },
  });
  const r = s.add({ projectId: 'p1', sessionId: 's1', text: 'later', sendAt: t + 5000, deviceId: 'dev_1' });
  assert.equal(r.ok, true);
  assert.match(r.id, /^sch_[0-9a-f]+$/);
  assert.equal(s.list({ deviceId: 'dev_1' }).length, 1);
  assert.equal(s.list({ deviceId: 'dev_2' }).length, 0, 'another device does not see the job');
  assert.equal(s.list({ deviceId: 'dev_1', sessionId: 'other' }).length, 0);

  await s.tick();
  assert.equal(sent.length, 0, 'not due yet');

  t += 6000;
  await s.tick();
  assert.equal(sent.length, 1);
  assert.equal(sent[0].text, 'later');
  assert.equal(s.list({ deviceId: 'dev_1' }).length, 0, 'job is removed after success');
  const persisted = JSON.parse(fs.readFileSync(file, 'utf8'));
  assert.deepEqual(persisted.items, []);
});

test('scheduler validates input and survives restart', async () => {
  const home = fs.mkdtempSync(path.join(os.tmpdir(), 'pocketharness-sched-'));
  const file = path.join(home, 'scheduled.json');
  const t = 2_000_000;
  const s = createScheduler({ file, now: () => t, run: async () => ({ ok: true }) });
  assert.equal(s.add({ projectId: 'p', sessionId: 's', text: '', sendAt: t + 1000 }).ok, false);
  assert.equal(s.add({ projectId: 'p', sessionId: 's', text: 'x', sendAt: t - 60000 }).error, 'sendAt_in_past');
  assert.equal(s.add({ projectId: 'p', sessionId: 's', text: 'x', sendAt: t + 40 * 86400000 }).error, 'sendAt_too_far');
  const good = s.add({ projectId: 'p', sessionId: 's', text: 'hello', sendAt: t + 1000, deviceId: 'dev_a' });
  assert.equal(good.ok, true);
  assert.equal(s.cancel(good.id, 'dev_b').ok, false, 'foreign device cannot cancel');
  assert.equal(s.cancel(good.id, 'dev_a').ok, true);

  // A new scheduler instance loads the persisted job.
  const a = s.add({ projectId: 'p', sessionId: 's', text: 'persist', sendAt: t + 5000, deviceId: 'dev_a' });
  const s2 = createScheduler({ file, now: () => t + 6000, run: async () => ({ ok: true }) });
  assert.equal(s2.list({ deviceId: 'dev_a' })[0].id, a.id);
  assert.equal(s2.list({ deviceId: 'dev_a' })[0].overdue, true);
});

test('scheduler retries failures and drops the job after max attempts', async () => {
  const home = fs.mkdtempSync(path.join(os.tmpdir(), 'pocketharness-sched-'));
  const file = path.join(home, 'scheduled.json');
  let t = 3_000_000;
  let calls = 0;
  const s = createScheduler({
    file,
    now: () => t,
    run: async () => { calls++; return { ok: false, error: 'nope' }; },
  });
  s.add({ projectId: 'p', sessionId: 's', text: 'x', sendAt: t, deviceId: 'dev' });
  await s.tick();
  assert.equal(calls, 1);
  assert.equal(s.list({ deviceId: 'dev' }).length, 1, 'kept for a retry');
  assert.equal(s.list({ deviceId: 'dev' })[0].lastError, 'nope');
  await s.tick();
  assert.equal(calls, 1);
  t += 61_000;
  await s.tick();
  assert.equal(calls, 2);
  t += 61_000;
  await s.tick();
  assert.equal(calls, 3);
  assert.equal(s.list({ deviceId: 'dev' }).length, 0, 'dropped after three attempts');
});

test('reorderQueueItems moves unscheduled items and keeps scheduled ones out', () => {
  const items = [
    { id: 'a', text: 'A' },
    { id: 'b', text: 'B' },
    { id: 's', text: 'S', scheduledForTimestamp: 123 },
    { id: 'c', text: 'C' },
  ];
  const p = reorderQueueItems(items, 'c', 0);
  assert.equal(p.ok, true);
  assert.deepEqual(p.order.map((x) => x.id), ['c', 'a', 'b']);
  assert.equal(p.from, 2);
  assert.equal(p.target, 0);
  assert.equal(items[0].id, 'a', 'input is not mutated');

  const same = reorderQueueItems(items, 'a', 0);
  assert.equal(same.changed, false);
  assert.equal(reorderQueueItems(items, 'nope', 0).error, 'queue_item_gone');
  const clamped = reorderQueueItems(items, 'a', 99);
  assert.deepEqual(clamped.order.map((x) => x.id), ['b', 'c', 'a']);
});
