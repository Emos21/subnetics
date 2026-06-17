import 'allocator.dart';
import 'cidr.dart';

/// A named demand for address space, e.g. "Engineering needs 200 hosts".
class Requirement {
  final String name;
  final int hosts;

  const Requirement(this.name, this.hosts);
}

/// The outcome of laying a set of requirements into an arena.
class PlanResult {
  final List<Allocation> placed;
  final List<Requirement> unplaced;
  final ArenaMetrics metrics;
  final List<Cidr> summary;

  const PlanResult({
    required this.placed,
    required this.unplaced,
    required this.metrics,
    required this.summary,
  });

  bool get complete => unplaced.isEmpty;
}

/// Lay [requirements] into [arena] using the textbook VLSM discipline: sort by
/// size descending and allocate the largest first. Allocating big-to-small is
/// what keeps the buddy tree from shattering into unusable fragments, so this
/// is both the correct and the least-wasteful order.
PlanResult planVlsm(Cidr arena, List<Requirement> requirements) {
  final alloc = BuddyAllocator(arena);
  final ordered = [...requirements]
    ..sort((a, b) => b.hosts.compareTo(a.hosts));

  final placed = <Allocation>[];
  final unplaced = <Requirement>[];
  for (final req in ordered) {
    final block = alloc.allocateHosts(req.hosts, owner: req.name);
    if (block == null) {
      unplaced.add(req);
    } else {
      placed.add(Allocation(req.name, block, req.hosts));
    }
  }

  return PlanResult(
    placed: placed,
    unplaced: unplaced,
    metrics: alloc.metrics,
    summary: alloc.summarize(),
  );
}
