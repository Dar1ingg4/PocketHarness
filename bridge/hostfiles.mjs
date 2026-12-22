/*
 * Host storage browser ("hostFiles" scope).
 *
 * A device granted the "hostFiles" permission may look through folders on the
 * PC that runs the gateway and attach files from there to a task. Browsing
 * never leaves the allowed roots: by default the user's home folder, the
 * usual user folders and (on Windows) the local drives. Set
 * POCKETHARNESS_HOST_ROOTS to a list of folders separated by the platform
 * path delimiter (":" on POSIX, ";" on Windows) to narrow that down.
 */

import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

export const MAX_HOST_FILE_BYTES = 25 * 1024 * 1024;
const MAX_LIST_ENTRIES = 500;

// Never listed: dot entries plus OS clutter.
const SKIP_NAMES = new Set([
  '$recycle.bin', 'system volume information', 'config.msi', 'pagefile.sys',
  'hiberfil.sys', 'swapfile.sys', 'desktop.ini', 'thumbs.db',
]);

const MIME_BY_EXT = {
  png: 'image/png', jpg: 'image/jpeg', jpeg: 'image/jpeg', gif: 'image/gif',
  webp: 'image/webp', bmp: 'image/bmp', svg: 'image/svg+xml', ico: 'image/x-icon',
  heic: 'image/heic', avif: 'image/avif', tif: 'image/tiff', tiff: 'image/tiff',
  pdf: 'application/pdf', zip: 'application/zip', gz: 'application/gzip',
  '7z': 'application/x-7z-compressed', rar: 'application/vnd.rar', tar: 'application/x-tar',
  txt: 'text/plain', md: 'text/markdown', log: 'text/plain', csv: 'text/csv',
  json: 'application/json', xml: 'application/xml', yml: 'text/plain', yaml: 'text/plain',
  ini: 'text/plain', html: 'text/html', css: 'text/css', js: 'text/plain', mjs: 'text/plain',
  ts: 'text/plain', py: 'text/plain', dart: 'text/plain', java: 'text/plain', kt: 'text/plain',
  c: 'text/plain', h: 'text/plain', cpp: 'text/plain', cs: 'text/plain', go: 'text/plain',
  rs: 'text/plain', sh: 'text/plain', sql: 'text/plain',
  mp3: 'audio/mpeg', wav: 'audio/wav', ogg: 'audio/ogg', m4a: 'audio/mp4',
  mp4: 'video/mp4', webm: 'video/webm', mov: 'video/quicktime', mkv: 'video/x-matroska',
  doc: 'application/msword',
  docx: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  xls: 'application/vnd.ms-excel',
  xlsx: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  ppt: 'application/vnd.ms-powerpoint',
  pptx: 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
};

export function hostMime(name) {
  const s = String(name || '');
  const dot = s.lastIndexOf('.');
  const ext = dot > 0 ? s.slice(dot + 1).toLowerCase() : '';
  return MIME_BY_EXT[ext] || 'application/octet-stream';
}

function isDirSafe(p) {
  try {
    return fs.statSync(p).isDirectory();
  } catch {
    return false;
  }
}

function realOr(p) {
  try {
    return fs.realpathSync(p);
  } catch {
    return p;
  }
}

// Is `target` the same as, or inside, one of `roots`? (path.relative is
// case-insensitive on Windows.)
function insideRoots(target, roots) {
  for (const r of roots) {
    const rel = path.relative(r.path, target);
    if (rel === '' || (!rel.startsWith('..') && !path.isAbsolute(rel))) return true;
  }
  return false;
}

function rootName(p) {
  const base = path.basename(p);
  return base || p;
}

/** Folders the phone is allowed to browse (quick-access roots). */
export function hostRoots() {
  const raw = [];
  const env = String(process.env.POCKETHARNESS_HOST_ROOTS || '').trim();
  if (env) {
    for (const part of env.split(path.delimiter)) {
      if (part.trim()) raw.push(part.trim());
    }
  } else {
    const home = os.homedir();
    raw.push(home);
    for (const name of ['Desktop', 'Documents', 'Downloads', 'Pictures']) raw.push(path.join(home, name));
    if (process.platform === 'win32') {
      for (let c = 65; c <= 90; c++) {
        const drive = `${String.fromCharCode(c)}:\\`;
        try {
          if (fs.existsSync(drive)) raw.push(drive);
        } catch {}
      }
    }
  }
  const out = [];
  for (const r of raw) {
    let p;
    try {
      p = path.resolve(r);
    } catch {
      continue;
    }
    if (!isDirSafe(p)) continue;
    const real = realOr(p);
    if (out.some((x) => x.real === real)) continue;
    out.push({ name: rootName(p), path: p, real });
  }
  return out;
}

function resolveInsideRoots(raw, { defaultToFirstRoot }) {
  const roots = hostRoots();
  if (!roots.length) {
    return { ok: false, status: 400, error: 'host_roots_unavailable', message: 'No host folders are available on the PC' };
  }
  let p = String(raw == null ? '' : raw).trim();
  if (!p) {
    if (!defaultToFirstRoot) return { ok: false, status: 400, error: 'path_required', message: 'A path is required' };
    p = roots[0].path;
  }
  try {
    p = path.resolve(p);
  } catch {
    return { ok: false, status: 400, error: 'bad_path', message: 'Invalid path' };
  }
  if (!insideRoots(p, roots)) {
    return { ok: false, status: 403, error: 'outside_roots', message: 'This path is outside the folders shared from the PC' };
  }
  let real;
  try {
    real = fs.realpathSync(p);
  } catch {
    return { ok: false, status: 404, error: 'host_path_not_found', message: 'Folder or file not found on the PC' };
  }
  // A symlink inside a shared folder must not lead out of the shared roots.
  if (!insideRoots(real, roots.map((r) => ({ path: r.real })))) {
    return { ok: false, status: 403, error: 'outside_roots', message: 'This path is outside the folders shared from the PC' };
  }
  return { ok: true, path: real, roots };
}

/**
 * Lists a folder of the host's storage. With an empty path the first root
 * (the user's home folder) is listed.
 */
export function listHostDir(rawPath) {
  const r = resolveInsideRoots(rawPath, { defaultToFirstRoot: true });
  if (!r.ok) return r;
  let st;
  try {
    st = fs.statSync(r.path);
  } catch {
    return { ok: false, status: 404, error: 'host_path_not_found', message: 'Folder not found on the PC' };
  }
  if (!st.isDirectory()) {
    return { ok: false, status: 400, error: 'host_path_not_a_directory', message: 'This path is not a folder' };
  }
  let names;
  try {
    names = fs.readdirSync(r.path);
  } catch {
    return { ok: false, status: 403, error: 'host_path_denied', message: 'The PC denied access to this folder' };
  }
  const entries = [];
  let truncated = false;
  for (const name of names) {
    if (name.startsWith('.') || SKIP_NAMES.has(name.toLowerCase())) continue;
    const full = path.join(r.path, name);
    let s;
    try {
      s = fs.statSync(full);
    } catch {
      continue;
    }
    if (s.isDirectory()) {
      entries.push({ name, path: full, kind: 'dir' });
    } else if (s.isFile()) {
      entries.push({ name, path: full, kind: 'file', size: s.size, mime: hostMime(name) });
    }
  }
  entries.sort((a, b) => {
    const ad = a.kind === 'dir';
    const bd = b.kind === 'dir';
    if (ad !== bd) return ad ? -1 : 1;
    return a.name.localeCompare(b.name, undefined, { numeric: true, sensitivity: 'base' });
  });
  if (entries.length > MAX_LIST_ENTRIES) {
    entries.length = MAX_LIST_ENTRIES;
    truncated = true;
  }
  const dir = path.dirname(r.path);
  const parent = dir !== r.path && insideRoots(dir, r.roots) ? dir : null;
  return {
    ok: true,
    path: r.path,
    parent,
    roots: r.roots.map((x) => ({ name: x.name, path: x.path, kind: 'root' })),
    entries,
    truncated,
  };
}

/**
 * Reads a file from the host's storage to attach it to a prompt.
 * Returns { ok: true, name, size, mime, buffer } or { ok: false, error, message }.
 */
export function readHostFile(rawPath) {
  const r = resolveInsideRoots(rawPath, { defaultToFirstRoot: false });
  if (!r.ok) return { ok: false, error: r.error, message: r.message };
  let st;
  try {
    st = fs.statSync(r.path);
  } catch {
    return { ok: false, error: 'host_file_not_found', message: 'File not found on the PC' };
  }
  if (st.isDirectory()) {
    return { ok: false, error: 'host_file_not_a_file', message: 'This path is a folder, not a file' };
  }
  if (!st.isFile()) {
    return { ok: false, error: 'host_file_not_a_file', message: 'This path is not a regular file' };
  }
  if (st.size > MAX_HOST_FILE_BYTES) {
    return { ok: false, error: 'host_file_too_large', message: 'The file is larger than 25 MB' };
  }
  let buffer;
  try {
    buffer = fs.readFileSync(r.path);
  } catch {
    return { ok: false, error: 'host_file_unreadable', message: 'The PC could not read this file' };
  }
  return { ok: true, name: path.basename(r.path), size: buffer.length, mime: hostMime(r.path), buffer };
}
