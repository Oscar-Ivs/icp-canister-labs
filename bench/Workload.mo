import IC "mo:core/InternetComputer";
import List "mo:core/List";
import Map "mo:core/Map";
import Nat "mo:core/Nat";
import Text "mo:core/Text";
import Expiry "../src/Expiry";

// PocketIC fixture only. Synthetic time and bulk seeding stay out of the example.
actor {
  let rows = Expiry.empty<Nat>();
  var indexed = false;
  var target = "";
  transient var index : ?Expiry.Index<Nat> = if (indexed) ?Expiry.Index<Nat>(rows) else null;

  func key(i : Nat) : Text = Nat.toText(100_000_000 + i);

  public func seed(n : Nat, useIndex : Bool) : async () {
    assert target == "" and n > 0 and n <= 10_000;
    indexed := useIndex;
    target := key(n);
    if (indexed) index := ?Expiry.Index<Nat>(rows);
    for (i in Nat.range(1, n + 1)) {
      switch index {
        case null rows.add(Text.compare, key(i), { value = i; expiresAt = 100 });
        case (?cache) cache.put(key(i), i, 100);
      }
    }
  };

  // A full cleanup before the same requested lookup. Never mutate an iterator's map.
  func scan(now : Int) : ?Nat {
    let expired = List.empty<Text>();
    for ((k, item) in rows.entries()) {
      if (item.expiresAt <= now) expired.add(k)
    };
    for (k in expired.values()) rows.remove(Text.compare, k);
    let ?item = rows.get(Text.compare, target) else return null;
    ?item.value
  };

  public func probe(now : Int, budget : Nat) : async (Nat64, ?Nat, Nat) {
    assert budget <= 100;
    var result : ?Nat = null;
    let cost = IC.countInstructions(func() {
      result := switch index {
        case null scan(now);
        case (?cache) cache.getAndPrune(target, now, budget);
      }
    });
    (cost, result, rows.size())
  };

  public query func status() : async (Nat, Nat) {
    switch index {
      case null (rows.size(), 0);
      case (?cache) (rows.size(), cache.markerCount());
    }
  };
}
