import 'package:arena_core/arena_core.dart';
import 'package:flutter/material.dart';
import '../theme.dart';

/// One placed tile: a CIDR leaf and the rectangle it occupies in the map.
class _Tile {
  final Cidr cidr;
  final Rect rect;
  final String? owner;
  final Color color;
  const _Tile(this.cidr, this.rect, this.owner, this.color);
}

/// A space-filling map of the whole arena. Each prefix level halves the
/// rectangle (alternating horizontal/vertical), so a tile's area is exactly
/// proportional to its block size and the picture is, literally, the prefix
/// tree of the address space. Allocated leaves are colored by owner; free
/// leaves are dark. Tapping an allocated tile frees it.
class SpaceMap extends StatelessWidget {
  final Cidr arena;
  final List<Allocation> allocations;
  final List<Cidr> freeBlocks;
  final Color Function(String owner) colorFor;
  final void Function(Cidr block) onFree;

  const SpaceMap({
    super.key,
    required this.arena,
    required this.allocations,
    required this.freeBlocks,
    required this.colorFor,
    required this.onFree,
  });

  /// Locate a leaf's rectangle by walking its base bits below the arena prefix,
  /// halving the rect at each step. Even depths split left/right, odd depths
  /// split top/bottom, which keeps tiles close to square.
  Rect _rectFor(Cidr leaf, Rect full) {
    var rect = full;
    final depth = leaf.prefix - arena.prefix;
    for (var d = 0; d < depth; d++) {
      final bitPos = 32 - arena.prefix - 1 - d;
      final bit = (leaf.base >> bitPos) & 1;
      if (d.isEven) {
        final half = rect.width / 2;
        rect = bit == 0
            ? Rect.fromLTWH(rect.left, rect.top, half, rect.height)
            : Rect.fromLTWH(rect.left + half, rect.top, half, rect.height);
      } else {
        final half = rect.height / 2;
        rect = bit == 0
            ? Rect.fromLTWH(rect.left, rect.top, rect.width, half)
            : Rect.fromLTWH(rect.left, rect.top + half, rect.width, half);
      }
    }
    return rect;
  }

  List<_Tile> _layout(Rect full) {
    final tiles = <_Tile>[
      for (final a in allocations)
        _Tile(a.block, _rectFor(a.block, full), a.owner, colorFor(a.owner)),
      for (final f in freeBlocks) _Tile(f, _rectFor(f, full), null, Palette.free),
    ];
    // Bigger tiles first so labels of large blocks aren't hidden under hit order.
    tiles.sort((a, b) => b.cidr.size.compareTo(a.cidr.size));
    return tiles;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final full = Offset.zero & constraints.biggest;
        final tiles = _layout(full);
        return GestureDetector(
          onTapUp: (details) {
            final p = details.localPosition;
            for (final t in tiles) {
              if (t.owner != null && t.rect.contains(p)) {
                onFree(t.cidr);
                return;
              }
            }
          },
          child: CustomPaint(
            size: constraints.biggest,
            painter: _MapPainter(tiles),
          ),
        );
      },
    );
  }
}

class _MapPainter extends CustomPainter {
  final List<_Tile> tiles;
  _MapPainter(this.tiles);

  @override
  void paint(Canvas canvas, Size size) {
    // Substrate.
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10)),
      Paint()..color = Palette.base,
    );

    for (final t in tiles) {
      final r = t.rect.deflate(1.5);
      if (r.width <= 0 || r.height <= 0) continue;
      final rr = RRect.fromRectAndRadius(r, const Radius.circular(4));
      final allocated = t.owner != null;

      canvas.drawRRect(
        rr,
        Paint()
          ..color = allocated
              ? t.color.withValues(alpha: 0.22)
              : Palette.free.withValues(alpha: 0.6),
      );
      canvas.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = allocated ? 1.4 : 1
          ..color = allocated
              ? t.color.withValues(alpha: 0.9)
              : Palette.line,
      );

      _label(canvas, r, t, allocated);
    }
  }

  void _label(Canvas canvas, Rect r, _Tile t, bool allocated) {
    if (r.width < 64 || r.height < 30) return;
    final title = allocated ? t.owner! : 'free';
    final sub = t.cidr.label;
    final hostLine = allocated ? '${grouped(t.cidr.usableHosts)} hosts' : '';

    final titleTp = TextPainter(
      text: TextSpan(
        text: title,
        style: TextStyle(
          color: allocated ? t.color : Palette.inkFaint,
          fontSize: 13,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: r.width - 16);

    final subTp = TextPainter(
      text: TextSpan(
        text: hostLine.isEmpty ? sub : '$sub   ·   $hostLine',
        style: kMonoStyle.copyWith(
          color: allocated ? Palette.ink.withValues(alpha: 0.8) : Palette.inkFaint,
          fontSize: 11,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: r.width - 16);

    titleTp.paint(canvas, Offset(r.left + 8, r.top + 7));
    if (r.height >= 44) {
      subTp.paint(canvas, Offset(r.left + 8, r.top + 7 + titleTp.height + 3));
    }
  }

  @override
  bool shouldRepaint(_MapPainter old) => old.tiles != tiles;
}
