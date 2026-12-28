import { PocketIc, PocketIcServer } from '@dfinity/pic';

export const workload = ({ IDL }) => IDL.Service({
  seed: IDL.Func([IDL.Nat, IDL.Bool], [], []),
  probe: IDL.Func([IDL.Int, IDL.Nat], [IDL.Nat64, IDL.Opt(IDL.Nat), IDL.Nat], []),
  status: IDL.Func([], [IDL.Nat, IDL.Nat], ['query'])
});

export const example = ({ IDL }) => IDL.Service({
  put: IDL.Func([IDL.Nat], [], []),
  peek: IDL.Func([], [IDL.Opt(IDL.Nat)], ['query']),
  readAndClean: IDL.Func([], [IDL.Opt(IDL.Nat)], [])
});

export async function local(run) {
  const server = await PocketIcServer.start({ showCanisterLogs: true });
  try {
    const pic = await PocketIc.create(server.getUrl()); // One fresh application subnet.
    try {
      return await run(pic);
    } finally {
      await pic.tearDown();
    }
  } finally {
    await server.stop();
  }
}

export function upgrade(pic, canisterId, wasm) {
  return pic.upgradeCanister({
    canisterId, wasm,
    upgradeModeOptions: { skip_pre_upgrade: [], wasm_memory_persistence: [{ keep: null }] }
  });
}
