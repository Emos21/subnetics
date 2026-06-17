import 'package:arena_core/arena_core.dart';
import 'package:test/test.dart';

void main() {
  group('Cidr parsing and geometry', () {
    test('parses and masks host bits away', () {
      final c = Cidr.parse('192.168.1.10/24');
      expect(c.label, '192.168.1.0/24');
      expect(c.dotted, '192.168.1.0');
      expect(c.prefix, 24);
    });

    test('bare address is a /32', () {
      expect(Cidr.parse('8.8.8.8').label, '8.8.8.8/32');
    });

    test('rejects nonsense', () {
      expect(() => Cidr.parse('256.0.0.1/24'), throwsFormatException);
      expect(() => Cidr.parse('10.0.0.0/33'), throwsFormatException);
      expect(() => Cidr.parse('10.0.0/24'), throwsFormatException);
    });

    test('size, last and usable hosts', () {
      final c = Cidr.parse('10.0.0.0/24');
      expect(c.size, 256);
      expect(c.last, Cidr.parse('10.0.0.255/32').base);
      expect(c.usableHosts, 254);
      expect(Cidr.parse('10.0.0.0/31').usableHosts, 2); // RFC 3021
      expect(Cidr.parse('10.0.0.0/32').usableHosts, 1);
    });

    test('containment and overlap', () {
      final parent = Cidr.parse('10.0.0.0/16');
      final child = Cidr.parse('10.0.5.0/24');
      final outside = Cidr.parse('10.1.0.0/24');
      expect(parent.contains(child), isTrue);
      expect(parent.contains(outside), isFalse);
      expect(parent.overlaps(child), isTrue);
      expect(child.overlaps(outside), isFalse);
    });
  });

  group('Buddy arithmetic (the core equivalence)', () {
    test('split yields two aligned halves', () {
      final (lo, hi) = Cidr.parse('10.0.0.0/23').split();
      expect(lo.label, '10.0.0.0/24');
      expect(hi.label, '10.0.1.0/24');
      expect(lo.size + hi.size, Cidr.parse('10.0.0.0/23').size);
    });

    test('buddy of a block is its sibling', () {
      expect(Cidr.parse('10.0.0.0/24').buddy, Cidr.parse('10.0.1.0/24'));
      expect(Cidr.parse('10.0.1.0/24').buddy, Cidr.parse('10.0.0.0/24'));
      expect(Cidr.parse('10.0.0.0/0').buddy, isNull); // whole space has none
    });

    test('a block and its buddy coalesce to their shared parent', () {
      final lower = Cidr.parse('10.0.0.0/24');
      expect(lower.parent, Cidr.parse('10.0.0.0/23'));
      expect(lower.buddy!.parent, lower.parent);
      expect(lower.isLowerBuddy, isTrue);
      expect(lower.buddy!.isLowerBuddy, isFalse);
    });

    test('prefixForHosts picks the tightest block', () {
      expect(Cidr.prefixForHosts(50), 26); // /26 -> 62 usable
      expect(Cidr.prefixForHosts(62), 26);
      expect(Cidr.prefixForHosts(63), 25); // /25 -> 126 usable
      expect(Cidr.prefixForHosts(1), 32);
    });
  });
}
