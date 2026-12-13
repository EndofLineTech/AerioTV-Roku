// Regex-construction benchmark: runs tests/bench/RegexCache.bench.brs against a baseline git ref and
// against the working tree on the brs interpreter, and checks the outputs are identical.
//   node scripts/bench-regex.mjs [baseline-ref]      (default: origin/dev)
// brs is a JavaScript interpreter: absolute times are NOT Roku times. The ratio and the identical-output
// check are what this is for; confirm real gains with the on-device measurement in docs/PERF-XMLTV-DECODE.md.
import { spawnSync } from 'node:child_process';
import { mkdtempSync, cpSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';

const ref = process.argv[2] ?? 'origin/dev';
const repo = resolve(new URL('..', import.meta.url).pathname);
const files = ['source/DispatcharrModel.brs', 'source/GuideModel.brs', 'source/GuideRecordingMarks.brs', 'source/SceneUi.brs', 'source/TaskSupport.brs', 'components/VodDeepLinkNavigation.brs', 'components/ColdPlayback.brs', 'source/XmltvModel.brs', 'source/M3uModel.brs'];
const RUNS = 3;

function run(cwd) {
  const out = spawnSync(process.execPath, [join(repo, 'node_modules/brs/bin/cli.js'), '--root', join(repo, 'tests/unit-root'), ...files, join(repo, 'tests/bench/RegexCache.bench.brs')], { cwd, encoding: 'utf8', maxBuffer: 1 << 26 });
  if (out.status !== 0) throw new Error(out.stderr + out.stdout);
  return Object.fromEntries([...out.stdout.matchAll(/^BENCH (\S+) (\d+) (\d+)$/gm)].map(([, n, ms, h]) => [n, { ms: Number(ms), hash: h }]));
}
const median = (a) => a.slice().sort((x, y) => x - y)[Math.floor(a.length / 2)];
function measure(cwd) {
  const runs = Array.from({ length: RUNS }, () => run(cwd));
  return Object.fromEntries(Object.keys(runs[0]).map((n) => [n, { ms: median(runs.map((r) => r[n].ms)), hash: runs[0][n].hash }]));
}

const tmp = mkdtempSync(join(tmpdir(), 'regex-bench-'));
try {
  const archive = spawnSync('git', ['-C', repo, 'archive', ref, 'source', 'components'], { maxBuffer: 1 << 28 });
  if (archive.status !== 0) throw new Error(`git archive ${ref} failed: ${archive.stderr}`);
  const untar = spawnSync('tar', ['-x', '-C', tmp], { input: archive.stdout });
  if (untar.status !== 0) throw new Error('tar failed');
  // The baseline tree only has the OLD sources; run the same bench file against them.
  const oldFiles = files.map((f) => join(tmp, f));
  const runOld = () => {
    const out = spawnSync(process.execPath, [join(repo, 'node_modules/brs/bin/cli.js'), '--root', join(repo, 'tests/unit-root'), ...oldFiles, join(repo, 'tests/bench/RegexCache.bench.brs')], { encoding: 'utf8', maxBuffer: 1 << 26 });
    if (out.status !== 0) throw new Error(out.stderr + out.stdout);
    return Object.fromEntries([...out.stdout.matchAll(/^BENCH (\S+) (\d+) (\d+)$/gm)].map(([, n, ms, h]) => [n, { ms: Number(ms), hash: h }]));
  };
  runOld(); run(repo); // warm
  const oldRuns = Array.from({ length: RUNS }, runOld);
  const before = Object.fromEntries(Object.keys(oldRuns[0]).map((n) => [n, { ms: median(oldRuns.map((r) => r[n].ms)), hash: oldRuns[0][n].hash }]));
  const after = measure(repo);
  let ok = true;
  console.log(`baseline ${ref} vs working tree, median of ${RUNS} (brs interpreter, not Roku hardware)\n`);
  for (const name of Object.keys(before)) {
    const same = before[name].hash === after[name].hash;
    ok &&= same;
    console.log(`${name.padEnd(28)} ${String(before[name].ms).padStart(6)} ms -> ${String(after[name].ms).padStart(6)} ms  (${(100 * (1 - after[name].ms / before[name].ms)).toFixed(0)}% less)  output ${same ? 'identical' : 'DIFFERENT'}`);
  }
  if (!ok) process.exit(1);
} finally {
  rmSync(tmp, { recursive: true, force: true });
}
