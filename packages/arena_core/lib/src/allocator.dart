import 'cidr.dart';

/// One satisfied allocation: a block of address space handed to a named owner.
class Allocation {
  final String owner;
  final Cidr block;
  final int requestedHosts;

  const Allocation(this.owner, this.block, this.requestedHosts);

  /// Fraction of the block's usable hosts the request actually needed. The gap
  /// from 1.0 is internal fragmentation, the price of power-of-two rounding.
  double get fill =>
      block.usableHosts == 0 ? 0 : requestedHosts / block.usableHosts;
}

/// A snapshot of how full and how fragmented the arena is.
class ArenaMetrics {
  final int totalAddresses;
  final int allocatedAddresses;
  final int largestFreeBlock;
  final Map<int, int> freeListByPrefix; // prefix -> count of free blocks

  const ArenaMetrics({
    required this.totalAddresses,
    required this.allocatedAddresses,
    required this.largestFreeBlock,
    required this.freeListByPrefix,
  });

  int get freeAddresses => totalAddresses - allocatedAddresses;

  double get utilization =>
      totalAddresses == 0 ? 0 : allocatedAddresses / totalAddresses;

  /// External fragmentation: the share of free space that does NOT sit in the
  /// single largest contiguous free block. 0 means free space is one clean
  /// chunk; near 1 means it is shattered into scraps. This is the number that
  /// decides whether a big request can still be satisfied.
  double get externalFragmentation => freeAddresses == 0
      ? 0
      : 1 - (largestFreeBlock / freeAddresses);
}

/// An IPv4 address-space planner built as a binary buddy allocator.
///
/// Start with one free block (the arena). Allocation finds the smallest free
/// block that fits, splitting larger blocks into buddies as needed. Freeing
/// coalesces a block with its buddy back up toward the arena. The same machine
/// that manages OS heap memory, addressing a network.
class BuddyAllocator {
  final Cidr arena;

  /// Free blocks, each a whole unallocated CIDR. Kept disjoint and maximally
  /// coalesced at all times (the buddy invariant).
  final Set<Cidr> _free = {};
  final List<Allocation> _allocations = [];

  BuddyAllocator(this.arena) {
    _free.add(arena);
  }

  List<Allocation> get allocations => List.unmodifiable(_allocations);
  List<Cidr> get freeBlocks => List.unmodifiable(_free);

  /// Allocate a block of exactly [prefix] for [owner]. Returns the block, or
  /// null when no free block can satisfy it. Deterministic: picks the tightest
  /// fitting free block, breaking ties by lowest address, so the same plan
  /// always lays out the same way.
  Cidr? allocate(int prefix, {String owner = 'block', int? requestedHosts}) {
    Cidr? best;
    for (final f in _free) {
      if (f.prefix > prefix) continue; // too small to hold the request
      final better = best == null ||
          f.prefix > best.prefix ||
          (f.prefix == best.prefix && f.base < best.base);
      if (better) best = f;
    }
    if (best == null) return null;

    _free.remove(best);
    var block = best;
    // Split down to the requested size, parking each upper buddy as free.
    while (block.prefix < prefix) {
      final (lower, upper) = block.split();
      _free.add(upper);
      block = lower;
    }
    _allocations.add(Allocation(
      owner,
      block,
      requestedHosts ?? block.usableHosts,
    ));
    return block;
  }

  /// Allocate the smallest block that holds [hosts] usable addresses.
  Cidr? allocateHosts(int hosts, {String owner = 'block'}) =>
      allocate(Cidr.prefixForHosts(hosts), owner: owner, requestedHosts: hosts);

  /// Return [block] to the free pool and coalesce it with its buddy, repeatedly,
  /// for as long as the buddy is wholly free. Returns the largest block the
  /// release coalesced into (useful for animating the merge).
  Cidr free(Cidr block) {
    _allocations.removeWhere((a) => a.block == block);
    var current = block;
    while (true) {
      final b = current.buddy;
      if (b != null && _free.contains(b)) {
        _free.remove(b);
        current = current.parent;
      } else {
        break;
      }
    }
    _free.add(current);
    return current;
  }

  /// Free by owner name. Returns the coalesced block, or null if not found.
  Cidr? freeOwner(String owner) {
    final hit = _allocations.where((a) => a.owner == owner).toList();
    if (hit.isEmpty) return null;
    return free(hit.first.block);
  }

  /// Minimal set of CIDR aggregates that exactly covers the current
  /// allocations: route summarization. Two allocated buddies collapse into
  /// their parent, repeatedly, until nothing more can merge. This is the route
  /// table you would actually advertise upstream.
  List<Cidr> summarize() {
    final set = <Cidr>{for (final a in _allocations) a.block};
    var merged = true;
    while (merged) {
      merged = false;
      for (final c in set.toList()) {
        if (!set.contains(c)) continue; // already merged away this pass
        final b = c.buddy;
        if (b != null && set.contains(b)) {
          set.remove(c);
          set.remove(b);
          set.add(c.parent);
          merged = true;
        }
      }
    }
    final list = set.toList()
      ..sort((a, b) => a.base != b.base
          ? a.base.compareTo(b.base)
          : a.prefix.compareTo(b.prefix));
    return list;
  }

  ArenaMetrics get metrics {
    var allocated = 0;
    for (final a in _allocations) {
      allocated += a.block.size;
    }
    var largest = 0;
    final histogram = <int, int>{};
    for (final f in _free) {
      if (f.size > largest) largest = f.size;
      histogram.update(f.prefix, (v) => v + 1, ifAbsent: () => 1);
    }
    return ArenaMetrics(
      totalAddresses: arena.size,
      allocatedAddresses: allocated,
      largestFreeBlock: largest,
      freeListByPrefix: histogram,
    );
  }

  /// Reset to a single free arena.
  void clear() {
    _free
      ..clear()
      ..add(arena);
    _allocations.clear();
  }
}
