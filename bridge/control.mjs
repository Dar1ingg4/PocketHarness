/*
 * Remote control for LM Studio Bionic via CDP (Runtime.evaluate).
 *
 * Every operation runs a small async script inside Bionic's renderer page.
 * The Bionic UI is a React app; we interact with it through the same DOM
 * elements a user would click, scoped to the *active* composer (the one that
 * is actually hit-testable on screen — inactive tabs stay mounted but inert).
 *
 * Selectors verified against Bionic 1.2.5:
 *   [data-bionic-session-composer]            one per mounted session tab
 *   [data-bionic-composer-session-id]         session id on the composer
 *   .tiptap.ProseMirror[contenteditable=true] the rich-text editor (TipTap)
 *   [data-bionic-composer-primary-action]     Send / Interrupt / Add to send queue
 *   button[aria-label="Model"]                model chip -> model dialog
 *   button[data-bionic-model-picker-option]   model rows inside the dialog
 *   [data-bionic-reasoning-trigger]           Reasoning button inside the dialog
 *   [data-bionic-reasoning-content] [role=menuitem]  reasoning levels menu
 *   button[data-bionic-session-location]      sidebar session buttons
 */

const PREAMBLE = `
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const isShown = (el) => {
  if (!el) return false;
  const r = el.getBoundingClientRect();
  return r.width > 4 && r.height > 4;
};
const activeComposer = () => {
  const comps = [...document.querySelectorAll('[data-bionic-session-composer]')];
  for (const c of comps) {
    if (c.closest('[inert]')) continue;
    const r = c.getBoundingClientRect();
    if (r.width < 10 || r.height < 10) continue;
    const x = Math.min(window.innerWidth - 1, Math.max(1, r.left + r.width / 2));
    const y = Math.min(window.innerHeight - 1, Math.max(1, r.top + r.height / 2));
    const el = document.elementFromPoint(x, y);
    if (el && c.contains(el)) return c;
  }
  return null;
};
const composerSid = (c) => (c ? (c.getAttribute('data-bionic-composer-session-id') || '') : '');
const composerModelButton = (c) => (c ? c.querySelector('button[aria-label="Model"]') : null);
const composerPrimary = (c) => (c ? c.querySelector('[data-bionic-composer-primary-action]') : null);
const composerEditor = (c) => (c ? c.querySelector('.tiptap.ProseMirror[contenteditable="true"], .ProseMirror[contenteditable="true"]') : null);
const plain = (s) => String(s == null ? '' : s).replace(/\\u00a0/g, ' ');
const shrink = (s) => plain(s).replace(/\\s+/g, '');
const composerInfo = (c) => {
  const mb = composerModelButton(c);
  const prim = composerPrimary(c);
  const ed = composerEditor(c);
  let model = '';
  let reasoning = '';
  if (mb) {
    const spans = [...mb.querySelectorAll('span')]
      .filter((s) => isShown(s) && (s.textContent || '').trim().length > 0)
      .map((s) => (s.textContent || '').trim());
    model = mb.getAttribute('title') || spans[0] || '';
    if (spans.length > 1) reasoning = spans[spans.length - 1];
  }
  return {
    sessionId: composerSid(c),
    primaryLabel: prim ? (prim.getAttribute('aria-label') || '') : null,
    editorText: ed ? plain(ed.textContent).trim() : '',
    model: model,
    reasoning: reasoning,
  };
};
const waitFor = async (fn, ms, step) => {
  const waitStep = step || 80;
  const end = Date.now() + ms;
  for (;;) {
    const v = fn();
    if (v) return v;
    if (Date.now() >= end) return null;
    await sleep(waitStep);
  }
};
const composerDialog = () => document.querySelector('[role="dialog"]');
const pressEscape = () => {
  document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', code: 'Escape', keyCode: 27, which: 27, bubbles: true, cancelable: true }));
};
const findSidebarButton = (pid, sid) => {
  if (pid && sid) {
    const b = document.querySelector('button[data-bionic-session-location="local:' + pid + ':' + sid + '"]');
    if (b && isShown(b)) return b;
  }
  return [...document.querySelectorAll('button[data-bionic-session-id="' + sid + '"]')].find(isShown) || null;
};
const pointerDown = (el) => {
  const r = el.getBoundingClientRect();
  const cx = r.left + r.width / 2;
  const cy = r.top + r.height / 2;
  const base = { bubbles: true, cancelable: true, composed: true, button: 0, buttons: 1, clientX: cx, clientY: cy };
  el.dispatchEvent(new PointerEvent('pointerdown', Object.assign({ pointerId: 1, pointerType: 'mouse', isPrimary: true }, base)));
  el.dispatchEvent(new MouseEvent('mousedown', base));
};
const openModelDialog = async (c, waitMs) => {
  const existing = composerDialog();
  if (existing) return existing;
  const mb = composerModelButton(c);
  if (!mb) return null;
  mb.click();
  return await waitFor(composerDialog, waitMs || 2500, 100);
};
const closeModelDialog = async () => {
  for (let i = 0; i < 4; i++) {
    if (!composerDialog() && !document.querySelector('[data-bionic-reasoning-content]')) return true;
    pressEscape();
    await sleep(180);
  }
  return !composerDialog();
};
const openReasoningMenu = async (rt) => {
  pointerDown(rt);
  return await waitFor(() => document.querySelector('[data-bionic-reasoning-content]'), 1500, 80);
};
const normName = (s) => String(s == null ? '' : s).replace(/\\s+/g, ' ').trim().toLowerCase();
// --- Send queue (queued follow-up turns shown above the composer) ---
const activePane = () => {
  const c = activeComposer();
  if (!c) return null;
  const p = c.closest('[data-bionic-session-tab-pane]');
  if (p) return p;
  const panes = [...document.querySelectorAll('[data-bionic-session-tab-pane]')].filter((x) => !x.closest('[inert]'));
  return panes[0] || null;
};
const queueItemList = () => {
  const p = activePane();
  if (!p) return [];
  const rem = [...p.querySelectorAll('button[aria-label="Remove queued request"], button[aria-label="Cancel scheduled send"]')];
  return rem.map((b) => {
    let it = b;
    for (let i = 0; i < 6 && it.parentElement; i++) {
      const cls = typeof it.parentElement.className === 'string' ? it.parentElement.className : '';
      if (cls.indexOf('flex flex-col gap-1') !== -1) break;
      it = it.parentElement;
    }
    return it;
  });
};
const queueItemText = (it) => {
  if (!it) return '';
  const first = it.querySelector('div') || it;
  const s = plain(first.innerText || first.textContent || '');
  return s.split('\\n')[0].replace(/\\s+/g, ' ').trim();
};
const findQueueItem = (expected, occurrence) => {
  const items = queueItemList();
  const want = normName(expected).slice(0, 80);
  const occ = Math.max(0, Number(occurrence) || 0);
  if (want) {
    const matches = items.filter((it) => {
      const got = normName(queueItemText(it));
      if (!got) return false;
      if (got === want) return true;
      if (got.indexOf(want) === 0) return true;
      const cut = got.endsWith('…') ? got.slice(0, -1) : got;
      if (cut.length >= 20 && want.indexOf(cut) === 0) return true;
      return false;
    });
    if (matches.length) return matches[Math.min(occ, matches.length - 1)];
  }
  if (!want && items.length) return items[Math.min(occ, items.length - 1)] || null;
  return null;
};
const pendingCard = (c) => {
  if (!c) return null;
  const pressed = [...c.querySelectorAll('button[aria-pressed]')].filter((b) => isShown(b) && !b.disabled);
  if (!pressed.length) return null;
  let el = pressed[0];
  for (let i = 0; i < 15 && el; i++) {
    const cls = typeof el.className === 'string' ? el.className : '';
    if (cls.indexOf('rounded-[32px]') !== -1) return el;
    el = el.parentElement;
  }
  return null;
};
// --- Bionic host RPC (React context -> main-process RPC ports) ---
// Moving a session and creating a project are not exposed in the DOM: the UI
// calls the host RPC ports directly. We find the same port object through the
// React context (fiber tree) and call the very same RPCs the desktop UI uses.
const isPortsObject = (v) => !!(v && typeof v === 'object' && v.appActions && v.deepLinkHandling && v.multiplexedNGSessions);
const portsFromFiber = (fiber) => {
  for (let f = fiber, d = 0; f && d < 260; d++, f = f.return) {
    const deps = f.dependencies && f.dependencies.firstContext;
    for (let p = deps, i = 0; p && i < 120; p = p.next, i++) {
      if (isPortsObject(p.memoizedValue)) return p.memoizedValue;
    }
  }
  return null;
};
const findBionicPorts = () => {
  if (isPortsObject(window.__pocketHarnessBionicPorts)) return window.__pocketHarnessBionicPorts;
  const seeds = [...document.querySelectorAll('[data-bionic-session-location], [data-bionic-session-composer]')].slice(0, 4);
  for (const el of seeds) {
    const k = Object.keys(el).find((x) => x.startsWith('__reactFiber$'));
    if (!k) continue;
    const ports = portsFromFiber(el[k]);
    if (ports) { window.__pocketHarnessBionicPorts = ports; return ports; }
  }
  const rootEl = document.getElementById('root') || document.body;
  const rk = rootEl ? Object.keys(rootEl).find((x) => x.startsWith('__reactContainer$')) : null;
  const first = rk && rootEl[rk] ? rootEl[rk].child : null;
  const queue = first ? [first] : [];
  let seen = 0;
  while (queue.length && seen < 20000) {
    const f = queue.shift();
    seen++;
    const v = f && f.memoizedProps ? f.memoizedProps.value : null;
    if (isPortsObject(v)) { window.__pocketHarnessBionicPorts = v; return v; }
    if (f && f.child) queue.push(f.child);
    if (f && f.sibling) queue.push(f.sibling);
  }
  return null;
};
const callBionicPort = async (portName, endpoint, params, timeoutMs) => {
  const ports = findBionicPorts();
  const port = ports && ports[portName];
  if (!port || typeof port.callRpc !== 'function') throw new Error('rpc_unavailable');
  let timer = null;
  try {
    return await Promise.race([
      port.callRpc(endpoint, params),
      new Promise((_, reject) => { timer = setTimeout(() => reject(new Error('rpc_timeout')), timeoutMs || 25000); }),
    ]);
  } catch (e) {
    try { delete window.__pocketHarnessBionicPorts; } catch {}
    throw e;
  } finally {
    if (timer) clearTimeout(timer);
  }
};
const describeCard = (card) => {
  if (!card) return null;
  const h2 = card.querySelector('h2');
  const title = h2 ? (h2.innerText || '').replace(/\\s+/g, ' ').trim() : '';
  const kids = [...card.children];
  const headerText = kids[0] ? (kids[0].innerText || '').trim() : '';
  let description = headerText;
  if (title && description.indexOf(title) === 0) description = description.slice(title.length).trim();
  const question = kids.length > 2 && kids[1] ? (kids[1].innerText || '').trim() : '';
  const buttons = [...card.querySelectorAll('button[aria-pressed]')].filter((b) => isShown(b) && !b.disabled);
  const choices = buttons.map((b) => (b.innerText || '').replace(/\\s+/g, ' ').trim()).filter(Boolean);
  // After a free-form choice is picked the "No, tell the agent…" button loses
  // aria-pressed while the detail box stays open — keep it selectable in the app.
  const detailOpen = [...card.querySelectorAll('[role="textbox"]')].some((e) => isShown(e) && /extra detail/i.test(e.getAttribute('aria-label') || ''));
  if (detailOpen) {
    const plain = [...card.querySelectorAll('button')]
      .filter((b) => isShown(b) && !b.disabled && b.getAttribute('aria-pressed') === null)
      .map((b) => (b.innerText || '').replace(/\\s+/g, ' ').trim())
      .find((t) => t && /^No, tell/i.test(t) && choices.indexOf(t) === -1);
    if (plain) choices.push(plain);
  };
  const text = (card.innerText || '').replace(/\\s+/g, ' ').trim();
  return { title: title, description: description, question: question, choices: choices, text: text };
};
`;

function buildExpression(args, body) {
  const decls = Object.keys(args || {})
    .map((k) => `const ${k} = ${JSON.stringify(args[k])};`)
    .join('\n');
  return `(async () => {\n${PREAMBLE}\n${decls}\n${body}\n})()`;
}

export function createControl(cdp) {
  const run = (args, body, timeoutMs = 15000) =>
    cdp.evaluate(buildExpression(args, body), { timeoutMs });

  /** Current state of the active composer (model, reasoning, send button, draft). */
  async function status() {
    return run({}, `
      const c = activeComposer();
      const tabs = [...document.querySelectorAll('[role="tab"][aria-selected="true"]')]
        .map((t) => (t.innerText || '').replace(/\\s+/g, ' ').trim())
        .filter(Boolean);
      return {
        active: !!c,
        composer: c ? composerInfo(c) : null,
        dialogOpen: !!composerDialog(),
        tabs: tabs,
        pending: c ? describeCard(pendingCard(c)) : null,
      };
    `, 8000);
  }

  /** Switch Bionic to the given session by clicking its sidebar button. */
  async function open(pid, sid) {
    return run({ pid: pid || '', sid }, `
      const a0 = activeComposer();
      if (a0 && composerSid(a0) === sid) return { ok: true, alreadyActive: true };
      const btn = findSidebarButton(pid, sid);
      if (!btn) return { ok: false, error: 'session_not_in_sidebar', active: composerSid(activeComposer()) };
      btn.click();
      const got = await waitFor(() => {
        const a = activeComposer();
        return a && composerSid(a) === sid ? a : null;
      }, 6000, 100);
      if (!got) return { ok: false, error: 'switch_timeout', active: composerSid(activeComposer()) };
      return { ok: true, alreadyActive: false };
    `, 12000);
  }

  /**
   * Type text into the active composer and press its primary action.
   * The primary button decides the semantics (same as desktop Bionic):
   *   idle               -> "Send"               (sends now)
   *   working, queueing  -> "Add to send queue"  (queued follow-up)
   *   working, no queue  -> "Send"               (sends and interrupts)
   */
  async function prompt(sid, text, attachments) {
    const att = Array.isArray(attachments) ? attachments : [];
    const safeText = typeof text === 'string' ? text : '';
    if (!safeText.trim() && att.length === 0) return { ok: false, error: 'text_required' };
    return run({ sid, text: safeText, att }, `
      const c = activeComposer();
      if (!c || composerSid(c) !== sid) return { ok: false, error: 'wrong_active_session', active: composerSid(c) };
      const ed = composerEditor(c);
      if (!ed) return { ok: false, error: 'no_editor' };
      ed.focus();
      const sel = window.getSelection();
      const range = document.createRange();
      range.selectNodeContents(ed);
      sel.removeAllRanges();
      sel.addRange(range);
      document.execCommand('delete');
      await sleep(60);
      const caretToEnd = () => {
        ed.focus();
        const s = window.getSelection();
        const r = document.createRange();
        r.selectNodeContents(ed);
        r.collapse(false);
        s.removeAllRanges();
        s.addRange(r);
      };
      // Attachments: paste synthetic File objects into the editor; Bionic's
      // paste handler uploads them to its own file store and inserts chips.
      const chipCount = () => ed.querySelectorAll('[contenteditable="false"]').length;
      let imported = 0;
      for (const a of att) {
        const bin = atob(a.b64 || '');
        const bytes = new Uint8Array(bin.length);
        for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
        const file = new File([bytes], a.name || 'file', { type: a.mime || 'application/octet-stream' });
        const dt = new DataTransfer();
        dt.items.add(file);
        const before = chipCount();
        caretToEnd();
        ed.dispatchEvent(new ClipboardEvent('paste', { clipboardData: dt, bubbles: true, cancelable: true }));
        const okChip = await waitFor(() => (chipCount() > before ? true : null), 30000, 150);
        if (!okChip) return { ok: false, error: 'attachment_import_failed', name: a.name || '', imported: imported };
        imported++;
        await sleep(150);
      }
      let got = plain(ed.textContent);
      if (shrink(text)) {
        if (shrink(got).indexOf(shrink(text)) === -1) {
          caretToEnd();
          document.execCommand('insertText', false, text);
          await sleep(180);
          got = plain(ed.textContent);
        }
        if (shrink(got).indexOf(shrink(text)) === -1) {
          caretToEnd();
          document.execCommand('insertText', false, text);
          await sleep(220);
          got = plain(ed.textContent);
        }
        if (shrink(got).indexOf(shrink(text)) === -1) {
          if (!imported) return { ok: false, error: 'insert_failed', got: got.slice(0, 160) };
          return { ok: false, error: 'text_mismatch', got: got.slice(0, 160), imported: imported };
        }
      } else if (!imported) {
        return { ok: false, error: 'insert_failed' };
      }
      const prim = composerPrimary(c);
      if (!prim) return { ok: false, error: 'no_primary_button' };
      let label = prim.getAttribute('aria-label') || '';
      if (label === 'Interrupt') {
        for (let i = 0; i < 20 && label === 'Interrupt'; i++) {
          await sleep(80);
          label = prim.getAttribute('aria-label') || '';
        }
      }
      if (!label || label === 'Interrupt') return { ok: false, error: 'send_button_not_ready', label: label };
      const active = activeComposer();
      if (!active || composerSid(active) !== sid || !c.contains(active)) {
        return { ok: false, error: 'active_changed_before_send', active: composerSid(activeComposer()) };
      }
      prim.click();
      const cleared = await waitFor(() => {
        const e2 = composerEditor(c);
        return e2 && shrink(e2.textContent) === '' ? true : null;
      }, 1500, 100);
      return { ok: true, action: label, queued: label !== 'Send', cleared: !!cleared, attachments: imported };
    `, att.length ? 180000 : 15000);
  }

  /** Stop the current turn of the active session (button reads "Interrupt"). */
  async function interrupt() {
    return run({}, `
      const c = activeComposer();
      if (!c) return { ok: false, error: 'no_composer' };
      const prim = composerPrimary(c);
      if (!prim) return { ok: false, error: 'no_primary_button' };
      const label = prim.getAttribute('aria-label') || '';
      if (label !== 'Interrupt') return { ok: false, error: 'not_working', label: label };
      prim.click();
      await sleep(300);
      return { ok: true, labelAfter: prim.getAttribute('aria-label') || '' };
    `, 10000);
  }

  /** Scrape the model list + reasoning levels from the model dialog (opens & closes it). */
  async function models() {
    return run({}, `
      const c = activeComposer();
      if (!c) return { ok: false, error: 'no_composer' };
      const before = composerInfo(c);
      const dlg = await openModelDialog(c, 2500);
      if (!dlg) return { ok: false, error: 'dialog_not_opened' };
      const options = [...dlg.querySelectorAll('button[data-bionic-model-picker-option]')].map((b) => {
        const selected = b.getAttribute('aria-selected') === 'true'
          || b.getAttribute('aria-current') === 'true'
          || b.getAttribute('data-state') === 'checked'
          || !!b.querySelector('svg[class*="check"], .lucide-check');
        return { name: (b.innerText || '').replace(/\\s+/g, ' ').trim(), selected: selected };
      }).filter((o) => o.name);
      let levels = [];
      const rt = dlg.querySelector('[data-bionic-reasoning-trigger]');
      const current = rt ? (rt.getAttribute('aria-label') || '').replace(/^Reasoning:\\s*/i, '') : '';
      if (rt) {
        const menu = await openReasoningMenu(rt);
        if (menu) {
          levels = [...menu.querySelectorAll('[role="menuitem"]')].map((m) => (m.innerText || '').trim()).filter(Boolean);
          pressEscape();
          await sleep(150);
        }
      }
      await closeModelDialog();
      return {
        ok: true,
        models: options,
        reasoning: { current: current, levels: levels },
        composer: composerInfo(c),
        before: before,
      };
    `, 15000);
  }

  /** Pick a model by its display name in the model dialog. */
  async function setModel(sid, name) {
    return run({ sid: sid || '', name }, `
      const c = activeComposer();
      if (!c || (sid && composerSid(c) !== sid)) return { ok: false, error: 'wrong_active_session', active: composerSid(c) };
      const dlg = await openModelDialog(c, 2500);
      if (!dlg) return { ok: false, error: 'dialog_not_opened' };
      const opts = [...dlg.querySelectorAll('button[data-bionic-model-picker-option]')];
      let target = opts.find((b) => normName(b.innerText) === normName(name));
      if (!target) target = opts.find((b) => normName(b.innerText).startsWith(normName(name)));
      if (!target) {
        const names = opts.map((b) => normName(b.innerText));
        await closeModelDialog();
        return { ok: false, error: 'model_not_found', models: names };
      }
      target.click();
      await waitFor(() => !composerDialog(), 2500, 100);
      await sleep(200);
      if (composerDialog()) await closeModelDialog();
      const info = composerInfo(c);
      const verified = normName(info.model) === normName(name);
      return { ok: true, verified: verified, model: info.model, reasoning: info.reasoning };
    `, 15000);
  }

  /** Pick a reasoning level ("Off" / "High" / "Max") in the model dialog. */
  async function setReasoning(sid, level) {
    return run({ sid: sid || '', level }, `
      const c = activeComposer();
      if (!c || (sid && composerSid(c) !== sid)) return { ok: false, error: 'wrong_active_session', active: composerSid(c) };
      const dlg = await openModelDialog(c, 2500);
      if (!dlg) return { ok: false, error: 'dialog_not_opened' };
      const rt = dlg.querySelector('[data-bionic-reasoning-trigger]');
      if (!rt) { await closeModelDialog(); return { ok: false, error: 'no_reasoning_trigger' }; }
      const menu = await openReasoningMenu(rt);
      if (!menu) { await closeModelDialog(); return { ok: false, error: 'reasoning_menu_not_opened' }; }
      const items = [...menu.querySelectorAll('[role="menuitem"]')];
      const item = items.find((m) => normName(m.innerText) === normName(level));
      if (!item) {
        const levels = items.map((m) => (m.innerText || '').trim());
        pressEscape();
        await sleep(150);
        await closeModelDialog();
        return { ok: false, error: 'level_not_found', levels: levels };
      }
      item.click();
      await sleep(350);
      await closeModelDialog();
      const info = composerInfo(c);
      return { ok: true, reasoning: info.reasoning, model: info.model, verified: normName(info.reasoning) === normName(level) };
    `, 15000);
  }

  /** Click "New Chat" in the sidebar; returns the id of the freshly opened empty session. */
  async function newChat() {
    return run({}, `
      const btn = [...document.querySelectorAll('button')].find((b) => isShown(b) && (
        (b.getAttribute('aria-label') || '') === 'New Chat' || (b.innerText || '').trim() === 'New Chat'
      ));
      if (!btn) return { ok: false, error: 'new_chat_button_not_found' };
      const before = composerSid(activeComposer());
      btn.click();
      await sleep(250);
      // The app opens a "New tab" that may need an explicit tab click to activate.
      const blankTab = [...document.querySelectorAll('[role="tab"]')].find((t) => {
        const s = (t.innerText || '').trim();
        return (s === 'New tab' || s === 'New Tab') && t.getAttribute('aria-selected') !== 'true';
      });
      if (blankTab) blankTab.click();
      const got = await waitFor(() => {
        const a = activeComposer();
        const s = composerSid(a);
        return s && s !== before ? a : null;
      }, 5000, 100);
      if (!got) return { ok: false, error: 'new_chat_timeout', before: before, active: composerSid(activeComposer()) };
      return { ok: true, sessionId: composerSid(got), previous: before };
    `, 12000);
  }

  /**
   * Answer a pending elicitation (approval card shown above the composer).
   * Clicks the choice whose label matches; when the choice wants extra text
   * ("Tell the agent what to do instead…") the click opens a text box +
   * Submit. Without freeForm we back out and report free_form_required so
   * the app can ask the user for text; with freeForm we fill it in and submit.
   */
  async function answer(sid, label, freeForm) {
    return run({ sid: sid || '', label: label || '', freeForm: freeForm || '' }, `
      const c = activeComposer();
      if (!c || (sid && composerSid(c) !== sid)) return { ok: false, error: 'wrong_active_session', active: composerSid(c) };
      const card = pendingCard(c);
      if (!card) return { ok: false, error: 'no_pending_elicitation' };
      const pressed = [...card.querySelectorAll('button[aria-pressed]')].filter((b) => isShown(b) && !b.disabled);
      const allButtons = [...card.querySelectorAll('button')].filter((b) => isShown(b) && !b.disabled);
      const wanted = normName(label);
      const choice = pressed.find((b) => normName(b.innerText) === wanted)
        || pressed.find((b) => (normName(b.innerText) || '').indexOf(wanted) !== -1)
        || allButtons.find((b) => normName(b.innerText) === wanted)
        || allButtons.find((b) => wanted && (normName(b.innerText) || '').indexOf(wanted) !== -1);
      const choiceLabels = () => pressed.map((b) => (b.innerText || '').replace(/\\s+/g, ' ').trim());
      const btnByText = (t) => [...card.querySelectorAll('button')].find((b) => isShown(b) && normName(b.innerText) === normName(t));
      const detail = () => [...card.querySelectorAll('[role="textbox"]')].find((e) => isShown(e) && /extra detail/i.test(e.getAttribute('aria-label') || ''));

      if (freeForm) {
        // Pick the free-form choice first when the detail box is not open yet.
        if (!detail()) {
          if (!choice) return { ok: false, error: 'choice_not_found', choices: choiceLabels() };
          choice.click();
          await waitFor(detail, 1200, 80);
        }
        const box = detail();
        if (!box) return { ok: false, error: 'detail_not_found' };
        box.focus();
        const sel = window.getSelection();
        const range = document.createRange();
        range.selectNodeContents(box);
        sel.removeAllRanges();
        sel.addRange(range);
        document.execCommand('delete');
        await sleep(50);
        document.execCommand('insertText', false, freeForm);
        await sleep(250);
        let got = (box.innerText || '').trim();
        if (!got) {
          box.focus();
          document.execCommand('insertText', false, freeForm);
          await sleep(250);
          got = (box.innerText || '').trim();
        }
        if (!got) return { ok: false, error: 'freeform_insert_failed' };
        const submit = btnByText('Submit');
        if (!submit) return { ok: false, error: 'submit_not_found' };
        submit.click();
        const gone = await waitFor(() => (pendingCard(c) ? null : true), 2500, 100);
        return { ok: true, choice: (choice ? (choice.innerText || '').trim() : label), freeForm: got, submitted: true, cardGone: !!gone };
      }

      // The free-form box may already be open from an earlier probe: report it
      // so the app asks for text instead of clicking around ("No, tell…" has no aria-pressed then).
      if (detail() && choice && choice.getAttribute('aria-pressed') === null) {
        return { ok: false, error: 'free_form_required', choice: (choice.innerText || '').trim() || label };
      }
      if (!choice) return { ok: false, error: 'choice_not_found', choices: choiceLabels() };
      const choiceText = (choice.innerText || '').replace(/\\s+/g, ' ').trim();
      choice.click();
      await sleep(280);
      if (btnByText('Submit')) {
        return { ok: false, error: 'free_form_required', choice: choiceText };
      }
      const gone = await waitFor(() => (pendingCard(c) ? null : true), 2500, 100);
      return { ok: true, choice: choiceText, submitted: true, cardGone: !!gone };
    `, 15000);
  }

  // -------------------------------------------------------------------------
  // Send queue: queued follow-up turns shown in a panel above the composer.
  // Items are matched by their text (Bionic renders the first ~120 chars).
  // -------------------------------------------------------------------------

  /** Remove a queued message from Bionic's send queue (trash button). */
  async function queueRemove(sid, expectedText, occurrence) {
    return run({ sid: sid || '', expectedText: expectedText || '', occurrence: occurrence || 0 }, `
      const c = activeComposer();
      if (!c || (sid && composerSid(c) !== sid)) return { ok: false, error: 'wrong_active_session', active: composerSid(c) };
      const it = findQueueItem(expectedText, occurrence);
      if (!it) return { ok: false, error: 'queue_item_not_found', count: queueItemList().length };
      const btn = it.querySelector('button[aria-label="Remove queued request"], button[aria-label="Cancel scheduled send"]');
      if (!btn) return { ok: false, error: 'remove_button_not_found' };
      btn.click();
      const gone = await waitFor(() => (queueItemList().indexOf(it) === -1 ? true : null), 2500, 80);
      return gone ? { ok: true } : { ok: false, error: 'remove_timeout' };
    `, 10000);
  }

  /** Toggle "Steer after tools" on a queued message. */
  async function queueSteer(sid, expectedText, occurrence, steering) {
    return run({ sid: sid || '', expectedText: expectedText || '', occurrence: occurrence || 0, steering: !!steering }, `
      const c = activeComposer();
      if (!c || (sid && composerSid(c) !== sid)) return { ok: false, error: 'wrong_active_session', active: composerSid(c) };
      const it = findQueueItem(expectedText, occurrence);
      if (!it) return { ok: false, error: 'queue_item_not_found', count: queueItemList().length };
      const sel = 'button[aria-label="Steer after tools"], button[aria-label="Cancel steering"]';
      const btn = it.querySelector(sel);
      if (!btn) return { ok: false, error: 'steer_button_not_found' };
      const pressed = btn.getAttribute('aria-pressed') === 'true' || (btn.getAttribute('aria-label') || '') === 'Cancel steering';
      if (pressed === steering) return { ok: true, steering: pressed, unchanged: true };
      btn.click();
      await sleep(450);
      return { ok: true, steering: steering, unchanged: false };
    `, 10000);
  }

  /** Edit a queued message: pencil -> composer enters "Save to queue" mode -> replace text -> save. */
  async function queueEdit(sid, expectedText, occurrence, newText) {
    return run({ sid: sid || '', expectedText: expectedText || '', occurrence: occurrence || 0, newText: newText || '' }, `
      const c = activeComposer();
      if (!c || (sid && composerSid(c) !== sid)) return { ok: false, error: 'wrong_active_session', active: composerSid(c) };
      const ed = composerEditor(c);
      const prim = composerPrimary(c);
      if (!ed || !prim) return { ok: false, error: 'no_editor' };
      if (!newText.trim()) return { ok: false, error: 'text_required' };
      const it = findQueueItem(expectedText, occurrence);
      if (!it) return { ok: false, error: 'queue_item_not_found', count: queueItemList().length };
      const pencil = it.querySelector('button[aria-label="Edit queued request"]');
      if (!pencil) return { ok: false, error: 'edit_button_not_found' };
      pencil.click();
      const entered = await waitFor(() => ((prim.getAttribute('aria-label') || '') === 'Save to queue' ? true : null), 3000, 80);
      if (!entered) return { ok: false, error: 'edit_mode_not_entered', label: prim.getAttribute('aria-label') || '' };
      const cancelEdit = () => {
        const p = activePane();
        const cb = p ? p.querySelector('button[aria-label="Cancel queued request edit"]') : null;
        if (cb) cb.click();
      };
      const setEditor = (text) => {
        ed.focus();
        const s = window.getSelection();
        const r = document.createRange();
        r.selectNodeContents(ed);
        s.removeAllRanges();
        s.addRange(r);
        document.execCommand('delete');
        document.execCommand('insertText', false, text);
      };
      setEditor(newText);
      await sleep(200);
      let got = plain(ed.textContent);
      if (shrink(got) !== shrink(newText)) {
        setEditor(newText);
        await sleep(250);
        got = plain(ed.textContent);
      }
      if (shrink(got) !== shrink(newText)) {
        cancelEdit();
        return { ok: false, error: 'text_mismatch', got: got.slice(0, 160) };
      }
      if ((prim.getAttribute('aria-label') || '') !== 'Save to queue') {
        cancelEdit();
        return { ok: false, error: 'edit_mode_lost', label: prim.getAttribute('aria-label') || '' };
      }
      prim.click();
      const saved = await waitFor(() => ((prim.getAttribute('aria-label') || '') === 'Save to queue' ? null : true), 4000, 100);
      if (!saved) return { ok: false, error: 'save_timeout' };
      await sleep(250);
      return { ok: true };
    `, 15000);
  }

  // -------------------------------------------------------------------------
  // Shell mode: the "Shell mode" combobox in the composer (command approvals)
  //   off | manualReview (Ask every time) | autoReview | allowAll
  // -------------------------------------------------------------------------

  async function shellMode(sid, value) {
    return run({ sid: sid || '', value: value || '' }, `
      const labels = { off: 'Off', manualReview: 'Ask every time', autoReview: 'Auto Review', allowAll: 'Allow all' };
      const label = labels[value] || '';
      if (!label) return { ok: false, error: 'bad_shell_mode' };
      const c = activeComposer();
      if (!c || (sid && composerSid(c) !== sid)) return { ok: false, error: 'wrong_active_session', active: composerSid(c) };
      const btn = c.querySelector('button[aria-label="Shell mode"]');
      if (!btn) return { ok: false, error: 'no_shell_mode_button' };
      btn.scrollIntoView({ block: 'nearest' });
      await sleep(120);
      const pt = (el, type, buttons) => {
        const r = el.getBoundingClientRect();
        const init = { bubbles: true, cancelable: true, composed: true, button: 0, buttons: buttons, clientX: r.left + r.width / 2, clientY: r.top + r.height / 2, pointerId: 1, pointerType: 'mouse', isPrimary: true };
        if (type === 'mousedown' || type === 'mouseup' || type === 'click') el.dispatchEvent(new MouseEvent(type, Object.assign({}, init, { detail: 1 })));
        else el.dispatchEvent(new PointerEvent(type, init));
      };
      const closeMenu = async () => {
        document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', code: 'Escape', keyCode: 27, which: 27, bubbles: true, cancelable: true }));
        await sleep(220);
      };
      pt(btn, 'pointerdown', 1);
      await sleep(120);
      pt(btn, 'pointerup', 0);
      pt(btn, 'mousedown', 0);
      pt(btn, 'mouseup', 0);
      pt(btn, 'click', 0);
      const opts = await waitFor(() => {
        const list = [...document.querySelectorAll('[role="option"]')];
        return list.length ? list : null;
      }, 2000, 80);
      if (!opts) return { ok: false, error: 'menu_not_opened' };
      const want = normName(label);
      const target = opts.find((o) => normName(o.innerText || '') === want)
        || opts.find((o) => normName(o.innerText || '').indexOf(want) === 0)
        || opts.find((o) => normName(o.innerText || '').indexOf(want) !== -1);
      if (!target) {
        const options = opts.map((o) => (o.innerText || '').split('\\n')[0].trim());
        await closeMenu();
        return { ok: false, error: 'option_not_found', options: options };
      }
      const checked = target.getAttribute('data-state') === 'checked';
      if (checked) {
        await closeMenu();
        return { ok: true, mode: value, changed: false };
      }
      const r = target.getBoundingClientRect();
      const pm = { bubbles: true, cancelable: true, composed: true, button: 0, buttons: 0, clientX: r.left + r.width / 2, clientY: r.top + r.height / 2, pointerId: 1, pointerType: 'mouse', isPrimary: true };
      target.dispatchEvent(new PointerEvent('pointermove', pm));
      await sleep(60);
      target.dispatchEvent(new PointerEvent('pointerup', pm));
      target.dispatchEvent(new MouseEvent('click', Object.assign({}, pm, { detail: 1 })));
      const closed = await waitFor(() => (document.querySelector('[role="listbox"]') ? null : true), 2000, 80);
      if (!closed) await closeMenu();
      await sleep(250);
      return { ok: true, mode: value, changed: true };
    `, 15000);
  }

  // -------------------------------------------------------------------------
  // Slash commands: the "/" suggestions menu in the composer ("Composer
  // suggestions"). Bionic runs a command only when its menu option is picked:
  // sending the text "/compact" as a message would just go to the model.
  // -------------------------------------------------------------------------

  /** Reads the "/" suggestions menu of the active composer and clears it afterwards. */
  async function slashCommands() {
    return run({}, `
      const NL = String.fromCharCode(10);
      const c = activeComposer();
      if (!c) return { ok: false, error: 'no_composer' };
      const ed = composerEditor(c);
      if (!ed) return { ok: false, error: 'no_editor' };
      if (plain(ed.textContent).trim()) return { ok: false, error: 'draft_not_empty' };
      const readOptions = () => {
        const lb = [...document.querySelectorAll('[role="listbox"]')].find((l) => isShown(l) && (l.getAttribute('aria-label') || '') === 'Composer suggestions');
        if (!lb) return null;
        return [...lb.querySelectorAll('[role="option"]')].map((o) => {
          const lines = (o.innerText || '').split(NL).map((s) => s.trim()).filter(Boolean);
          return { label: lines[0] || '', description: lines.slice(1).join(' ') };
        }).filter((x) => x.label);
      };
      const clearEditor = () => {
        ed.focus();
        const sel = window.getSelection();
        const range = document.createRange();
        range.selectNodeContents(ed);
        sel.removeAllRanges();
        sel.addRange(range);
        document.execCommand('delete');
      };
      ed.focus();
      document.execCommand('insertText', false, '/');
      const options = await waitFor(readOptions, 1800, 80);
      clearEditor();
      await sleep(140);
      if (!options || !options.length) return { ok: false, error: 'menu_not_opened' };
      return { ok: true, options: options };
    `, 8000);
  }

  /**
   * Runs a slash command through Bionic's "/" menu: types "/" + filter, picks
   * the option with the exact label and reports which kind of UI it opened:
   * direct (Compact/Archive/Fork), dialog (Rename Session), card (Code Review)
   * or template (Create Skill/Install Skill insert a chip into the composer).
   */
  async function slashCommand(sid, label, query) {
    return run({ sid: sid || '', label: label || '', query: query || '' }, `
      const NL = String.fromCharCode(10);
      const c = activeComposer();
      if (!c || (sid && composerSid(c) !== sid)) return { ok: false, error: 'wrong_active_session', active: composerSid(c) };
      const ed = composerEditor(c);
      if (!ed) return { ok: false, error: 'no_editor' };
      const clearEditor = (e) => {
        e.focus();
        const s = window.getSelection();
        const r = document.createRange();
        r.selectNodeContents(e);
        s.removeAllRanges();
        s.addRange(r);
        document.execCommand('delete');
      };
      clearEditor(ed);
      await sleep(140);
      ed.focus();
      document.execCommand('insertText', false, '/' + (query || ''));
      const readOptions = () => {
        const lb = [...document.querySelectorAll('[role="listbox"]')].find((l) => isShown(l) && (l.getAttribute('aria-label') || '') === 'Composer suggestions');
        if (!lb) return null;
        return [...lb.querySelectorAll('[role="option"]')];
      };
      const opts = await waitFor(readOptions, 2000, 80);
      const want = normName(label);
      const target = opts ? (opts.find((o) => normName((o.innerText || '').split(NL)[0]) === want) || null) : null;
      if (!target) {
        const have = (opts || []).map((o) => ((o.innerText || '').split(NL)[0] || '').trim()).filter(Boolean);
        clearEditor(ed);
        await sleep(100);
        return { ok: false, error: opts && opts.length ? 'slash_command_not_found' : 'slash_menu_not_opened', options: have };
      }
      target.scrollIntoView({ block: 'nearest' });
      const r = target.getBoundingClientRect();
      const pt = { bubbles: true, cancelable: true, composed: true, button: 0, clientX: r.left + r.width / 2, clientY: r.top + r.height / 2, pointerId: 1, pointerType: 'mouse', isPrimary: true };
      target.dispatchEvent(new PointerEvent('pointermove', pt));
      target.dispatchEvent(new PointerEvent('pointerdown', Object.assign({}, pt, { buttons: 1 })));
      target.dispatchEvent(new MouseEvent('mousedown', Object.assign({}, pt, { buttons: 1, detail: 1 })));
      target.dispatchEvent(new PointerEvent('pointerup', Object.assign({}, pt, { buttons: 0 })));
      target.dispatchEvent(new MouseEvent('mouseup', Object.assign({}, pt, { buttons: 0, detail: 1 })));
      target.click();
      await sleep(800);
      const dialog = [...document.querySelectorAll('[role="dialog"]')].find(isShown) || null;
      const card = [...c.querySelectorAll('button[aria-label="Cancel"]')].find(isShown) || null;
      const ed2 = composerEditor(c);
      const chip = ed2 ? ed2.querySelector('[contenteditable="false"]') : null;
      const left = plain(ed2 ? ed2.textContent : '').trim();
      let ui = 'direct';
      if (dialog) ui = 'dialog';
      else if (!ed2 && card) ui = 'card';
      else if (chip) ui = 'template';
      if (ui === 'direct' && ed2 && left.startsWith('/')) {
        clearEditor(ed2);
        await sleep(80);
        return { ok: false, error: 'slash_command_failed', editor: left.slice(0, 80) };
      }
      return {
        ok: true,
        ui: ui,
        label: label,
        dialogLabel: dialog ? (dialog.getAttribute('aria-label') || '') : '',
        editorCleared: left === '',
      };
    `, 15000);
  }

  /** Fills the "Rename session" dialog opened by the Rename Session command and saves it. */
  async function fillRenameDialog(name) {
    return run({ name: name || '' }, `
      const dlg = [...document.querySelectorAll('[role="dialog"]')].find((d) => isShown(d));
      if (!dlg) return { ok: false, error: 'dialog_not_found' };
      const input = [...dlg.querySelectorAll('input')].find(isShown) || dlg.querySelector('input');
      if (!input) return { ok: false, error: 'rename_input_not_found' };
      input.focus();
      const setter = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set;
      setter.call(input, name);
      input.dispatchEvent(new Event('input', { bubbles: true }));
      await sleep(160);
      const save = [...dlg.querySelectorAll('button')].find((b) => isShown(b) && !b.disabled && normName(b.innerText) === 'save');
      if (!save) return { ok: false, error: 'save_button_not_found' };
      save.click();
      const gone = await waitFor(() => ([...document.querySelectorAll('[role="dialog"]')].some(isShown) ? null : true), 2500, 100);
      return { ok: true, closed: !!gone };
    `, 10000);
  }

  /**
   * Moves a session to another project through Bionic's own RPC
   * (`moveSessionToProject`). Returns { ok, result: { sessionId, sourceRetained } }
   * or { ok: false, error, message }.
   */
  async function moveSessionToProject(sourcePid, sessionId, destinationPid) {
    return run({ sourcePid: sourcePid || '', sessionId: sessionId || '', destinationPid: destinationPid || '' }, `
      if (!sourcePid || !sessionId || !destinationPid) return { ok: false, error: 'bad_request' };
      if (sourcePid === destinationPid) return { ok: false, error: 'same_project' };
      try {
        const r = await callBionicPort('multiplexedNGSessions', 'moveSessionToProject', {
          device: { type: 'local' },
          projectIdentifier: sourcePid,
          sessionId: sessionId,
          destinationProjectIdentifier: destinationPid,
        }, 60000);
        return {
          ok: true,
          result: {
            sessionId: (r && r.sessionId) || sessionId,
            shortIdentifier: (r && r.shortIdentifier) || '',
            sourceRetained: !!(r && r.sourceRetained),
          },
        };
      } catch (e) {
        const message = String((e && e.message) || e || '').slice(0, 400);
        let error = 'move_failed';
        if (/session/i.test(message) && /not found/i.test(message)) error = 'session_not_found';
        else if (/project/i.test(message) && /not found/i.test(message)) error = 'destination_not_found';
        return { ok: false, error: error, message: message };
      }
    `, 70000);
  }

  /**
   * Creates a project through Bionic's own RPC (`createProject`). Bionic opens
   * the new project in its own window; the workspace window keeps being driven.
   * Returns { ok, project: { id, name, shortIdentifier } } or { ok:false, error, message }.
   */
  async function createProject(name, workingDirectory) {
    return run({ name: name || '', workingDirectory: workingDirectory || '' }, `
      if (!name) return { ok: false, error: 'name_required' };
      try {
        const params = { name: name, device: { type: 'local' } };
        if (workingDirectory) params.projectWorkingDirectoryPath = workingDirectory;
        const r = await callBionicPort('multiplexedProjects', 'createProject', params, 60000);
        if (!r || !r.projectIdentifier) return { ok: false, error: 'create_project_failed', message: 'empty createProject response' };
        return {
          ok: true,
          project: {
            id: r.projectIdentifier,
            name: r.projectName || name,
            shortIdentifier: r.shortIdentifier || '',
          },
        };
      } catch (e) {
        return { ok: false, error: 'create_project_failed', message: String((e && e.message) || e || '').slice(0, 400) };
      }
    `, 70000);
  }

  return { status, open, prompt, interrupt, models, setModel, setReasoning, newChat, answer, queueRemove, queueSteer, queueEdit, shellMode, slashCommands, slashCommand, fillRenameDialog, moveSessionToProject, createProject };
}
