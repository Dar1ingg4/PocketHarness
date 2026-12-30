/*
 * PocketHarness approval plugin for DeepSeek Harness (dsh, Cordis).
 *
 * The gateway inserts this plugin into the headless profile with a per-run
 * `--patch` overlay:
 *   - insert:
 *       - id: pocketharness-approval
 *         name: '/absolute/path/to/bridge/plugins/dsh-approval.mjs'
 *
 * It answers the `approval/request` waterfall (normally handled by a UI
 * answerer) by asking the PocketHarness gateway, which shows the request on
 * the phone. Returns the closed outcome the service expects:
 * `'allowed-once'` when the phone allows the tool, `'rejected'` otherwise.
 *
 * Without the POCKETHARNESS_APPROVAL_* environment the listener delegates to
 * the next answerer (`next()`), so the plugin never changes a normal run.
 */
export const name = 'pocketharness-approval';

export function apply(ctx) {
  ctx.on('approval/request', async (req, next) => {
    const url = process.env.POCKETHARNESS_APPROVAL_URL || '';
    const token = process.env.POCKETHARNESS_APPROVAL_TOKEN || '';
    const sessionId = process.env.POCKETHARNESS_SESSION_ID || '';
    if (!url || !token || !sessionId || !req) return next();
    const payload = {
      sessionId,
      toolName: String(req.toolName || 'tool'),
      toolInput: null,
      toolInputDescription: typeof req.reason === 'string' ? req.reason : '',
      hookEventName: 'PermissionRequest',
      cliSessionId: '',
      cwd: process.env.POCKETHARNESS_WORKDIR || '',
    };
    try {
      const res = await fetch(url, {
        method: 'POST',
        headers: { 'content-type': 'application/json', 'x-ph-approval-token': token },
        body: JSON.stringify(payload),
        signal: AbortSignal.timeout(570000),
      });
      const d = await res.json();
      return d && d.behavior === 'allow' ? 'allowed-once' : 'rejected';
    } catch {
      return 'rejected';
    }
  });
}
