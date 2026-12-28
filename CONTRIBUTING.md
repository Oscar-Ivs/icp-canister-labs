# Contributing an ICP experiment

Start with something another Internet Computer developer can reproduce. A small
counterexample, a slower result, or a failed approach can be as helpful as an
optimisation.

## Reproduce this lab

Use Node 24 on Linux or macOS and run the following from the repository root.

```sh
npm ci --ignore-scripts
node node_modules/@dfinity/pic/postinstall.mjs
npm test
npm run bench
npm run bench -- 8
```

The last command changes the cleanup budget. It also changes the number of
requests needed to drain the queue. Compare the scan and index **within the
same run**. If comparing budgets against one another, keep the number of
requests fixed or describe the difference.

## Include with a change

- A one-sentence problem statement and a minimal Motoko or Rust example.
- A baseline with the same inputs and observable contract. Include a correctness
  check that would fail if the optimisation silently discarded work.
- The command, versions, source revision, inputs and raw results. Report any
  failing runs. Separate instructions, cycle debits, storage and latency.
- Costs that moved to other calls, upgrades, timers, memory or other canisters.
  Say when you would keep the simpler implementation.
- Any related libraries, upstream docs and borrowed code with its licence.

Use disposable local canisters and invented data. Keep credentials, private
identifiers, production traces, customer information and deployment configuration
out of code, issues and logs. Include another runtime only when it demonstrates
a specific gap in the ICP toolchain or platform.

## Useful first experiments

1. Compare the ordered index with a rotating scan that inspects a fixed number
   of rows. Include an unpopular key that expires and is never read again.
2. Try a write-heavy workload with frequent renewals and mostly live records.
   Measure when maintenance costs exceed the savings.
3. Compare the transient rebuild with a persistent index. Count upgrade
   instructions and memory for both, then test migration from an unindexed store.

Open an issue to discuss an experiment or send a focused pull request with the
commands and evidence above. Include only work you have the right to contribute
under the [MIT licence](LICENSE).
