/// ARENA core: IPv4 address space modelled as a binary buddy allocator.
///
/// Pure Dart, no Flutter. CIDR subnetting and OS buddy memory allocation are
/// the same algorithm; this library makes that concrete and testable.
library;

export 'src/cidr.dart';
export 'src/allocator.dart';
export 'src/plan.dart';
