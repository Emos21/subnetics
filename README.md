# Subnetics

**Plan IPv4 address space the way an operating system manages memory.**

> Subnetics began as a small IPv4 subnet calculator with a bit-field visualizer.
> This release is a thorough polish of that prototype: the bit toy grew up into
> **ARENA**, a full address-space planner. The CIDR math from the original is now
> a tested, standalone engine, and the UI was rebuilt around a single insight the
> first version only hinted at.

Subnetics is built on one idea most network tools miss: **CIDR subnetting and the
binary buddy allocator that an OS uses for heap memory are the same algorithm.**

- A `/24` splitting into two `/25`s is a memory block splitting into two buddies.
- Freeing two adjacent buddies and merging them into a `/23` is *exactly* route
  summarization.
- A network you cannot fit a `/22` into despite having the free addresses is
  suffering *external fragmentation*, the same failure a memory allocator has.

So ARENA treats a parent block as a buddy-allocation arena. You declare demands
(departments and host counts); it packs them into the smallest aligned blocks,
splitting as needed. You free a block and watch it **coalesce** with its buddy.
The whole address space is drawn as a **recursive binary treemap** where every
split halves the rectangle, so the picture you see *is* the prefix tree.

This framing, as an interactive instrument, has not been built before.

## What it does

- **Buddy allocation** of CIDR blocks: smallest-fitting, lowest-address,
  deterministic. The same plan always lays out the same way.
- **Live coalescing**: tap any tile to free it; adjacent free buddies merge back
  up toward the arena, several levels at once.
- **Fragmentation instrument**: utilization, external fragmentation, and a
  free-list histogram by prefix order, the read-out a real allocator keeps.
- **Route summarization**: the minimal set of CIDR aggregates that exactly
  covers all allocations, i.e. the routes you would advertise upstream.
- **VLSM re-pack**: re-lay everything largest-first to show how allocation order
  removes fragmentation.
- Responsive (mobile-first), dark instrument aesthetic, no plugins, no network
  calls, no permissions. One codebase for Android, iOS, web, and desktop.

## Architecture

The engine is a **separate pure-Dart package** with zero Flutter dependency, so
the allocator logic is decoupled from the UI and testable on its own.

```
packages/arena_core/          pure Dart engine (no Flutter)
  lib/src/cidr.dart           CIDR value type: split / buddy / parent / contains
  lib/src/allocator.dart      BuddyAllocator: allocate / free+coalesce / summarize / metrics
  lib/src/plan.dart           VLSM planner (largest-first)
  test/                       25 unit tests, run with the standalone Dart SDK
lib/                          Flutter app
  state/arena_controller.dart live ChangeNotifier over the allocator
  widgets/space_map.dart      the recursive binary treemap (CustomPainter)
  widgets/metrics_bar.dart    gauges + free-list histogram
  widgets/control_panel.dart  add demands, free blocks, re-pack
  widgets/summary_panel.dart  aggregated routes
  screens/home_screen.dart    responsive composition
test/widget_test.dart         app smoke tests
```

## Run it

```bash
cd ~/Desktop/subnetics

# 1. Verify the engine on its own (pure Dart, no Flutter needed):
dart test packages/arena_core            # 25 tests

# 2. Generate platform scaffolding and run the app:
flutter create . --project-name subnetics   # backfills android/ios/web; won't touch lib/
flutter pub get
flutter run -d chrome                     # or any connected device / desktop
flutter test                              # widget smoke tests
```

## The equivalence, stated plainly

| Operating system memory      | IPv4 network planning            |
| ---------------------------- | -------------------------------- |
| Buddy block                  | CIDR block                       |
| Split block into two buddies | Subnet a block into two halves   |
| Coalesce free buddies        | Summarize / aggregate routes     |
| Internal fragmentation       | Hosts wasted by power-of-two fit |
| External fragmentation       | No contiguous block for a demand |

ARENA is the tool that makes both columns the same screen.
