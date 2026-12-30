/*
 * PocketHarness approval plugin for OpenCode.
 *
 * Installed by the gateway as
 *   ~/.config/opencode/plugin/pocketharness-approval.js
 * (or under $OPENCODE_CONFIG_DIR). OpenCode calls the `permission.ask` hook
 * whenever an action would normally prompt the user; the hook forwards the
 * request to the local PocketHarness gateway and waits for the answer from
 * the phone instead.
 *
 * The plugin is passive unless the POCKETHARNESS_APPROVAL_* environment is
 * set (the gateway sets it for every CLI process it starts), so OpenCode used
 * on its own keeps its normal behaviour.
 */
const APPROVAL_URL = process.env.POCKETHARNESS_APPROVAL_URL || '';
const APPROVAL_TOKEN = process.env.POCKETHARNESS_APPROVAL_TOKEN || '';
const SESSION_ID = process.env.POCKETHARNESS_SESSION_ID || '';
const WORKDIR = process.env.POCKETHARNESS_WORKDIR || '';
const TIMEOUT_MS = 570000;

async function askGateway(permission) {
  const p = permission && typeof permission === 'object' ? permission : {};
  const title = typeof p.title === 'string' ? p.title : '';
  const type = typeof p.type === 'string' ? p.type : 'tool';
  const input = { ...(p.metadata && typeof p.metadata === 'object' ? p.metadata : {}) };
  if (p.pattern !== undefined) input.pattern = p.pattern;
  const payload = {
    sessionId: SESSION_ID,
    toolName: title || type,
    toolInput: input,
    toolInputDescription: title,
    hookEventName: 'PermissionRequest',
    cliSessionId: typeof p.sessionID === 'string' ? p.sessionID : '',
    cwd: WORKDIR,
  };
  const res = await fetch(APPROVAL_URL, {
    method: 'POST',
    headers: { 'content-type': 'application/json', 'x-ph-approval-token': APPROVAL_TOKEN },
    body: JSON.stringify(payload),
    signal: AbortSignal.timeout(TIMEOUT_MS),
  });
  return res.json();
}

export default {
  id: 'pocketharness-approval',
  server: async () => ({
    'permission.ask': async (permission, output) => {
      if (!APPROVAL_URL || !APPROVAL_TOKEN || !SESSION_ID) return;
      try {
        const d = await askGateway(permission);
        output.status = d && d.behavior === 'allow' ? 'allow' : 'deny';
      } catch {
        output.status = 'deny';
      }
    },
  }),
};
