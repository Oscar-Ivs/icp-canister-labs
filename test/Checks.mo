import Map "mo:core/Map";
import Debug "mo:core/Debug";
import Nat "mo:core/Nat";
import Text "mo:core/Text";
import Expiry "../src/Expiry";

let store = Expiry.empty<Nat>();
let cache = Expiry.Index<Nat>(store);
assert cache.peek("none", 0) == null;
assert cache.prune(100, 3) == 0;
cache.put("k", 7, 10);
assert cache.peek("k", 9) == ?7;
assert cache.peek("k", 10) == null;
assert cache.size() == 1;
assert cache.getAndPrune("k", 10, 0) == null;
assert cache.size() == 0 and cache.markerCount() == 0;
Debug.print("ok: deadline equality, query visibility, zero cleanup budget");

for (k in ["a","b","c","d","z"].values()) cache.put(k, 42, 20);
assert cache.getAndPrune("z", 20, 2) == null;
assert cache.size() == 2 and cache.markerCount() == 2;
assert cache.peek("c", 20) == null;
assert store.get(Text.compare, "c") != null;
assert store.get(Text.compare, "z") == null;
assert cache.prune(20, 1) == 1;
assert cache.prune(20, 1) == 1;
assert cache.size() == 0;
Debug.print("ok: tied deadlines, exact key outside budget, complete drain");

cache.put("a", 1, 30);
cache.put("a", 2, 40);
cache.put("a", 3, 40);
assert cache.markerCount() == 1;
assert cache.prune(30, 5) == 0;
assert cache.peek("a", 30) == ?3;
cache.remove("a");
cache.remove("a");
assert cache.markerCount() == 0;
Debug.print("ok: renewal, same deadline, repeated removal");

// Simulate a stale index from legacy state. Never bypass the helper in normal code.
cache.put("a", 1, 50);
cache.put("b", 2, 50);
cache.put("c", 3, 50);
store.add(Text.compare, "a", { value = 8; expiresAt = 90 });
store.remove(Text.compare, "b");
assert cache.prune(50, 1) == 0;
assert cache.peek("a", 50) == ?8;
assert cache.prune(50, 1) == 0;
assert cache.prune(50, 1) == 1;
assert cache.markerCount() == 1;
assert cache.prune(90, 1) == 1;
Debug.print("ok: renewal survives stale marker, orphans consume budget");

// Compare every visible key against a simple model through repeated rebuilds.
let records = Expiry.empty<Nat>();
var actual = Expiry.Index<Nat>(records);
let model = Expiry.empty<Nat>();
for (i in Nat.range(0, 240)) {
  let key = ((i * 7) % 13).toText();
  let now = i / 3;
  let budget = i % 4;
  switch (i % 6) {
    case 0 { actual.remove(key); model.remove(Text.compare, key) };
    case 1 { ignore actual.getAndPrune(key, now, budget) };
    case 2 { assert actual.prune(now, budget) <= budget };
    case _ {
      let expiresAt = now + (i % 9);
      actual.put(key, i, expiresAt);
      model.add(Text.compare, key, { value = i; expiresAt })
    };
  };
  if (i % 17 == 0) actual := Expiry.Index<Nat>(records);
  assert actual.size() == actual.markerCount();
  for (slot in Nat.range(0, 13)) {
    let k = slot.toText();
    let expected = switch (model.get(Text.compare, k)) {
      case null null;
      case (?entry) { if (now < entry.expiresAt) ?entry.value else null };
    };
    assert actual.peek(k, now) == expected
  }
};
Debug.print("ok: 240 operations, 3,120 visibility comparisons, 15 index rebuilds");
