import Principal "mo:core/Principal";
import Time "mo:core/Time";
import Expiry "../src/Expiry";

// A local teaching canister. Each caller has one numeric value for 60 seconds.
actor {
  let rows = Expiry.empty<Nat>();
  transient let cache = Expiry.Index<Nat>(rows);

  public shared ({ caller }) func put(value : Nat) : async () {
    let now = Time.now();
    ignore cache.prune(now, 2);
    cache.put(caller.toText(), value, now + 60_000_000_000)
  };

  public shared query ({ caller }) func peek() : async ?Nat {
    cache.peek(caller.toText(), Time.now())
  };

  public shared ({ caller }) func readAndClean() : async ?Nat {
    cache.getAndPrune(caller.toText(), Time.now(), 2)
  };
}
