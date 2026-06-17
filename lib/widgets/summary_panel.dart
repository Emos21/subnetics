import 'package:arena_core/arena_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme.dart';
import 'panel.dart';

/// The route summary: the minimal set of CIDR aggregates that exactly covers
/// every current allocation. This is the buddy-coalesce idea applied to the
/// allocated set, and it is the route table you would advertise upstream.
class SummaryPanel extends StatelessWidget {
  final List<Cidr> summary;
  final int allocationCount;

  const SummaryPanel({
    super.key,
    required this.summary,
    required this.allocationCount,
  });

  @override
  Widget build(BuildContext context) {
    final saved = allocationCount - summary.length;
    return Panel(
      title: 'Route summary',
      trailing: Text(
        summary.isEmpty
            ? '—'
            : '$allocationCount routes → ${summary.length}',
        style: kMonoStyle.copyWith(color: Palette.inkDim, fontSize: 12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (summary.isEmpty)
            const Text('Nothing allocated to summarize.',
                style: TextStyle(color: Palette.inkFaint, fontSize: 13))
          else ...[
            for (final c in summary)
              InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: c.label));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                      ..clearSnackBars()
                      ..showSnackBar(SnackBar(
                        behavior: SnackBarBehavior.floating,
                        backgroundColor: Palette.surfaceHigh,
                        duration: const Duration(milliseconds: 800),
                        content: Text('Copied  ${c.label}', style: kMonoStyle),
                      ));
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      const Icon(Icons.route, size: 14, color: Palette.signal),
                      const SizedBox(width: 10),
                      Text(c.label,
                          style: kMonoStyle.copyWith(
                              color: Palette.ink,
                              fontSize: 14,
                              fontWeight: FontWeight.w600)),
                      const Spacer(),
                      Text('${grouped(c.size)} addr',
                          style: kMonoStyle.copyWith(
                              color: Palette.inkFaint, fontSize: 11)),
                    ],
                  ),
                ),
              ),
            if (saved > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Coalesced $allocationCount allocations into ${summary.length} advertised routes.',
                  style: const TextStyle(
                      color: Palette.signal, fontSize: 11.5, height: 1.3),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
