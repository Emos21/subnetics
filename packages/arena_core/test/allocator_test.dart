import 'package:arena_core/arena_core.dart';
import 'package:test/test.dart';

void main() {
  group('Allocation', () {
    test('hands out aligned blocks of the right size, lowest address first', () {
      final a = BuddyAllocator(Cidr.parse('10.0.0.0/24'));
      final x = a.allocate(26, owner: 'x');
      final y = a.allocate(26, owner: 'y');
      expect(x, Cidr.parse('10.0.0.0/26'));
      expect(y, Cidr.parse('10.0.0.64/26'));
    });

    test('no two allocations ever overlap', () {
      final a = BuddyAllocator(Cidr.parse('10.0.0.0/24'));
      final blocks = [
        a.allocateHosts(60, owner: 'a'), // /26
        a.allocateHosts(28, owner: 'b'), // /27
        a.allocateHosts(10, owner: 'c'), // /28
        a.allocateHosts(120, owner: 'd'), // /25
      ];
      for (var i = 0; i < blocks.length; i++) {
        for (var j = i + 1; j < blocks.length; j++) {
          expect(blocks[i]!.overlaps(blocks[j]!), isFalse,
              reason: '${blocks[i]} overlaps ${blocks[j]}');
        }
      }
    });

    test('returns null when the arena cannot fit the request', () {
      final a = BuddyAllocator(Cidr.parse('10.0.0.0/29')); // 8 addresses
      expect(a.allocate(28), isNull); // would need 16
      a.allocate(30, owner: 'p');
      a.allocate(30, owner: 'q');
      expect(a.allocate(30, owner: 'r'), isNull); // full
    });

    test('allocateHosts rounds up to a power of two', () {
      final a = BuddyAllocator(Cidr.parse('10.0.0.0/24'));
      expect(a.allocateHosts(100)!.prefix, 25); // 126 usable
      expect(a.allocateHosts(2)!.prefix, 31); //   /31 point-to-point, RFC 3021
    });
  });

  group('Free and coalesce', () {
    test('freeing two buddies merges them back into the parent', () {
      final a = BuddyAllocator(Cidr.parse('10.0.0.0/24'));
      final x = a.allocate(25, owner: 'x')!; // 10.0.0.0/25
      final y = a.allocate(25, owner: 'y')!; // 10.0.0.128/25
      a.free(x);
      final coalesced = a.free(y);
      expect(coalesced, Cidr.parse('10.0.0.0/24')); // whole arena restored
      expect(a.freeBlocks, [Cidr.parse('10.0.0.0/24')]);
    });

    test('does not coalesce when the buddy is still in use', () {
      final a = BuddyAllocator(Cidr.parse('10.0.0.0/24'));
      final x = a.allocate(25, owner: 'x')!;
      a.allocate(25, owner: 'y'); // buddy stays allocated
      final coalesced = a.free(x);
      expect(coalesced, Cidr.parse('10.0.0.0/25')); // no merge upward
    });

    test('coalescing cascades several levels up', () {
      final a = BuddyAllocator(Cidr.parse('10.0.0.0/24'));
      final blocks = [
        a.allocate(27, owner: 'a')!,
        a.allocate(27, owner: 'b')!,
        a.allocate(27, owner: 'c')!,
        a.allocate(27, owner: 'd')!,
      ];
      for (final b in blocks) {
        a.free(b);
      }
      // Four /27s that tile a /25 should collapse all the way to the arena.
      expect(a.freeBlocks.length, 1);
      expect(a.freeBlocks.single, Cidr.parse('10.0.0.0/24'));
    });

    test('freed space can satisfy a larger later request', () {
      final a = BuddyAllocator(Cidr.parse('10.0.0.0/24'));
      final x = a.allocate(26, owner: 'x')!;
      final y = a.allocate(26, owner: 'y')!;
      a.free(x);
      a.free(y); // coalesce back to a /25-worth of contiguous space
      expect(a.allocate(25, owner: 'big'), isNotNull);
    });
  });

  group('Fragmentation metrics', () {
    test('a fresh arena is fully free and unfragmented', () {
      final a = BuddyAllocator(Cidr.parse('10.0.0.0/24'));
      final m = a.metrics;
      expect(m.utilization, 0);
      expect(m.externalFragmentation, 0);
      expect(m.largestFreeBlock, 256);
    });

    test('utilization tracks allocated address count', () {
      final a = BuddyAllocator(Cidr.parse('10.0.0.0/24'));
      a.allocate(25, owner: 'half'); // 128 of 256
      expect(a.metrics.utilization, closeTo(0.5, 1e-9));
    });

    test('interleaved free leaves measurable external fragmentation', () {
      final a = BuddyAllocator(Cidr.parse('10.0.0.0/24'));
      final b0 = a.allocate(26, owner: '0')!; // 10.0.0.0/26
      a.allocate(26, owner: '1'); //             10.0.0.64/26 stays allocated
      final b2 = a.allocate(26, owner: '2')!; // 10.0.0.128/26
      a.allocate(26, owner: '3'); //             10.0.0.192/26 stays allocated
      a.free(b0);
      a.free(b2); // two non-adjacent free /26s: cannot coalesce
      final m = a.metrics;
      expect(m.freeAddresses, 128);
      expect(m.largestFreeBlock, 64); // no single contiguous /25 exists
      expect(m.externalFragmentation, closeTo(0.5, 1e-9));
    });
  });

  group('Route summarization', () {
    test('two adjacent buddies summarize to one supernet', () {
      final a = BuddyAllocator(Cidr.parse('192.168.0.0/16'));
      a.allocate(24, owner: 'a'); // 192.168.0.0/24
      a.allocate(24, owner: 'b'); // 192.168.1.0/24
      expect(a.summarize(), [Cidr.parse('192.168.0.0/23')]);
    });

    test('non-adjacent allocations stay separate', () {
      final a = BuddyAllocator(Cidr.parse('192.168.0.0/16'));
      a.allocate(24, owner: 'a'); // .0.0/24
      a.free(a.allocate(24, owner: 'gap')!); // hole at .1.0/24
      a.allocate(24, owner: 'c'); // takes .1.0 again? no - lowest fit
      // Force a real gap: allocate .0.0/24 and .2.0/24 only.
      final b = BuddyAllocator(Cidr.parse('192.168.0.0/16'));
      b.allocate(23, owner: 'pad'); // consumes .0.0/23 (.0 and .1)
      b.allocate(24, owner: 'c'); //   .2.0/24
      final summary = b.summarize();
      expect(summary.length, 2);
      expect(summary, contains(Cidr.parse('192.168.0.0/23')));
      expect(summary, contains(Cidr.parse('192.168.2.0/24')));
    });

    test('a full tile of children summarizes to the parent', () {
      final a = BuddyAllocator(Cidr.parse('10.0.0.0/22'));
      for (var i = 0; i < 4; i++) {
        a.allocate(24, owner: 'n$i');
      }
      expect(a.summarize(), [Cidr.parse('10.0.0.0/22')]);
    });
  });

  group('VLSM planning', () {
    test('places a realistic department plan without overlap', () {
      final plan = planVlsm(Cidr.parse('10.10.0.0/22'), const [
        Requirement('Engineering', 200),
        Requirement('Sales', 50),
        Requirement('Ops', 25),
        Requirement('DMZ', 10),
        Requirement('Link-AB', 2),
      ]);
      expect(plan.complete, isTrue);
      expect(plan.placed.length, 5);
      // Largest-first: Engineering should get the lowest, biggest block.
      final eng = plan.placed.firstWhere((p) => p.owner == 'Engineering');
      expect(eng.block.prefix, 24); // 254 usable covers 200
      expect(eng.block.base, Cidr.parse('10.10.0.0/24').base);
      for (var i = 0; i < plan.placed.length; i++) {
        for (var j = i + 1; j < plan.placed.length; j++) {
          expect(plan.placed[i].block.overlaps(plan.placed[j].block), isFalse);
        }
      }
    });

    test('reports requirements that do not fit', () {
      final plan = planVlsm(Cidr.parse('10.0.0.0/28'), const [
        Requirement('A', 6),
        Requirement('B', 6),
        Requirement('C', 6), // arena is only 16 addresses; third cannot fit
      ]);
      expect(plan.complete, isFalse);
      expect(plan.unplaced.map((r) => r.name), contains('C'));
    });
  });
}
