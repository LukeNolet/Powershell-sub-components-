#!/usr/bin/env node
/**
 * build-manifest.mjs - write components/manifest.json, the machine-readable catalogue.
 *
 * Source of truth: github.com/LukeNolet/Powershell-sub-components- tools/build-manifest.mjs
 * Only this repository runs it. The manifest is generated from three places, so nothing is
 * typed twice:
 *   - each component's header (Component, Version, Requires, Depends on, Purpose),
 *   - the function names defined in the file,
 *   - components/compat.json (PowerShell and Windows range, Administrator need, notes).
 * tools/assemble-tool.mjs reads the manifest to add a component to a tool together with
 * everything it depends on, in the right order.
 *
 * Usage:  node tools/build-manifest.mjs           rewrite components/manifest.json
 *         node tools/build-manifest.mjs --check   exit 1 when it is out of date (PR check)
 * No dependencies: Node 18+.
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const COMP = path.join(ROOT, 'components');
const OUT = path.join(COMP, 'manifest.json');
const compat = JSON.parse(fs.readFileSync(path.join(COMP, 'compat.json'), 'utf8'));

const files = [];
for (const group of fs.readdirSync(COMP, { withFileTypes: true })) {
  if (!group.isDirectory()) continue;
  for (const f of fs.readdirSync(path.join(COMP, group.name))) {
    if (/^Toolkit-[A-Za-z0-9]+\.ps1$/.test(f)) files.push({ group: group.name, file: f });
  }
}
files.sort((a, b) => a.file.localeCompare(b.file));
const names = files.map((f) => f.file.replace(/\.ps1$/, ''));
const shortOf = (n) => n.replace(/^Toolkit-/, '');

// Header lines look like "# Key      : value" with continuation lines "#             more".
function readHeader(text) {
  const h = {};
  let key = null;
  for (const raw of text.replace(/\r\n/g, '\n').split('\n').slice(0, 80)) {
    if (/^# =+$/.test(raw) && key !== null) break;
    const m = raw.match(/^# ([A-Za-z][A-Za-z ]*?)\s*: (.*)$/);
    if (m) { key = m[1].trim(); h[key] = m[2]; continue; }
    const c = raw.match(/^#\s{2,}(.*)$/);
    if (c && key) h[key] += ' ' + c[1];
    else if (!/^#/.test(raw)) break;
  }
  return h;
}

function parseDepends(self, text) {
  const required = [];
  const optional = [];
  if (!text || /^\s*(none|nothing)\b/i.test(text)) return { required, optional };
  for (const clause of text.split(/;|,(?![^()]*\))/)) {
    const isOptional = /optional/i.test(clause);
    for (const n of names) {
      if (n === self) continue;
      const re = new RegExp(`(^|[^A-Za-z0-9])(${n}|${shortOf(n)})(\\.ps1|[^A-Za-z0-9]|$)`, 'i');
      if (re.test(clause)) (isOptional ? optional : required).push(n);
    }
  }
  return { required: [...new Set(required)].sort(), optional: [...new Set(optional)].sort() };
}

const merge = (base, over) => ({ ...base, ...(over || {}) });
const manifest = { generatedBy: 'tools/build-manifest.mjs', components: [] };
for (const { group, file } of files) {
  const name = file.replace(/\.ps1$/, '');
  const text = fs.readFileSync(path.join(COMP, group, file), 'latin1');
  const h = readHeader(text);
  const dep = parseDepends(name, h['Depends on']);
  const fnames = [...text.matchAll(/^function\s+([A-Za-z]+-Toolkit[A-Za-z0-9]+)/gm)].map((m) => m[1]);
  const o = compat.components[name] || {};
  const d = compat.defaults;
  manifest.components.push({
    name,
    path: `components/${group}/${file}`,
    group,
    version: (h.Version || '').trim(),
    purpose: (h.Purpose || '').replace(/\s+/g, ' ').trim().split(/ {2,}| - /)[0].slice(0, 160),
    dependsOn: dep.required,
    optionalDependsOn: dep.optional,
    functions: fnames,
    powershell: merge(d.powershell, o.powershell),
    windows: merge(d.windows, o.windows),
    architectures: o.architectures || d.architectures,
    admin: o.admin || d.admin,
    notes: o.notes || '',
  });
}
for (const n of Object.keys(compat.components)) {
  if (!names.includes(n)) { console.error(`[FAIL] compat.json lists ${n}, which is not a component`); process.exit(1); }
}
for (const c of manifest.components) {
  if (!c.version) { console.error(`[FAIL] ${c.path}: no Version header`); process.exit(1); }
  for (const d of [...c.dependsOn, ...c.optionalDependsOn]) {
    if (!names.includes(d)) { console.error(`[FAIL] ${c.name}: depends on unknown ${d}`); process.exit(1); }
  }
}
const json = JSON.stringify(manifest, null, 2) + '\n';
if (process.argv.includes('--check')) {
  const cur = fs.existsSync(OUT) ? fs.readFileSync(OUT, 'utf8') : '';
  if (cur !== json) { console.error('[FAIL] components/manifest.json is out of date. Run: node tools/build-manifest.mjs'); process.exit(1); }
  console.log(`[ OK ] components/manifest.json matches ${manifest.components.length} components`);
} else {
  fs.writeFileSync(OUT, json);
  console.log(`[ OK ] wrote components/manifest.json (${manifest.components.length} components)`);
}
