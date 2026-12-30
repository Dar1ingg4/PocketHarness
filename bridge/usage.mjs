/*
 * Usage limits for the CLI harnesses that have their own subscription plan:
 * Claude Code (Anthropic) and OpenAI Codex CLI (ChatGPT).
 *
 * Both CLIs keep their OAuth login on disk and expose a small usage endpoint
 * that reports the 5-hour and weekly windows. The gateway reads the same
 * credentials and asks the same endpoints, then normalises the answer into
 * the billing shape the app already renders for LM Studio Bionic
 * ({ ok, supported, available, generatedAtIso, account, plan, limits }).
 *
 * Nothing secret is returned to the phone: only percentages, reset times and
 * the plan name.
 *
 * Environment overrides (tests, proxies):
 *   CLAUDE_CONFIG_DIR                 Claude Code config folder (default ~/.claude)
 *   CODEX_HOME                        Codex CLI config folder (default ~/.codex)
 *   POCKETHARNESS_CLAUDE_USAGE_URL    default https://api.anthropic.com/api/oauth/usage
 *   POCKETHARNESS_CODEX_USAGE_URL     default https://chatgpt.com/backend-api/wham/usage
 */
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const CLAUDE_USAGE_URL = 'https://api.anthropic.com/api/oauth/usage';
const CODEX_USAGE_URL = 'https://chatgpt.com/backend-api/wham/usage';
const CACHE_MS = 30 * 1000;

const cache = new Map(); // key -> { at, value }

function unavailable(extra = {}) {
  return { ok: true, supported: true, available: false, limits: [], ...extra };
}

function clampBp(v) {
  const n = Number(v);
  if (!Number.isFinite(n)) return 0;
  return Math.max(0, Math.min(10000, Math.round(n)));
}

function windowFromRemaining(remainingBasisPoints, resetsAtIso) {
  const bp = clampBp(remainingBasisPoints);
  return {
    limitMicrocredits: null,
    remainingMicrocredits: null,
    remainingBasisPoints: bp,
    resetsAtIso: typeof resetsAtIso === 'string' && resetsAtIso ? resetsAtIso : null,
    canFundNextRequest: bp > 0,
  };
}

// used_percent (0..100) -> remaining basis points (10000 = untouched).
function windowFromUsedPercent(usedPercent, resetAt) {
  const used = Number(usedPercent);
  if (!Number.isFinite(used)) return null;
  const remaining = Math.max(0, Math.min(100, 100 - used));
  let iso = null;
  if (typeof resetAt === 'string' && resetAt) iso = resetAt;
  else if (Number.isFinite(Number(resetAt)) && Number(resetAt) > 0) {
    // Unix seconds (Codex) or milliseconds (anything else).
    const n = Number(resetAt);
    iso = new Date(n > 1e12 ? n : n * 1000).toISOString();
  }
  return windowFromRemaining(remaining * 100, iso);
}

// ---- Claude Code ---------------------------------------------------------------

const CLAUDE_PLANS = {
  pro: 'Claude Pro',
  max: 'Claude Max',
  team: 'Claude Team',
  enterprise: 'Claude Enterprise',
};

/**
 * Normalises GET https://api.anthropic.com/api/oauth/usage:
 *   { five_hour: { utilization, resets_at }, seven_day: { utilization, resets_at },
 *     seven_day_opus: {...}|null, seven_day_sonnet: {...}|null }
 */
export function claudeUsagePayload(raw, { subscriptionType = '', now = Date.now() } = {}) {
  const r = raw && typeof raw === 'object' ? raw : null;
  if (!r) return unavailable();
  const five = r.five_hour && typeof r.five_hour === 'object'
    ? windowFromUsedPercent(r.five_hour.utilization, r.five_hour.resets_at) : null;
  const week = r.seven_day && typeof r.seven_day === 'object'
    ? windowFromUsedPercent(r.seven_day.utilization, r.seven_day.resets_at) : null;
  const limits = [];
  if (five || week) {
    limits.push({
      category: 'base',
      modelIdentifier: null,
      modelLabel: null,
      ...(five ? { fiveHour: five } : {}),
      ...(week ? { weekly: week } : {}),
    });
  }
  for (const [key, id, label] of [
    ['seven_day_opus', 'opus', 'Claude Opus'],
    ['seven_day_sonnet', 'sonnet', 'Claude Sonnet'],
  ]) {
    const w = r[key] && typeof r[key] === 'object' ? windowFromUsedPercent(r[key].utilization, r[key].resets_at) : null;
    if (w) limits.push({ category: null, modelIdentifier: id, modelLabel: label, weekly: w });
  }
  if (!limits.length) return unavailable();
  const sub = String(subscriptionType || '').toLowerCase();
  const planName = CLAUDE_PLANS[sub] || '';
  return {
    ok: true,
    supported: true,
    available: true,
    generatedAtIso: new Date(now).toISOString(),
    account: { type: 'personal', organization: null },
    plan: planName ? { name: planName, monthlyPriceMicrodollars: null } : null,
    limits,
  };
}

function claudeCredentials(env, home) {
  const dir = env.CLAUDE_CONFIG_DIR ? path.resolve(env.CLAUDE_CONFIG_DIR) : path.join(home, '.claude');
  const candidates = [path.join(dir, '.credentials.json'), path.join(dir, 'credentials.json')];
  for (const file of candidates) {
    try {
      const j = JSON.parse(fs.readFileSync(file, 'utf8'));
      const oauth = j && j.claudeAiOauth && typeof j.claudeAiOauth === 'object' ? j.claudeAiOauth : null;
      if (oauth && typeof oauth.accessToken === 'string' && oauth.accessToken) {
        return { token: oauth.accessToken, subscriptionType: typeof oauth.subscriptionType === 'string' ? oauth.subscriptionType : '' };
      }
    } catch {}
  }
  return null;
}

export async function claudeUsage({ fresh = false, env = process.env, home = os.homedir(), fetchImpl = globalThis.fetch, now = Date.now } = {}) {
  const key = `claude:${env.CLAUDE_CONFIG_DIR || home}`;
  const cached = cache.get(key);
  if (!fresh && cached && Date.now() - cached.at < CACHE_MS) return cached.value;
  const creds = claudeCredentials(env, home);
  if (!creds) {
    const out = unavailable();
    cache.set(key, { at: Date.now(), value: out });
    return out;
  }
  const url = env.POCKETHARNESS_CLAUDE_USAGE_URL || CLAUDE_USAGE_URL;
  let out = unavailable();
  try {
    const res = await fetchImpl(url, {
      headers: {
        Authorization: `Bearer ${creds.token}`,
        'anthropic-beta': 'oauth-2025-04-20',
        Accept: 'application/json',
        'User-Agent': 'PocketHarness',
      },
      signal: AbortSignal.timeout(10000),
    });
    if (res.ok) {
      let j = null;
      try { j = await res.json(); } catch {}
      out = claudeUsagePayload(j, { subscriptionType: creds.subscriptionType, now: now() });
    }
  } catch {}
  cache.set(key, { at: Date.now(), value: out });
  return out;
}

// ---- Codex CLI -----------------------------------------------------------------

const CODEX_PLANS = {
  free: { name: 'ChatGPT Free', price: null },
  plus: { name: 'ChatGPT Plus', price: '20000000' },
  pro: { name: 'ChatGPT Pro', price: '200000000' },
  team: { name: 'ChatGPT Team', price: null },
  business: { name: 'ChatGPT Business', price: null },
  enterprise: { name: 'ChatGPT Enterprise', price: null },
  edu: { name: 'ChatGPT Edu', price: null },
};

/**
 * Normalises GET https://chatgpt.com/backend-api/wham/usage:
 *   { plan_type, rate_limit: { primary_window: { used_percent, reset_at, limit_window_seconds },
 *                              secondary_window: {...} }, credits: {...} }
 */
export function codexUsagePayload(raw, { planType = '', now = Date.now() } = {}) {
  const r = raw && typeof raw === 'object' ? raw : null;
  if (!r) return unavailable();
  const rl = r.rate_limit && typeof r.rate_limit === 'object' ? r.rate_limit
    : (r.rate_limits && typeof r.rate_limits === 'object' ? r.rate_limits : null);
  if (!rl) return unavailable();
  let five = null;
  let week = null;
  for (const w of [rl.primary_window || rl.primary || null, rl.secondary_window || rl.secondary || null]) {
    if (!w || typeof w !== 'object') continue;
    const win = windowFromUsedPercent(w.used_percent, w.reset_at !== undefined ? w.reset_at : w.resets_at);
    if (!win) continue;
    const secs = Number(w.limit_window_seconds !== undefined ? w.limit_window_seconds : w.window_seconds);
    const isShort = Number.isFinite(secs) && secs > 0 ? secs <= 12 * 3600 : (!five && !week);
    if (isShort) { if (!five) five = win; else if (!week) week = win; } else if (!week) week = win;
  }
  if (!five && !week) return unavailable();
  const pt = String((r.plan_type || planType || '')).toLowerCase();
  const plan = CODEX_PLANS[pt] || (pt ? { name: `ChatGPT ${pt.charAt(0).toUpperCase()}${pt.slice(1)}`, price: null } : null);
  return {
    ok: true,
    supported: true,
    available: true,
    generatedAtIso: new Date(now).toISOString(),
    account: { type: 'personal', organization: null },
    plan: plan ? { name: plan.name, monthlyPriceMicrodollars: plan.price } : null,
    limits: [{
      category: 'base',
      modelIdentifier: null,
      modelLabel: null,
      ...(five ? { fiveHour: five } : {}),
      ...(week ? { weekly: week } : {}),
    }],
  };
}

function codexCredentials(env, home) {
  const dir = env.CODEX_HOME ? path.resolve(env.CODEX_HOME) : path.join(home, '.codex');
  try {
    const j = JSON.parse(fs.readFileSync(path.join(dir, 'auth.json'), 'utf8'));
    const tokens = j && j.tokens && typeof j.tokens === 'object' ? j.tokens : null;
    if (tokens && typeof tokens.access_token === 'string' && tokens.access_token) {
      return { token: tokens.access_token, accountId: typeof tokens.account_id === 'string' ? tokens.account_id : '' };
    }
  } catch {}
  return null;
}

export async function codexUsage({ fresh = false, env = process.env, home = os.homedir(), fetchImpl = globalThis.fetch, now = Date.now } = {}) {
  const key = `codex:${env.CODEX_HOME || home}`;
  const cached = cache.get(key);
  if (!fresh && cached && Date.now() - cached.at < CACHE_MS) return cached.value;
  const creds = codexCredentials(env, home);
  if (!creds) {
    const out = unavailable();
    cache.set(key, { at: Date.now(), value: out });
    return out;
  }
  const url = env.POCKETHARNESS_CODEX_USAGE_URL || CODEX_USAGE_URL;
  let out = unavailable();
  try {
    const headers = {
      Authorization: `Bearer ${creds.token}`,
      Accept: 'application/json',
      'User-Agent': 'PocketHarness',
    };
    if (creds.accountId) headers['chatgpt-account-id'] = creds.accountId;
    const res = await fetchImpl(url, { headers, signal: AbortSignal.timeout(10000) });
    if (res.ok) {
      let j = null;
      try { j = await res.json(); } catch {}
      out = codexUsagePayload(j, { now: now() });
    }
  } catch {}
  cache.set(key, { at: Date.now(), value: out });
  return out;
}

// Test helper: forget cached snapshots.
export function clearUsageCache() {
  cache.clear();
}
