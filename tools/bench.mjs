import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { compile, coreVersion } from './compiler.mjs';
import { local, workload } from './pocket.mjs';

const sizes = [100, 1000];
const liveProfiles = [25, 250];
const budget = Number(process.argv[2] ?? 2);
if (!Number.isInteger(budget) || budget < 1 || budget > 100) {
  throw new Error('Choose an integer cleanup budget from 1 to 100');
}

function median(values) {
  return values.toSorted((a, b) => a < b ? -1 : a > b ? 1 : 0)[Math.floor(values.length / 2)];
}

async function scenario(pic, wasm, n, indexed, liveCalls) {
  const { actor, canisterId } = await pic.setupCanister({ wasm, idlFactory: workload });
  const balance = () => pic.getCyclesBalance(canisterId);
  const start = await balance();
  await actor.seed(BigInt(n), indexed);
  const seeded = await balance();
  const liveInstructions = [];
  const liveCycles = [];
  let previous = seeded;
  for (let i = 0; i < liveCalls; i++) {
    const [ins, found, remaining] = await actor.probe(99n, BigInt(budget));
    const next = await balance();
    assert.deepEqual(found, [BigInt(n)]);
    assert.equal(remaining, BigInt(n));
    liveInstructions.push(ins);
    liveCycles.push(previous - next);
    previous = next;
  }

  // Both canisters receive exactly the same updates. The first bounded
  // call also removes the last key unless pruning already reached it.
  const calls = Math.max(1, Math.ceil((n - 1) / budget));
  let allInstructions = 0n;
  let first;
  for (let i = 1; i <= calls; i++) {
    const [ins, found, remaining] = await actor.probe(100n, BigInt(budget));
    assert.deepEqual(found, []);
    assert.equal(remaining, BigInt(indexed ? Math.max(0, n - 1 - budget * i) : 0));
    allInstructions += ins;
    if (i === 1) first = { instructions: ins, cycles: previous - await balance(), remaining };
  }
  const end = await balance();
  assert.deepEqual(await actor.status(), [0n, 0n]);
  assert.ok(start > seeded && seeded > previous && previous > end);
  return {
    n, mode: indexed ? 'index' : 'scan', seedCycles: start - seeded,
    live: { calls: liveCalls, medianInstructions: median(liveInstructions),
            medianCycles: median(liveCycles), totalCycles: seeded - previous },
    first, expiry: { calls, instructions: allInstructions, cycles: previous - end },
    workloadCycles: start - end
  };
}

try {
  const wasm = compile('bench/Workload.mo');
  console.log('Node', process.version, 'core', coreVersion, 'budget', budget,
    'wasm', createHash('sha256').update(wasm).digest('hex'));
  await local(async pic => {
    for (const n of sizes) {
      for (const calls of liveProfiles) {
        for (const indexed of [false, true]) {
          const result = await scenario(pic, wasm, n, indexed, calls);
          console.log('RESULT', JSON.stringify(result, (_, v) => typeof v === 'bigint' ? String(v) : v));
        }
      }
    }
  });
} catch (error) {
  console.error(error.stack);
  process.exitCode = 1;
}
