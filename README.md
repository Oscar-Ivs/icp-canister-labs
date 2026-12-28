# ICP Canister Labs

Small, reproducible experiments for developers building on the Internet Computer.
Each lab starts with a real engineering problem, keeps the slower implementation
for comparison and shows where the alternative costs more.

## Expiring records without a full sweep

A canister holds 1,000 temporary records. A caller asks for one value. How much
work should the canister do for that update when nothing has expired? What if all 1,000
entries expire together?

[Expiry.mo](src/Expiry.mo) separates **when a value stops being visible** from
**when its storage is reclaimed**. A read checks the requested key’s own
deadline. Updates can reclaim a few old records at a time. A query can reject
an expired value without changing any state.

The idea came from reducing repeated scans in a real Motoko canister. This
repository uses a small synthetic cache so the experiment can run independently.

### What we measured

The right choice depended on how often the table was read before expiry.
With 1,000 records, a typical live lookup used about **one third fewer cycles**
with the index. The full workload told a more interesting story.

| Live updates before expiry | Full scan | Indexed cleanup | Cycle cost with index |
| ---: | ---: | ---: | ---: |
| 25 | 4.55 billion | 5.05 billion | 11.1% higher |
| 250 | 7.53 billion | 7.07 billion | 6.0% lower |

Each row includes insertion and **500 further updates** after all records
expired. Both versions returned the same values and finished empty. The index
reduced the cost of an individual update but spent more on writes and cleanup.
These are PocketIC measurements. Mainnet latency and monthly running costs
were outside the experiment.

[Read the method and limitations](REVIEW.md) · [Download the measurements](results/pocketic-16.csv)

### Run the experiment

Use Node.js 24 on Linux or macOS. All canister code is Motoko. Node runs the
compiler and local PocketIC tests. The setup downloads the pinned development
packages and PocketIC server. No wallet, funded canister, SQL database, API key
or running replica is needed.

```sh
git clone https://github.com/Oscar-Ivs/icp-canister-labs.git
cd icp-canister-labs
npm ci --ignore-scripts
node node_modules/@dfinity/pic/postinstall.mjs
npm test
npm run bench
```

Try `npm run bench -- 8` to change the per-update cleanup budget from two to
eight. To check only the Motoko logic and compile the canisters, run
`npm run check` after installing the npm packages. This last command works
without a running PocketIC server.

### How it works

The persistent store is a Motoko core map keyed by text. The transient index is
an ordered set of pairs containing the deadline and key. The key breaks ties
when many deadlines are identical. Each update inspects up to a fixed number
of due markers and then checks the requested record directly.

For example, suppose A, B, C, D and Z all expire at time 20. At time 20 a caller
asks for Z with a cleanup budget of two.

1. The index removes A and B.
2. The direct check sees that Z has also expired. It removes Z and returns
   `null`.
3. C and D remain stored. A query for either returns `null` immediately.
   Future updates can reclaim their storage.

A stale marker cannot delete a record with a newer deadline. Renewals replace
the marker. An upgrade rebuilds the index from the persistent store.

### Try it in a canister

The [complete example](examples/Cache.mo) stores a single numeric value per
caller for 60 seconds. The following lines belong inside an actor after
importing the module as `Expiry`.

```motoko
let rows = Expiry.empty<Nat>();
transient let cache = Expiry.Index<Nat>(rows);
```

| Call | Behaviour |
| --- | --- |
| `cache.put(key, value, expiresAt)` | Insert or replace a value and maintain its marker |
| `cache.peek(key, now)` | Return a live value without writing |
| `cache.prune(now, budget)` | Inspect up to the given number of due markers and return the number of rows removed |
| `cache.getAndPrune(key, now, budget)` | Prune and also remove the requested key if it has expired |
| `cache.remove(key)` | Remove a record and its marker |
| `cache.size()` | Count physical rows, including expired rows waiting for cleanup |

Use one index per store and route mutations through it. Choose the cleanup
budget in the canister. Get time from `Time.now()` and use nanoseconds for
deadlines. Keep these operations synchronous. The benchmark accepts synthetic
time and batch sizes only so tests can reproduce the exact same workload.

### When to use it

This pattern suits a bounded cache or temporary reservation table that gets
frequent updates. A direct deadline check alone may be enough when retained
storage is cheap. With little update traffic, consider a separate bounded
maintenance operation or timer. If new expired records arrive faster than
cleanup, the backlog grows.

The index needs extra memory, adds work to writes and takes time to rebuild on
upgrade. Before adapting this pattern to large stores, test a populated upgrade
at your expected size. A work budget bounds the number of markers examined.
It cannot guarantee a fixed cycle charge for arbitrary key lengths, data sizes
or tree depths.

## Explore and contribute

- [Benchmark and trade-offs](REVIEW.md)
- [Reference implementation and full-scan baseline](bench/Workload.mo)
- [Motoko checks](test/Checks.mo) and [PocketIC upgrade tests](test/canister.test.mjs)
- [Contribution guide and suggested experiments](CONTRIBUTING.md)

Released under the [MIT licence](LICENSE). You can use the Motoko module on its own.
The npm package is marked private to prevent accidental npm publication.
