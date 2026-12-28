import Int "mo:core/Int";
import Map "mo:core/Map";
import Order "mo:core/Order";
import Set "mo:core/Set";
import Text "mo:core/Text";

/// Time is supplied by the canister. Use one time unit throughout.
/// Keep the store in a persistent actor and the index in a transient field.
module {
  public type Entry<V> = { value : V; expiresAt : Int };
  public type Store<V> = Map.Map<Text, Entry<V>>;

  public func empty<V>() : Store<V> = Map.empty<Text, Entry<V>>();

  type Marker = (Int, Text);
  func order(a : Marker, b : Marker) : Order.Order {
    switch (Int.compare(a.0, b.0)) {
      case (#equal) Text.compare(a.1, b.1);
      case (other) other;
    }
  };

  /// Build once per install or upgrade. Route all later mutations through this instance.
  public class Index<V>(store : Store<V>) {
    let pending = Set.empty<Marker>();
    for ((key, item) in store.entries()) {
      pending.add(order, (item.expiresAt, key))
    };

    /// Physical counts include expired rows still waiting for reclamation.
    public func size() : Nat = store.size();
    public func markerCount() : Nat = pending.size();

    public func put(key : Text, value : V, expiresAt : Int) {
      switch (store.swap(Text.compare, key, { value; expiresAt })) {
        case (?old) pending.remove(order, (old.expiresAt, key));
        case null {};
      };
      pending.add(order, (expiresAt, key))
    };

    public func remove(key : Text) {
      let ?old = store.take(Text.compare, key) else return;
      pending.remove(order, (old.expiresAt, key))
    };

    /// Query-safe. Only the record itself determines visibility.
    public func peek(key : Text, now : Int) : ?V {
      let ?item = store.get(Text.compare, key) else return null;
      if (now < item.expiresAt) ?item.value else null
    };

    /// Limit work by markers examined, including orphaned and stale markers.
    public func prune(now : Int, budget : Nat) : Nat {
      var inspected = 0;
      var removed = 0;
      while (inspected < budget) {
        let ?(deadline, key) = pending.min() else return removed;
        if (deadline > now) return removed;
        inspected += 1;
        pending.remove(order, (deadline, key));
        switch (store.get(Text.compare, key)) {
          case null {};
          case (?item) {
            if (item.expiresAt == deadline) {
              store.remove(Text.compare, key);
              removed += 1
            } else {
              // An old marker must never delete a renewal.
              pending.add(order, (item.expiresAt, key))
            }
          };
        }
      };
      removed
    };

    /// Update path. The requested key may expire outside the cleanup budget.
    public func getAndPrune(key : Text, now : Int, budget : Nat) : ?V {
      ignore prune(now, budget);
      let ?item = store.get(Text.compare, key) else return null;
      if (now < item.expiresAt) return ?item.value;
      remove(key);
      null
    };
  };
}
