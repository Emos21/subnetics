/// A CIDR block of IPv4 address space, stored as a 32-bit base and a prefix.
///
/// The whole point of this type is that a CIDR block behaves exactly like a
/// block in a binary buddy allocator: it splits into two equal children, it has
/// exactly one buddy (its sibling under a common parent), and a block plus its
/// buddy coalesce into that parent. Those three operations are what makes IP
/// subnet planning and OS memory allocation the same problem.
class Cidr {
  /// Network address (already masked to [prefix]), as a 32-bit unsigned int.
  final int base;

  /// Prefix length, 0..32. Smaller prefix means a larger block.
  final int prefix;

  const Cidr(this.base, this.prefix)
      : assert(prefix >= 0 && prefix <= 32);

  /// Build from any address and prefix, masking the host bits away.
  factory Cidr.of(int address, int prefix) =>
      Cidr(address & _maskFor(prefix), prefix);

  /// Parse "a.b.c.d/p" or a bare "a.b.c.d" (treated as /32).
  factory Cidr.parse(String input) {
    final slash = input.indexOf('/');
    final addrPart = slash == -1 ? input : input.substring(0, slash);
    final prefix = slash == -1
        ? 32
        : int.tryParse(input.substring(slash + 1).trim()) ??
            (throw const FormatException('Prefix must be a number 0..32.'));
    if (prefix < 0 || prefix > 32) {
      throw const FormatException('Prefix must be between 0 and 32.');
    }
    final octets = addrPart.trim().split('.');
    if (octets.length != 4) {
      throw const FormatException('An IPv4 address needs four octets.');
    }
    var v = 0;
    for (final o in octets) {
      final n = int.tryParse(o);
      if (n == null || n < 0 || n > 255) {
        throw const FormatException('Each octet must be 0 to 255.');
      }
      v = (v << 8) | n;
    }
    return Cidr.of(v & 0xFFFFFFFF, prefix);
  }

  static int _maskFor(int p) =>
      p == 0 ? 0 : (0xFFFFFFFF << (32 - p)) & 0xFFFFFFFF;

  /// Number of addresses in the block (network + hosts + broadcast).
  int get size => 1 << (32 - prefix);

  /// Last address in the block (the broadcast address for the block).
  int get last => base + size - 1;

  /// The 32-bit subnet mask.
  int get mask => _maskFor(prefix);

  /// Usable host addresses. /31 (RFC 3021) and /32 report their full count.
  int get usableHosts => prefix >= 31 ? size : size - 2;

  /// True when [other] is fully inside this block.
  bool contains(Cidr other) => other.base >= base && other.last <= last;

  /// True when the two blocks share any address.
  bool overlaps(Cidr other) => base <= other.last && other.base <= last;

  /// The two equal children one level deeper. Returns (lower, upper).
  (Cidr, Cidr) split() {
    final child = prefix + 1;
    final half = 1 << (32 - child);
    return (Cidr(base, child), Cidr(base + half, child));
  }

  /// The block this one merges into when joined with its buddy.
  Cidr get parent =>
      prefix == 0 ? this : Cidr(base & _maskFor(prefix - 1), prefix - 1);

  /// The sibling block that shares this block's parent. Null for the whole
  /// address space (/0), which has no buddy.
  Cidr? get buddy {
    if (prefix == 0) return null;
    return Cidr(base ^ (1 << (32 - prefix)), prefix);
  }

  /// Whether this is the lower of the two buddies (the bit at this level is 0).
  bool get isLowerBuddy => (base & (1 << (32 - prefix))) == 0;

  /// Dotted-decimal base address, e.g. "10.0.1.0".
  String get dotted {
    final a = (base >> 24) & 0xFF;
    final b = (base >> 16) & 0xFF;
    final c = (base >> 8) & 0xFF;
    final d = base & 0xFF;
    return '$a.$b.$c.$d';
  }

  /// "10.0.1.0/24".
  String get label => '$dotted/$prefix';

  @override
  bool operator ==(Object other) =>
      other is Cidr && other.base == base && other.prefix == prefix;

  @override
  int get hashCode => Object.hash(base, prefix);

  @override
  String toString() => label;

  /// The smallest block (largest prefix) whose usable hosts cover [hosts].
  static int prefixForHosts(int hosts) {
    if (hosts <= 0) return 32;
    for (var p = 32; p >= 0; p--) {
      final usable = p >= 31 ? (1 << (32 - p)) : (1 << (32 - p)) - 2;
      if (usable >= hosts) return p;
    }
    return 0;
  }
}
