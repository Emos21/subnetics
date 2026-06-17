import 'package:arena_core/arena_core.dart';
import 'package:flutter/material.dart';
import '../theme.dart';

/// Live application state. Wraps a single [BuddyAllocator] as the source of
/// truth so the UI shows real allocator dynamics, including the fragmentation
/// that allocation order creates, rather than a re-planned ideal each frame.
class ArenaController extends ChangeNotifier {
  Cidr arena;
  late BuddyAllocator _alloc;
  final Map<String, Color> ownerColors = {};
  int _colorIndex = 0;
  String? notice;

  ArenaController([Cidr? start])
      : arena = start ?? Cidr.parse('10.10.0.0/22') {
    _alloc = BuddyAllocator(arena);
    _seed();
  }

  List<Allocation> get allocations => _alloc.allocations;
  List<Cidr> get freeBlocks => _alloc.freeBlocks;
  ArenaMetrics get metrics => _alloc.metrics;
  List<Cidr> get summary => _alloc.summarize();

  Color colorFor(String owner) =>
      ownerColors[owner] ?? Palette.inkDim;

  void _assignColor(String owner) {
    ownerColors.putIfAbsent(
        owner, () => Palette.owners[_colorIndex++ % Palette.owners.length]);
  }

  /// A realistic starting plan so the first paint already tells the story.
  void _seed() {
    for (final r in const [
      Requirement('Engineering', 200),
      Requirement('Sales', 60),
      Requirement('Ops', 25),
      Requirement('Guest-WiFi', 100),
    ]) {
      addDemand(r.name, r.hosts, quiet: true);
    }
  }

  /// Allocate the smallest block holding [hosts] usable addresses for [owner].
  bool addDemand(String owner, int hosts, {bool quiet = false}) {
    final name = owner.trim().isEmpty ? 'net-${allocations.length + 1}' : owner.trim();
    final block = _alloc.allocateHosts(hosts, owner: name);
    if (block == null) {
      notice = 'No contiguous block left for "$name" ($hosts hosts).';
      if (!quiet) notifyListeners();
      return false;
    }
    _assignColor(name);
    notice = null;
    if (!quiet) notifyListeners();
    return true;
  }

  /// Free a specific block and let it coalesce with its buddy.
  void freeBlock(Cidr block) {
    final matches = allocations.where((a) => a.block == block);
    final owner = matches.isEmpty ? null : matches.first.owner;
    final coalesced = _alloc.free(block);
    if (owner != null && allocations.every((a) => a.owner != owner)) {
      ownerColors.remove(owner);
    }
    notice = coalesced == block
        ? 'Freed ${block.label}.'
        : 'Freed ${block.label} → coalesced into ${coalesced.label}.';
    notifyListeners();
  }

  /// Re-pack everything currently allocated using textbook VLSM order
  /// (largest first). Demonstrates how ordering removes fragmentation.
  void repackVlsm() {
    final demands = [
      for (final a in allocations) Requirement(a.owner, a.requestedHosts),
    ];
    _alloc.clear();
    final colors = Map<String, Color>.from(ownerColors);
    ownerColors.clear();
    _colorIndex = 0;
    final result = planVlsm(arena, demands);
    for (final a in result.placed) {
      _alloc.allocateHosts(a.requestedHosts, owner: a.owner);
      ownerColors[a.owner] =
          colors[a.owner] ?? Palette.owners[_colorIndex++ % Palette.owners.length];
    }
    notice = result.complete
        ? 'Re-packed ${result.placed.length} blocks, largest first.'
        : '${result.unplaced.length} did not fit after re-pack.';
    notifyListeners();
  }

  void setArena(Cidr newArena) {
    arena = newArena;
    _alloc = BuddyAllocator(newArena);
    ownerColors.clear();
    _colorIndex = 0;
    notice = null;
    notifyListeners();
  }

  void clear() {
    _alloc.clear();
    ownerColors.clear();
    _colorIndex = 0;
    notice = null;
    notifyListeners();
  }
}
