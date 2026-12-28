// Tests for moving a chat to another project and creating projects in the
// Bionic adapter, plus the workspace-window picker used when Bionic has more
// than one window open (creating a project opens a separate window).
// Run with: node --test bridge/test/*.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import crypto from 'node:crypto';
import { DatabaseSync } from 'node:sqlite';
import { createBionicAdapter } from '../adapters/bionic.mjs';
import { chooseWorkspacePage } from '../cdp.mjs';

const NO_PROJECT = 'd49037d8-47f4-5808-9028-c707de117f8f';

function makeHome() {
  const home = fs.mkdtempSync(path.join(os.tmpdir(), 'ph-projects-'));
  const root = path.join(home, 'apps', 'bionic', 'projects');
  fs.mkdirSync(root, { recursive: true });
  return { home, root };
}

function makeProject(root, id, name, sessionIds = []) {
  const dir = path.join(root, id);
  fs.mkdirSync(path.join(dir, '.internal'), { recursive: true });
  if (name != null) fs.writeFileSync(path.join(dir, 'project.json'), JSON.stringify({ name, projectType: 'regular' }));
  const db = new DatabaseSync(path.join(dir, '.internal', 'ng-sessions.sqlite'));
  db.exec(`CREATE TABLE IF NOT EXISTS sessions (
    session_id TEXT PRIMARY KEY,
    session_name TEXT,
    suggested_session_name TEXT,
    committed_head_entry_id TEXT,
    session_json TEXT,
    updated_timestamp INTEGER,
    is_transient INTEGER DEFAULT 0,
    is_temporary INTEGER DEFAULT 0,
    parent_session_id TEXT,
    companion_session_as TEXT,
    has_unread INTEGER DEFAULT 0
  )`);
  for (const sid of sessionIds) {
    db.prepare('INSERT INTO sessions (session_id, session_name, updated_timestamp, is_transient) VALUES (?, ?, ?, 0)').run(sid, `Chat ${sid}`, Date.now());
  }
  db.close();
  return dir;
}

function dbPath(root, pid) {
  return path.join(root, pid, '.internal', 'ng-sessions.sqlite');
}

function writeDb(file, fn) {
  const db = new DatabaseSync(file);
  db.exec('PRAGMA busy_timeout = 3000');
  try { fn(db); } finally { db.close(); }
}

function makeFakeControl(root, { moveImpl, createImpl } = {}) {
  const calls = [];
  return {
    calls,
    async moveSessionToProject(srcPid, sid, dstPid) {
      calls.push({ type: 'move', srcPid, sid, dstPid });
      if (moveImpl) return await moveImpl(srcPid, sid, dstPid);
      const newId = crypto.randomUUID();
      writeDb(dbPath(root, srcPid), (db) => db.prepare('DELETE FROM sessions WHERE session_id = ?').run(sid));
      writeDb(dbPath(root, dstPid), (db) =>
        db.prepare('INSERT INTO sessions (session_id, session_name, updated_timestamp, is_transient) VALUES (?, ?, ?, 0)').run(newId, 'Moved chat', Date.now()));
      return { ok: true, result: { sessionId: newId, shortIdentifier: newId.slice(0, 8), sourceRetained: false } };
    },
    async createProject(name, wd) {
      calls.push({ type: 'create', name, wd });
      if (createImpl) return await createImpl(name, wd);
      const id = crypto.randomUUID();
      makeProject(root, id, name, []);
      return { ok: true, project: { id, name, shortIdentifier: id.slice(0, 8) } };
    },
  };
}

test('Bionic adapter: move_session copies the chat to the destination under a new id', async () => {
  const { home, root } = makeHome();
  makeProject(root, NO_PROJECT, 'No Project', ['s1', 's2']);
  const target = crypto.randomUUID();
  makeProject(root, target, 'Work', ['s3']);
  const control = makeFakeControl(root);
  const adapter = createBionicAdapter({ bionicHome: home, cdp: null, control, uploads: null });
  try {
    const r = await adapter.controlAction('move_session', { projectId: NO_PROJECT, sessionId: 's1', targetProjectId: target });
    assert.equal(r.ok, true);
    assert.equal(r.moved, true);
    assert.equal(r.verified, true);
    assert.equal(r.sourceRetained, false);
    assert.equal(r.sourceProjectId, NO_PROJECT);
    assert.equal(r.targetProjectId, target);
    assert.ok(r.sessionId && r.sessionId !== 's1', 'Bionic assigns a new session id');
    assert.equal(control.calls.length, 1);
    assert.deepEqual(control.calls[0], { type: 'move', srcPid: NO_PROJECT, sid: 's1', dstPid: target });

    let moved = null;
    writeDb(dbPath(root, target), (db) => { moved = db.prepare('SELECT session_id FROM sessions WHERE session_id = ?').get(r.sessionId); });
    assert.ok(moved, 'new session row exists in the destination DB');
    let old = null;
    writeDb(dbPath(root, NO_PROJECT), (db) => { old = db.prepare('SELECT session_id FROM sessions WHERE session_id = ?').get('s1'); });
    assert.equal(old, undefined, 'old session row is gone from the source DB');

    const projects = adapter.projects().projects;
    const byId = new Map(projects.map((p) => [p.id, p]));
    assert.equal(byId.get(target).sessionCount, 2);
    assert.equal(byId.get(NO_PROJECT).sessionCount, 1);
  } finally {
    adapter.close();
  }
});

test('Bionic adapter: move_session reports when the original chat was kept', async () => {
  const { home, root } = makeHome();
  makeProject(root, NO_PROJECT, 'No Project', ['s1']);
  const target = crypto.randomUUID();
  makeProject(root, target, 'Work', []);
  const newId = crypto.randomUUID();
  const control = makeFakeControl(root, {
    async moveImpl(srcPid, sid, dstPid) {
      // The copy lands in the destination but the original stays in the source.
      writeDb(dbPath(root, dstPid), (db) =>
        db.prepare('INSERT INTO sessions (session_id, session_name, updated_timestamp, is_transient) VALUES (?, ?, ?, 0)').run(newId, 'Copy', Date.now()));
      return { ok: true, result: { sessionId: newId, shortIdentifier: newId.slice(0, 8), sourceRetained: true } };
    },
  });
  const adapter = createBionicAdapter({ bionicHome: home, cdp: null, control, uploads: null });
  try {
    const r = await adapter.controlAction('move_session', { projectId: NO_PROJECT, sessionId: 's1', targetProjectId: target });
    assert.equal(r.ok, true);
    assert.equal(r.moved, true);
    assert.equal(r.sessionId, newId);
    assert.equal(r.sourceRetained, true);
  } finally {
    adapter.close();
  }
});

test('Bionic adapter: move_session validates the request before touching Bionic', async () => {
  const { home, root } = makeHome();
  makeProject(root, NO_PROJECT, 'No Project', ['s1']);
  const target = crypto.randomUUID();
  makeProject(root, target, 'Work', []);
  const control = makeFakeControl(root);
  const adapter = createBionicAdapter({ bionicHome: home, cdp: null, control, uploads: null });
  try {
    const cases = [
      [{ projectId: NO_PROJECT, sessionId: 's1', targetProjectId: NO_PROJECT }, 'same_project'],
      [{ projectId: NO_PROJECT, sessionId: '', targetProjectId: target }, 'sessionId_required'],
      [{ sessionId: 's1', targetProjectId: target }, 'projectId_required'],
      [{ projectId: NO_PROJECT, sessionId: 's1' }, 'targetProjectId_required'],
      [{ projectId: NO_PROJECT, sessionId: 'nope', targetProjectId: target }, 'session_not_found'],
      [{ projectId: NO_PROJECT, sessionId: 's1', targetProjectId: crypto.randomUUID() }, 'destination_not_found'],
      [{ projectId: crypto.randomUUID(), sessionId: 's1', targetProjectId: target }, 'project_not_found'],
    ];
    for (const [body, error] of cases) {
      const r = await adapter.controlAction('move_session', body);
      assert.equal(r.ok, false);
      assert.equal(r.error, error);
    }
    assert.equal(control.calls.length, 0, 'Bionic is not called for invalid requests');
  } finally {
    adapter.close();
  }
});

test('Bionic adapter: move_session passes Bionic RPC failures through', async () => {
  const { home, root } = makeHome();
  makeProject(root, NO_PROJECT, 'No Project', ['s1']);
  const target = crypto.randomUUID();
  makeProject(root, target, 'Work', []);
  const control = makeFakeControl(root, {
    async moveImpl() { return { ok: false, error: 'move_failed', message: 'disk is full' }; },
  });
  const adapter = createBionicAdapter({ bionicHome: home, cdp: null, control, uploads: null });
  try {
    const r = await adapter.controlAction('move_session', { projectId: NO_PROJECT, sessionId: 's1', targetProjectId: target });
    assert.equal(r.ok, false);
    assert.equal(r.error, 'move_failed');
    assert.equal(r.detail, 'disk is full');
  } finally {
    adapter.close();
  }
});

test('Bionic adapter: create_project creates the project and waits until it is on disk', async () => {
  const { home, root } = makeHome();
  makeProject(root, NO_PROJECT, 'No Project', []);
  const control = makeFakeControl(root);
  const adapter = createBionicAdapter({ bionicHome: home, cdp: null, control, uploads: null });
  try {
    const r = await adapter.controlAction('create_project', { name: '  New Project  ', workingDirectory: '  D:\\work  ' });
    assert.equal(r.ok, true);
    assert.ok(r.project && r.project.id);
    assert.equal(r.project.name, 'New Project');
    assert.equal(r.project.projectType, 'regular');
    assert.equal(r.project.sessionCount, 0);
    assert.deepEqual(control.calls, [{ type: 'create', name: 'New Project', wd: 'D:\\work' }]);
    const listed = adapter.projects().projects.find((p) => p.id === r.project.id);
    assert.ok(listed, 'the new project is listed right away');
    assert.equal(listed.name, 'New Project');

    const noWd = await adapter.controlAction('create_project', { name: 'Plain' });
    assert.equal(noWd.ok, true);
    assert.deepEqual(control.calls[1], { type: 'create', name: 'Plain', wd: '' });
  } finally {
    adapter.close();
  }
});

test('Bionic adapter: create_project validation and backend errors', async () => {
  const { home, root } = makeHome();
  makeProject(root, NO_PROJECT, 'No Project', []);
  const control = makeFakeControl(root, {
    async createImpl(name) {
      if (name === 'Bad') return { ok: false, error: 'create_project_failed', message: 'Working directory cannot be inside LM Studio home.' };
      return { ok: true, project: { id: crypto.randomUUID(), name, shortIdentifier: 'x' } };
    },
  });
  const adapter = createBionicAdapter({ bionicHome: home, cdp: null, control, uploads: null });
  try {
    let r = await adapter.controlAction('create_project', { name: '   ' });
    assert.equal(r.ok, false);
    assert.equal(r.error, 'name_required');
    r = await adapter.controlAction('create_project', { name: 'x'.repeat(121) });
    assert.equal(r.error, 'project_name_too_long');
    r = await adapter.controlAction('create_project', { name: 'Ok', workingDirectory: 'x'.repeat(1001) });
    assert.equal(r.error, 'text_too_long');
    assert.equal(control.calls.length, 0);

    r = await adapter.controlAction('create_project', { name: 'Bad', workingDirectory: 'C:\\Users\\User\\.lmstudio\\x' });
    assert.equal(r.ok, false);
    assert.equal(r.error, 'create_project_failed');
    assert.equal(r.detail, 'Working directory cannot be inside LM Studio home.');
  } finally {
    adapter.close();
  }
});

test('Bionic adapter: projects without project.json (leftovers) are ignored', async () => {
  const { home, root } = makeHome();
  makeProject(root, NO_PROJECT, 'No Project', []);
  const orphan = crypto.randomUUID();
  makeProject(root, orphan, null, []); // e.g. a partial delete: sqlite exists, project.json is gone
  const adapter = createBionicAdapter({ bionicHome: home, cdp: null, control: makeFakeControl(root), uploads: null });
  try {
    const ids = adapter.projects().projects.map((p) => p.id);
    assert.ok(ids.includes(NO_PROJECT));
    assert.ok(!ids.includes(orphan));
  } finally {
    adapter.close();
  }
});

test('chooseWorkspacePage: prefers the workspace window when Bionic has several', () => {
  const projectWindow = { id: 'p1', title: '', url: '' };
  const workspaceWindow = { id: 'p2', title: 'Bionic - Work', url: '' };
  const single = new Map([['p1', { type: 'singleProject' }], ['p2', { type: 'workspace' }]]);

  // The workspace window wins even when it is listed second and a project
  // window was used before.
  assert.equal(chooseWorkspacePage([projectWindow, workspaceWindow], single, 'p1'), workspaceWindow);
  // While the workspace window stays open it is kept without new probes.
  assert.equal(chooseWorkspacePage([projectWindow, workspaceWindow], new Map(), 'p2'), workspaceWindow);
  // Only single-project windows are open: fall back to the first one.
  const onlySingles = new Map([['p1', { type: 'singleProject' }]]);
  assert.equal(chooseWorkspacePage([projectWindow, { id: 'p3', title: '', url: '' }], onlySingles, null), projectWindow);
  // Single page: no probing needed.
  assert.equal(chooseWorkspacePage([workspaceWindow], new Map(), null), workspaceWindow);
  assert.equal(chooseWorkspacePage([], new Map(), null), null);
});
