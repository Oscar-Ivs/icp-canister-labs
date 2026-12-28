import assert from 'node:assert/strict';
import test from 'node:test';
import { compile } from '../tools/compiler.mjs';
import { local, workload, example, upgrade } from '../tools/pocket.mjs';

test('a live value survives an upgrade and expires on canister time', async () => {
  const wasm = compile('examples/Cache.mo');
  await local(async pic => {
    const { actor, canisterId } = await pic.setupCanister({ wasm, idlFactory: example });
    assert.deepEqual(await actor.peek(), []);
    await actor.put(42n);
    await upgrade(pic, canisterId, wasm);
    assert.deepEqual(await actor.peek(), [42n]);
    await pic.advanceTime(61_000);
    await pic.tick(2);
    assert.deepEqual(await actor.peek(), []);
    assert.deepEqual(await actor.readAndClean(), []);
    await actor.put(43n);
    assert.deepEqual(await actor.readAndClean(), [43n]);
  });
});

test('the index rebuilds during an expiry burst and agrees with a full scan', async () => {
  const wasm = compile('bench/Workload.mo');
  await local(async pic => {
    const setup = () => pic.setupCanister({ wasm, idlFactory: workload });
    const { actor: scan } = await setup();
    const { actor: bounded, canisterId } = await setup();
    await scan.seed(101n, false);
    await bounded.seed(101n, true);
    assert.deepEqual(await bounded.status(), [101n, 101n]);
    const live = await scan.probe(99n, 2n);
    assert.deepEqual(live.slice(1), [[101n], 101n]);
    assert.deepEqual((await bounded.probe(99n, 2n)).slice(1), live.slice(1));
    assert.deepEqual((await scan.probe(100n, 2n)).slice(1), [[], 0n]);
    assert.deepEqual((await bounded.probe(100n, 2n)).slice(1), [[], 98n]);
    await upgrade(pic, canisterId, wasm);
    assert.deepEqual(await bounded.status(), [98n, 98n]);
    for (let n = 96n; n >= 0n; n -= 2n) {
      assert.deepEqual((await bounded.probe(100n, 2n)).slice(1), [[], n]);
    }
    assert.deepEqual(await bounded.status(), [0n, 0n]);
  });
});
