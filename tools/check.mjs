import { compile, coreVersion, runChecks } from './compiler.mjs';
import { createHash } from 'node:crypto';

try {
  console.log('Motoko core', coreVersion);
  console.log(runChecks().trim());
  for (const path of ['examples/Cache.mo', 'bench/Workload.mo']) {
    const wasm = compile(path);
    console.log(path, wasm.length, 'bytes', createHash('sha256').update(wasm).digest('hex'));
  }
} catch (error) {
  console.error(error.message);
  process.exitCode = 1;
}
