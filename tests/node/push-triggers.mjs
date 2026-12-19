// Usage: node tests/node/push-triggers.mjs <checker> <workflow file>...
// Imports judgePush from the module file <checker> names, a project's .template/check-default-branch.mjs, and judges
// each workflow file's push trigger for a push of one commit that changed README.md to main. Prints
// "<file>: unreadable" for each file whose trigger judgePush can't read, since the default-branch check would then stop
// on it (ADR-0917), and "<file>: <reason>" for a file that can't be read. Exits 1 if any was printed, else 0.
// tests/Test-Template.ps1 runs it for its check of every rendered workflow's push trigger.
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const [checker, ...files] = process.argv.slice(2);
if (!checker || files.length === 0) {
  console.log('Usage: node tests/node/push-triggers.mjs <checker> <workflow file>...');
  process.exit(1);
}
const { judgePush } = await import(pathToFileURL(resolve(checker)).href);
let failed = false;
for (const file of files) {
  let text;
  try {
    text = readFileSync(file, 'utf8');
  } catch (error) {
    failed = true;
    console.log(`${file}: ${String(error?.message ?? error).split('\n')[0]}`);
    continue;
  }
  if (judgePush(text, { branch: 'main', paths: ['README.md'], commits: 1 }).answer === 'unreadable') {
    failed = true;
    console.log(`${file}: unreadable`);
  }
}
if (!failed) console.log(`every push trigger is readable (${files.length} files)`);
process.exitCode = failed ? 1 : 0;
