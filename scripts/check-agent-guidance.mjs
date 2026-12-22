// Checks that the media server guidance for coding agents still matches the code. The guidance is
// docs/MEDIA-SERVERS.md, docs/Performance.md when it is there, everything under .claude/rules,
// .claude/agents and .claude/skills, and CLAUDE.md. Fails when a name in backticks (or in a code block) is a file, function, field, skill,
// agent or npm script that does not exist, when a rule's paths match nothing, or when a skill's or
// agent's frontmatter is wrong. Standard library only: node scripts/check-agent-guidance.mjs
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { basename, dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const guide = 'docs/MEDIA-SERVERS.md';
const performance = 'docs/Performance.md';

// Names that are right but are not defined in this repository: Roku and tool names, and git terms.
// Keep it short; a name the code uses needs no entry.
const outside = new Set(['CreateObject', 'int', 'merge-base', 'HEAD']);

const skipped = new Set(['node_modules', '.git', '.beads', 'out', 'artifacts', 'worktrees']);
const files = [];
(function walk(folder) {
  for (const entry of readdirSync(join(root, folder), { withFileTypes: true })) {
    if (skipped.has(entry.name)) continue;
    const path = folder ? `${folder}/${entry.name}` : entry.name;
    if (entry.isDirectory()) walk(path);
    else files.push(path);
  }
})('');

const read = (path) => readFileSync(join(root, path), 'utf8').replaceAll('\r\n', '\n');
const fileSet = new Set(files);
const folders = new Set(files.flatMap((path) => path.split('/').slice(0, -1).map((_, i, parts) => parts.slice(0, i + 1).join('/'))));
const baseNames = new Set(files.map((path) => basename(path)));
const topLevel = new Set([...files, ...folders].filter((path) => !path.includes('/')));

// Everything the code names. This script is left out, or its own examples would count as code.
const codeFiles = files.filter((path) => /^(source|components|tests|scripts)\//.test(path) && /\.(brs|xml|mjs|json)$/.test(path) && path !== 'scripts/check-agent-guidance.mjs');
const words = new Set(['package.json', 'bslint.json', 'manifest']);
const functions = new Set();
for (const path of [...codeFiles, 'package.json']) {
  const text = read(path);
  for (const [word] of text.matchAll(/[A-Za-z_][A-Za-z0-9_]*/g)) words.add(word.toLowerCase());
  for (const [, name] of text.matchAll(/\b(?:function|sub)\s+([A-Za-z_]\w*)\s*\(/gi)) functions.add(name.toLowerCase());
  if (path.endsWith('.mjs')) for (const [, name] of text.matchAll(/\b(?:const|let)\s+([A-Za-z_]\w*)\s*=\s*(?:async\s*)?\(/g)) functions.add(name.toLowerCase());
}
const scripts = JSON.parse(read('package.json')).scripts;

const toRegExp = (glob) => new RegExp(`^${glob.split(/(\*\*\/|\*\*|\*|\{[^}]*\})/).map((part) => {
  if (part === '**/') return '(?:.*/)?';
  if (part === '**') return '.*';
  if (part === '*') return '[^/]*';
  if (/^\{.*\}$/.test(part)) return `(?:${part.slice(1, -1).split(',').map(escape).join('|')})`;
  return escape(part);
}).join('')}$`);
function escape(text) {
  return text.replace(/[.+^$()|[\]\\?{}]/g, '\\$&');
}

const skills = files.map((path) => /^\.claude\/skills\/([^/]+)\/SKILL\.md$/.exec(path)?.[1]).filter(Boolean);
const agents = files.map((path) => /^\.claude\/agents\/([^/]+)\.md$/.exec(path)?.[1]).filter(Boolean);
const rules = files.filter((path) => /^\.claude\/rules\/.+\.md$/.test(path));
const guidance = [guide, ...(fileSet.has(performance) ? [performance] : []), 'CLAUDE.md', ...files.filter((path) => /^\.claude\/(rules|agents|skills)\/.+\.md$/.test(path))];

const problems = [];
const report = (path, line, message) => problems.push(`${path}:${line}: ${message}`);
let checked = 0;

function frontmatter(path) {
  const match = /^---\n([\s\S]*?)\n---\n/.exec(read(path));
  if (!match) return undefined;
  const out = { paths: [] };
  let list = false;
  for (const line of match[1].split('\n')) {
    const field = /^(\w[\w-]*):\s*(.*)$/.exec(line);
    if (field) {
      list = field[1] === 'paths';
      if (!list) out[field[1]] = field[2].trim();
    } else if (list) {
      const item = /^\s*-\s*["']?([^"']+?)["']?\s*$/.exec(line);
      if (item) out.paths.push(item[1]);
    }
  }
  return out;
}

function checkPath(raw, where) {
  const path = raw.replace(/^\.\//, '').replace(/(:\d+(-\d+)?|#[\w-]+)$/, '').replace(/\/$/, '');
  checked++;
  if (path.includes('*') || path.includes('{')) {
    const pattern = toRegExp(path);
    if (!files.some((file) => pattern.test(file) || (!path.includes('/') && pattern.test(basename(file))))) report(...where, `"${raw}" matches no file`);
  } else if (!fileSet.has(path) && !folders.has(path) && !(!path.includes('/') && baseNames.has(path))) {
    report(...where, `"${raw}" does not exist`);
  }
}

function checkCall(name, where) {
  checked++;
  if (!functions.has(name.toLowerCase()) && !outside.has(name)) report(...where, `"${name}" is not a function or sub in this repository`);
}

function checkCommand(text, where) {
  for (const [, name] of text.matchAll(/\bnpm run ([\w:.-]+)/g)) {
    checked++;
    if (!scripts[name]) report(...where, `npm script "${name}" is not in package.json`);
  }
  for (const [, path] of text.matchAll(/\b(?:node|python3?)\s+((?:scripts|tests)\/[\w./-]+)/g)) checkPath(path, where);
}

// One name in backticks.
function checkSpan(span, where) {
  checkCommand(span, where);
  if (/^(npm|node|git|gh|bd|python3?)\s/.test(span)) return;
  // A placeholder such as components/<name>.brs names no one file.
  if (/[<>]/.test(span)) return;
  if (/^[\w.@{][\w.@{},*/-]*(:\d+(-\d+)?|#[\w-]+)?$/.test(span)) {
    const first = span.split('/')[0];
    if (span.includes('/') && topLevel.has(first)) return checkPath(span, where);
    if (!span.includes('/') && /\w\.(brs|xml|mjs|md|json|yml|py)(:\d+(-\d+)?)?$/.test(span)) return checkPath(span, where);
  }
  for (const [, name] of span.matchAll(/(?<![\w.:/])([A-Za-z_]\w*)\(/g)) checkCall(name, where);
  if (/^[a-z][a-z0-9]*(-[a-z0-9]+)+$/.test(span)) {
    checked++;
    const known = skills.includes(span) || agents.includes(span) || outside.has(span) || fileSet.has(`tests/fixtures/media-server/${span}.json`) || codeText().includes(span);
    if (!known) report(...where, `"${span}" is not a skill, agent or name in the code`);
    return;
  }
  // A plain or dotted name: each part must be a word the code uses; ms and op names are functions.
  if (!/^[A-Za-z_]\w*(\.[A-Za-z_]\w*)*$/.test(span) || outside.has(span)) return;
  if (/^(ms|op)[A-Z]\w*$/.test(span) && !words.has(span.toLowerCase())) return checkCall(span, where);
  for (const part of span.split('.')) {
    if (part.length < 3) continue;
    checked++;
    if (!words.has(part.toLowerCase())) report(...where, `"${span}" is not a name in the code`);
  }
}

let joined;
function codeText() {
  joined ??= codeFiles.map(read).join('\n');
  return joined;
}

if (!existsSync(join(root, guide))) {
  console.error(`Agent guidance check failed: ${guide} is missing.`);
  process.exit(1);
}
const numbered = (path) => new Set([...read(path).matchAll(/^## (\d+)\. /gm)].map((match) => match[1]));
const sections = numbered(guide);

for (const path of guidance) {
  let fenced = false;
  read(path).split('\n').forEach((line, index) => {
    const where = [path, index + 1];
    if (/^\s*```/.test(line)) {
      fenced = !fenced;
      return;
    }
    if (fenced) {
      checkCommand(line, where);
      return;
    }
    for (const [, span] of line.matchAll(/`([^`]+)`/g)) checkSpan(span.trim(), where);
    for (const [, name, kind] of line.matchAll(/\b([a-z]+(?:-[a-z]+)+)`? (skill|agent)\b/g)) {
      checked++;
      const list = kind === 'skill' ? skills : agents;
      if (!list.includes(name)) report(...where, `there is no ${kind} named "${name}"`);
    }
    // "section 5" means the media server reference, except where performance guidance is meant.
    if (path !== 'CLAUDE.md' && !/performance/i.test(path) && !line.includes(performance)) {
      for (const [, first, second] of line.matchAll(/\bsections? (\d+)(?:(?: and |, )(\d+))?/g)) {
        for (const number of [first, second].filter(Boolean)) {
          checked++;
          if (!sections.has(number)) report(...where, `${guide} has no section ${number}`);
        }
      }
    }
  });
  if (fenced) report(path, 1, 'a code block is not closed');
}

for (const [list, kind, pathOf] of [[skills, 'skill', (name) => `.claude/skills/${name}/SKILL.md`], [agents, 'agent', (name) => `.claude/agents/${name}.md`]]) {
  for (const name of list) {
    const head = frontmatter(pathOf(name));
    checked++;
    if (!head) report(pathOf(name), 1, 'has no frontmatter');
    else {
      if (head.name !== name) report(pathOf(name), 1, `frontmatter name "${head.name ?? ''}" is not the ${kind}'s own name "${name}"`);
      if (!head.description) report(pathOf(name), 1, 'frontmatter has no description');
    }
  }
}
for (const entry of existsSync(join(root, '.claude/skills')) ? readdirSync(join(root, '.claude/skills')) : []) {
  if (!skills.includes(entry)) report(`.claude/skills/${entry}`, 1, 'has no SKILL.md');
}
for (const path of rules) {
  const head = frontmatter(path);
  if (!head || head.paths.length === 0) report(path, 1, 'frontmatter has no paths');
  for (const glob of head?.paths ?? []) {
    checked++;
    if (!files.some((file) => toRegExp(glob).test(file))) report(path, 1, `paths entry "${glob}" matches no file`);
  }
}

if (problems.length) {
  for (const problem of problems) console.error(`  ${problem}`);
  console.error(`Agent guidance check failed: ${problems.length} problem(s). Correct the guidance, or the name it points at.`);
  process.exit(1);
}
console.log(`Agent guidance: ${checked} names in ${guidance.length} files all exist (${skills.length} skills, ${agents.length} agents, ${rules.length} rules).`);
