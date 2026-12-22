/*
 * QR codes for pairing a phone with the gateway.
 *
 * The encoding itself comes from the vendored MIT library qrcode-generator
 * (Kazuhiko Arase) in vendor/qrcode-generator.cjs; this module only builds the
 * pairing URI and turns the module matrix into a compact SVG string.
 *
 * Pairing URI (what the phone scans):
 *   pocketharness://pair?v=1&host=<ip>&port=<port>&name=<hostname>&code=<XXXX-XXXX>&tls=<0|1>
 */

import qrcode from './vendor/qrcode-generator.cjs';

// Unambiguous alphabet for one-time pairing codes (no 0/O, 1/I/L).
export const PAIR_CODE_ALPHABET = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
export const PAIR_CODE_LENGTH = 8;

/** Formats 8 raw characters as XXXX-XXXX. */
export function formatPairCode(raw) {
  const s = String(raw || '').toUpperCase().replace(/[^A-Z0-9]/g, '');
  return s.length === 8 ? `${s.slice(0, 4)}-${s.slice(4)}` : s;
}

export function pairUri({ host, port, name = '', code = '', tls = false }) {
  const parts = ['v=1', `host=${encodeURIComponent(String(host || ''))}`, `port=${encodeURIComponent(String(port || ''))}`];
  if (name) parts.push(`name=${encodeURIComponent(String(name))}`);
  if (code) parts.push(`code=${encodeURIComponent(formatPairCode(code))}`);
  parts.push(`tls=${tls ? 1 : 0}`);
  return `pocketharness://pair?${parts.join('&')}`;
}

/** Boolean matrix (true = dark module) for a short text payload. */
export function qrMatrix(text, { ecc = 'M' } = {}) {
  if (typeof qrcode.stringToBytesFuncs === 'object' && qrcode.stringToBytesFuncs['UTF-8']) {
    qrcode.stringToBytes = qrcode.stringToBytesFuncs['UTF-8'];
  }
  const q = qrcode(0, ecc);
  q.addData(String(text));
  q.make();
  const n = q.getModuleCount();
  const m = [];
  for (let r = 0; r < n; r++) {
    const row = [];
    for (let c = 0; c < n; c++) row.push(!!q.isDark(r, c));
    m.push(row);
  }
  return m;
}

/**
 * SVG QR code: one <path> of dark modules, viewBox in module units, with the
 * quiet zone included. `label` becomes the accessible title.
 */
export function qrSvg(text, { size = 300, margin = 4, dark = '#E7EBEE', light = '#1B2024', label = 'QR code' } = {}) {
  const m = qrMatrix(text);
  const n = m.length;
  const total = n + margin * 2;
  const cmds = [];
  for (let r = 0; r < n; r++) {
    let c = 0;
    while (c < n) {
      if (!m[r][c]) { c++; continue; }
      let run = 1;
      while (c + run < n && m[r][c + run]) run++;
      cmds.push(`M${c + margin} ${r + margin}h${run}v1h-${run}z`);
      c += run;
    }
  }
  const title = String(label).replace(/[<&>"]/g, '');
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${total} ${total}" width="${size}" height="${size}" role="img" aria-label="${title}" shape-rendering="crispEdges">` +
    `<title>${title}</title>` +
    `<rect width="${total}" height="${total}" fill="${light}"/>` +
    `<path d="${cmds.join('')}" fill="${dark}"/>` +
    `</svg>`;
}
