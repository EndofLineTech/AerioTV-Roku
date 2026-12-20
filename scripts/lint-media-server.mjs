// Lints the Plex and request server code with bslint (rules in bslint.json: code paths, returns,
// unused and unreachable code; style rules off). The rest of the app is not held to it yet, so only
// findings in the media server files fail. Exits 1 on any.
import { spawnSync } from 'node:child_process';
import { createRequire } from 'node:module';
import { mediaServerFiles } from './media-server-files.mjs';

const require = createRequire(import.meta.url);
const bsc = require.resolve('brighterscript/dist/cli.js');
const run = spawnSync(process.execPath, [bsc, '--project', 'bsconfig.json', '--plugins', '@rokucommunity/bslint', '--create-package', 'false', '--copy-to-staging', 'false'], { encoding: 'utf8' });
if (run.error) throw run.error;
const output = `${run.stdout}\n${run.stderr}`.replace(/\u001b\[[0-9;]*m/g, '');
const files = new Set(mediaServerFiles());
const findings = output.split(/\r?\n/).filter((line) => {
  const match = /^(\S+?):\d+:\d+ - (error|warning) /.exec(line);
  return match && files.has(match[1].replaceAll('\\', '/'));
});
if (!output.includes('Validating project finished')) {
  console.error(output);
  console.error('Media server lint did not run.');
  process.exit(1);
}
if (findings.length) {
  for (const line of findings) console.error(`  ${line}`);
  console.error(`Media server lint failed: ${findings.length} finding(s).`);
  process.exit(1);
}
console.log(`Media server lint: no findings in ${files.size} files.`);
