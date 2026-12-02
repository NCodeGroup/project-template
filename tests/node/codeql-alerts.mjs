// Reads the SARIF file CodeQL's actions analysis writes for a rendered project and fails on each result that the
// accepted-alert table of ADR-0077 doesn't accept. A row `| `<rule id>` | `<workflow path>` | <reason> |` accepts that
// rule on that file, and only with a reason. .github/workflows/test-template.yml's `workflows` job runs it:
// node tests/node/codeql-alerts.mjs <sarif> <adr>
// tests/Test-CodeQLAlerts.ps1 runs tests/node/codeql-alerts.test.mjs.
import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

const row = /^\|\s*`(actions\/[^`]+)`\s*\|\s*`([^`]+)`\s*\|\s*(\S.*?)\s*\|\s*$/;

// Returns { rule, file, line, message } for each result of the SARIF that no row of adrText accepts.
export function findUnaccepted(sarif, adrText) {
  const accepted = [];
  for (const text of String(adrText).split(/\r?\n/)) {
    const match = row.exec(text);
    if (match) accepted.push({ rule: match[1], file: match[2] });
  }
  const unaccepted = [];
  for (const run of sarif?.runs ?? []) {
    for (const result of run?.results ?? []) {
      const location = result.locations?.[0]?.physicalLocation;
      const found = {
        rule: result.ruleId,
        file: location?.artifactLocation?.uri,
        line: location?.region?.startLine,
        message: result.message?.text,
      };
      if (!accepted.some((entry) => entry.rule === found.rule && entry.file === found.file)) unaccepted.push(found);
    }
  }
  return unaccepted;
}

// Prints each unaccepted result and returns the exit code: 0 when none, 1 when any, 2 when an input can't be used.
export function main(argv) {
  const [sarifPath, adrPath] = argv;
  if (!sarifPath || !adrPath) {
    console.error('Usage: node tests/node/codeql-alerts.mjs <sarif> <adr>');
    return 2;
  }
  let sarif;
  let adrText;
  try {
    sarif = JSON.parse(readFileSync(sarifPath, 'utf8'));
  } catch (error) {
    console.error(`Can't read ${sarifPath} as JSON: ${error.message}`);
    return 2;
  }
  if (!Array.isArray(sarif?.runs)) {
    console.error(`${sarifPath} has no runs: it isn't a SARIF file CodeQL wrote.`);
    return 2;
  }
  if (sarif.runs.length === 0) {
    console.error(`${sarifPath} holds no run: nothing was analyzed, so it isn't a SARIF file CodeQL wrote.`);
    return 2;
  }
  try {
    adrText = readFileSync(adrPath, 'utf8');
  } catch (error) {
    console.error(`Can't read ${adrPath}: ${error.message}`);
    return 2;
  }
  const unaccepted = findUnaccepted(sarif, adrText);
  if (unaccepted.length) {
    for (const alert of unaccepted) console.log(`${alert.rule} ${alert.file}:${alert.line} ${alert.message}`);
    return 1;
  }
  const count = sarif.runs.reduce((total, run) => total + (run?.results?.length ?? 0), 0);
  console.log(`CodeQL found ${count} alert(s), each accepted by ${adrPath}.`);
  return 0;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  process.exitCode = main(process.argv.slice(2));
}
