// Media server coverage gate: every function and sub in the Plex and request server code must be
// called from a test (tests/*.test.brs). Device-only seams are instead required to have a stand-in
// in tests/support, so the fakes cannot drift from what the code calls. Exits 1 on any gap.
import { readdirSync, readFileSync } from 'node:fs';
import { posix } from 'node:path';
import { mediaServerFiles } from './media-server-files.mjs';

const { join } = posix;

const sourceFiles = mediaServerFiles();

// The files that only reach the device (registry, network, files, nodes). Tests run against fakes
// of these, so each function here must have a same-named stand-in in tests/support instead.
const seams = new Set(['source/MediaServerRegistry.brs', 'components/MediaServerHttp.brs', 'components/MediaServerNodes.brs']);

// Functions no test calls on purpose, each with the reason. Keep this short.
// Example: { someSub: 'why no test can reach it' }. Empty today: every function is called.
const allowlist = {};

const definition = /^[ \t]*(?:function|sub)[ \t]+([A-Za-z_][A-Za-z0-9_]*)/gim;
const names = (text) => [...text.matchAll(definition)].map((match) => match[1]);
const stripComments = (text) => text.split('\n').map((line) => line.replace(/'.*$/, '')).join('\n');

const tests = readdirSync('tests').filter((name) => name.endsWith('.test.brs')).map((name) => stripComments(readFileSync(join('tests', name), 'utf8'))).join('\n');
const support = readdirSync('tests/support').filter((name) => name.endsWith('.brs')).map((name) => readFileSync(join('tests/support', name), 'utf8')).join('\n');
const supportNames = new Set(names(support).map((name) => name.toLowerCase()));

const called = (name) => new RegExp(`\\b${name}\\s*\\(`, 'i').test(tests);
const gaps = [];
let total = 0;
let covered = 0;
const seen = new Set();
for (const file of sourceFiles) {
  for (const name of names(readFileSync(file, 'utf8'))) {
    total++;
    seen.add(name.toLowerCase());
    if (seams.has(file)) {
      if (supportNames.has(name.toLowerCase())) covered++;
      else gaps.push(`${file}: ${name} is a device seam with no stand-in in tests/support`);
    } else if (called(name)) {
      covered++;
    } else if (allowlist[name]) {
      covered++;
    } else {
      gaps.push(`${file}: ${name} is never called from tests/*.test.brs`);
    }
  }
}
for (const name of Object.keys(allowlist)) {
  if (!seen.has(name.toLowerCase())) gaps.push(`allowlist: ${name} is not defined in the media server code; remove it`);
  else if (called(name)) gaps.push(`allowlist: ${name} is now called from a test; remove it`);
}

// Server-only marks never leave this Roku. A title only the Plex or request server has can be put
// on the watchlist or hidden; apps without the media server feature read Dispatcharr Sync's
// watchlist and hiddenTitles rows and would show it as a blank tile. So no sync code may touch the
// media server's own store, and sync code that reads watchlist or hidden marks must take them
// through msShareableMarks (or msIsServerMark) in source/MediaServerLists.brs.
const syncFiles = ['source', 'components'].flatMap((folder) => readdirSync(folder).filter((name) => /Sync.*\.brs$/.test(name)).map((name) => join(folder, name)));
// Code only: string literals and comments removed, so names in descriptors and notes do not count.
// An index by a mark's name, data["watchlist"], is kept as data.watchlist.
const syncCode = (text) => text.replace(/\[\s*"(watchlist|hidden|hiddenTitles)"\s*\]/gi, '.$1').replace(/"(?:[^"\n]|"")*"/g, '""').split('\n').map((line) => line.replace(/'.*$/, '').replace(/^\s*rem\b.*$/i, '')).join('\n');
const touchesServerStore = (raw, code) => /AerioTVMedia/.test(raw) || /\b(?:msStore\w*|msWatch\w*|msHidden\w*|msRegistrySection)\s*\(/i.test(code);
const readsMarks = (code) => /\.(?:watchlist|hidden)\b|\bhiddenTitles\b|\bvodState\w*\s*\(/i.test(code);
const checkpointed = (code) => /\b(?:msShareableMarks|msIsServerMark)\s*\(/i.test(code);
// The detectors themselves, so a change to them cannot quietly turn the guard off.
if (!readsMarks(syncCode('rows = state.watchlist')) || !readsMarks(syncCode('x = vodState(raw)')) || !readsMarks(syncCode('c = data["hiddenTitles"]')) || readsMarks(syncCode('names = ["watchlist", "hiddenTitles"] \' vod.watchlist'))) gaps.push('sync guard: the mark detector is broken');
if (!touchesServerStore('', syncCode('data = msStoreRead()')) || !checkpointed(syncCode('rows = msShareableMarks(list)'))) gaps.push('sync guard: the store or checkpoint detector is broken');
if (syncFiles.length < 10) gaps.push(`sync guard: found only ${syncFiles.length} sync files; the file pattern no longer matches the sync code`);
for (const file of syncFiles) {
  const raw = readFileSync(file, 'utf8');
  const code = syncCode(raw);
  if (touchesServerStore(raw, code)) gaps.push(`${file}: sync code touches the media server store; server-only marks must never be shared or replaced by sync`);
  if (readsMarks(code) && !checkpointed(code)) gaps.push(`${file}: sync code reads watchlist or hidden marks without msShareableMarks; server-only titles would reach Dispatcharr Sync`);
}
console.log(`Server-only mark guard: ${syncFiles.length} sync files checked.`);

console.log(`Media server coverage: ${covered} of ${total} functions in ${sourceFiles.length} files are exercised by tests.`);
for (const [name, reason] of Object.entries(allowlist)) console.log(`  allowed untested: ${name} (${reason})`);
if (gaps.length) {
  for (const gap of gaps) console.error(`  ${gap}`);
  console.error(`Media server coverage gate failed: ${gaps.length} gap(s).`);
  process.exit(1);
}
console.log('Media server coverage gate passed.');
