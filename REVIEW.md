# When does indexing expiry save cycles?

**28 December 2026 · Implementation review and PocketIC experiment**

A full sweep repeatedly visits live records. Maintaining an index also has a
cost. This experiment asks how much each strategy spends over a complete
workload, including the work left over after the first expiry call.

## Results

Cycle debits below are the decrease in the local PocketIC canister balance.
Each row compares a pair of fresh canisters. Lower is better.

| Rows | Live updates | Expiry updates | Scan cycles | Index cycles | Change |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 100 | 25 | 50 | 634,684,808 | 637,253,974 | +0.4% |
| 100 | 250 | 50 | 2,580,924,732 | 2,497,953,490 | −3.2% |
| 1,000 | 25 | 500 | 4,546,689,950 | 5,052,830,664 | +11.1% |
| 1,000 | 250 | 500 | 7,525,816,954 | 7,070,788,836 | −6.0% |

The index wins in the two read-heavy cases and loses in the other two.
The ratio of live work to cleanup matters. These four points do not establish
a universal break-even threshold.

### Where the cycles went

For 1,000 rows and 250 live updates the two canisters did the following work.

| Phase | Full scan | Ordered index |
| --- | ---: | ---: |
| Seed the store, cycles | 45,699,460 | 71,341,728 |
| Median live update, measured instructions | 2,617,812 | 416,030 |
| Median live update, cycles | 13,327,508 | 8,923,944 |
| All 250 live updates, cycles | 3,307,670,350 | 2,222,507,866 |
| First update at expiry, cycles | 54,582,410 | 9,836,376 |
| Physical rows left after that update | 0 | 997 |
| All 500 expiry updates, cycles | 4,172,447,144 | 4,776,939,242 |

The median live call used 84.1% fewer measured instructions and 33.0% fewer
cycles. The first expiry call looked particularly cheap because the index
postponed work. Across the entire expiry phase it consumed 14.5% more cycles.
The first expiry call is already included in that phase.

## Reproduce

Follow the [setup instructions](README.md#run-the-experiment). Run
`npm run bench` and compare the eight `RESULT` lines with the
[raw CSV](results/pocketic-16.csv). The whole-canister balance deltas include
message overhead. The instruction counts use Motoko core
`InternetComputer.countInstructions` around the inner function. Deferred
garbage collection and work outside that function can affect the cycle
balance separately.

1. Compile [one fixture](bench/Workload.mo) and install identical Wasm on
   separate canisters on a fresh PocketIC application subnet. Measure the
   starting balance after install. The baseline scans all rows, collects
   expired keys and deletes them before looking up the requested key.
2. Insert 100 or 1,000 records in one update with nine-character text keys,
   numeric values and deadline 100. Only the indexed variant maintains a set.
3. Repeatedly request the highest key at synthetic time 99. Check its
   value and the retained count on every update. For an even sample count
   the runner uses the upper middle observation for each median.
4. Jump to time 100. Both variants receive the same sequence of requests for
   the same key. With a cleanup budget of two, the first indexed update removes
   two earliest markers and the requested key. All further calls drain the
   remaining backlog. Each response must be empty. Assert the physical row
   count at every step and zero remaining rows and markers at the end.
5. Compare the start and end balances. The workload includes seed, live
   lookups and the complete expiry phase. Installation, upgrade and long-term
   storage charges are outside the comparison.

The recorded run used Linux x64, Node 24.22.3, the npm Motoko compiler
package 5.12.0 with core 2.7.2, Pic JS 0.25.0, ICP SDK Core 6.1.5 and PocketIC
16.0.0. The fixture Wasm SHA-256 was
`ae6f3c0539cbd544d1d6125dadfc1783671b518cc8d41279c8e674f1e71feebd`.
The compiler runs in a fresh process per actor so the test and benchmark
builds use the same bytes.

## Correctness and limitations

The [Motoko checks](test/Checks.mo) include exact deadline equality, a zero
budget, ties, renewal, removal, orphaned markers and a stale marker that
must not delete a newer value. They compare all 13 keys to a separate model
after each of 240 operations, including 15 index rebuilds.

The [PocketIC tests](test/canister.test.mjs) check a same-Wasm upgrade with
a live value and another midway through cleanup. They also advance canister
time to check expiry independently of the synthetic benchmark clock. They
do not test a migration between incompatible schemas.

These results come from synthetic local execution, one run per workload.
The shorter profiles also reproduced in a separate run. The canisters share
no network dependencies. Real data distributions, key lengths, renewal
rates, payloads, concurrent traffic, storage and subnet conditions can
change the outcome. The benchmark uses updates for both paths. It does
not measure query latency, network round trips or production cycle burn.

The transient set takes extra memory. Rebuilding it on upgrade visits every
record and inserts a marker for each one. Keep the source table small enough
for a full upgrade rehearsal or evaluate a persistent or resumable index.
Traffic-driven cleanup provides no progress while the canister is idle.
The sample actor has no admission policy and is for local learning.

## Prior work and scope

Ordered expiry queues and incremental cleanup are established techniques.
The reusable piece here is the combination of a Motoko module, a direct
deadline check outside the cleanup budget, upgrade tests and a matched
workload that measures deferred work. Only the two included implementations
were benchmarked. A rotating cursor, a timer and lazy removal have different
trade-offs and remain open comparisons.

- [Motoko core](https://github.com/caffeinelabs/motoko-core) supplies the map,
  ordered set, clock and instruction counter.
- [Motoko persistence and upgrades](https://docs.internetcomputer.org/languages/motoko/fundamentals/actors/compatibility/)
  explain which fields survive an upgrade.
- [Node Motoko](https://github.com/caffeinelabs/node-motoko),
  [Pic JS](https://github.com/dfinity/pic-js) and
  [PocketIC](https://github.com/dfinity/pocketic) provide the development tools.
  They retain their own licences. No tool binaries are included.

This is a developer self-review. Independent reproductions and alternative
implementations are welcome through the [contribution guide](CONTRIBUTING.md).
