import { readFileSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import mo from 'motoko';
import core from 'motoko/packages/latest/core.json' with { type: 'json' };

mo.loadPackage(core);
export const coreVersion = core.version;

function load(path) {
  mo.write(path, readFileSync(new URL('../' + path, import.meta.url), 'utf8'));
}
load('src/Expiry.mo');

// Keep the compiler's global state from one actor out of the next build.
// Tests and benchmarks should execute the same binary for a given source.
export function compile(path) {
  return new Uint8Array(execFileSync(process.execPath, [import.meta.filename, path], {
    maxBuffer: 8 * 1024 * 1024
  }));
}

function build(path) {
  load(path);
  const issues = mo.check(path);
  if (issues.length) throw new Error(JSON.stringify(issues, null, 2));
  return mo.wasm(path, 'ic').wasm;
}

export function runChecks() {
  const path = 'test/Checks.mo';
  load(path);
  const result = mo.run(path);
  if (result.result.error || result.stderr) throw new Error(result.stderr || JSON.stringify(result.result.error));
  return result.stdout;
}

if (process.argv[1] === import.meta.filename) {
  try {
    process.stdout.write(build(process.argv[2]));
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
