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
  async function prompt(sid, text) {
    return run({ sid, text }, `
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
      document.execCommand('insertText', false, text);
      await sleep(150);
      let got = plain(ed.textContent);
      if (!shrink(got)) {
        ed.focus();
        document.execCommand('insertText', false, text);
        await sleep(220);
        got = plain(ed.textContent);
      }
      if (!shrink(got)) return { ok: false, error: 'insert_failed' };
      if (shrink(got) !== shrink(text)) return { ok: false, error: 'text_mismatch', got: got.slice(0, 160) };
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
      return { ok: true, action: label, queued: label !== 'Send', cleared: !!cleared };
    `, 15000);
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

  return { status, open, prompt, interrupt, models, setModel, setReasoning, newChat, answer };
}
