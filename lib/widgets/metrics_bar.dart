import 'package:arena_core/arena_core.dart';
import 'package:flutter/material.dart';
import '../theme.dart';

/// The instrument's gauges: utilization, external fragmentation, and a free-list
/// histogram by prefix order (the read-out a real buddy allocator keeps).
class MetricsBar extends StatelessWidget {
  final ArenaMetrics metrics;

  const MetricsBar({super.key, required this.metrics});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth > 560;
      final gauges = [
        _Gauge(
          label: 'Utilization',
          value: metrics.utilization,
          color: Palette.signal,
          readout: '${(metrics.utilization * 100).toStringAsFixed(1)}%',
          sub: '${grouped(metrics.allocatedAddresses)} / ${grouped(metrics.totalAddresses)}',
        ),
        _Gauge(
          label: 'Fragmentation',
          value: metrics.externalFragmentation,
          color: Palette.warn,
          readout: '${(metrics.externalFragmentation * 100).toStringAsFixed(1)}%',
          sub: 'largest free ${grouped(metrics.largestFreeBlock)}',
        ),
      ];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (wide)
            Row(children: [
              Expanded(child: gauges[0]),
              const SizedBox(width: 14),
              Expanded(child: gauges[1]),
            ])
          else ...[
            gauges[0],
            const SizedBox(height: 12),
            gauges[1],
          ],
          const SizedBox(height: 16),
          _FreeList(histogram: metrics.freeListByPrefix),
        ],
      );
    });
  }
}

class _Gauge extends StatelessWidget {
  final String label;
  final double value; // 0..1
  final Color color;
  final String readout;
  final String sub;

  const _Gauge({
    required this.label,
    required this.value,
    required this.color,
    required this.readout,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(label.toUpperCase(),
                style: const TextStyle(
                    color: Palette.inkFaint,
                    fontSize: 10,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w600)),
            Text(readout,
                style: kMonoStyle.copyWith(
                    color: color, fontSize: 16, fontWeight: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value.clamp(0, 1)),
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOut,
            builder: (context, v, _) => LinearProgressIndicator(
              value: v,
              minHeight: 6,
              backgroundColor: Palette.line,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(sub, style: const TextStyle(color: Palette.inkFaint, fontSize: 11)),
      ],
    );
  }
}

class _FreeList extends StatelessWidget {
  final Map<int, int> histogram;
  const _FreeList({required this.histogram});

  @override
  Widget build(BuildContext context) {
    final entries = histogram.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('FREE LIST  (blocks per prefix)',
            style: TextStyle(
                color: Palette.inkFaint,
                fontSize: 10,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        if (entries.isEmpty)
          const Text('no free blocks — arena full',
              style: TextStyle(color: Palette.inkFaint, fontSize: 12))
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in entries)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: Palette.signalDim.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Palette.line),
                  ),
                  child: Text('/${e.key} × ${e.value}',
                      style: kMonoStyle.copyWith(
                          color: Palette.signal, fontSize: 12)),
                ),
            ],
          ),
      ],
    );
  }
}
