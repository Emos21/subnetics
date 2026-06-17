import 'package:arena_core/arena_core.dart';
import 'package:flutter/material.dart';
import '../state/arena_controller.dart';
import '../theme.dart';
import '../widgets/control_panel.dart';
import '../widgets/metrics_bar.dart';
import '../widgets/panel.dart';
import '../widgets/space_map.dart';
import '../widgets/summary_panel.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final controller = ArenaController();
  final _arenaField = TextEditingController(text: '10.10.0.0/22');

  @override
  void dispose() {
    controller.dispose();
    _arenaField.dispose();
    super.dispose();
  }

  void _applyArena() {
    try {
      controller.setArena(Cidr.parse(_arenaField.text.trim()));
    } on FormatException catch (e) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Palette.surfaceHigh,
          content: Text(e.message,
              style: const TextStyle(color: Palette.danger)),
        ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 44),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _header(),
                      const SizedBox(height: 20),
                      if (controller.notice != null) ...[
                        _noticeBar(controller.notice!),
                        const SizedBox(height: 14),
                      ],
                      _body(),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('IP ADDRESS SPACE AS A BUDDY ALLOCATOR',
            style: TextStyle(
                color: Palette.signal,
                fontSize: 12,
                letterSpacing: 2.2,
                fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 14,
          runSpacing: 10,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('ARENA',
                    style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                        color: Palette.ink)),
                const SizedBox(width: 10),
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: Palette.signal,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                          color: Palette.signal.withValues(alpha: 0.6),
                          blurRadius: 10)
                    ],
                  ),
                ),
              ],
            ),
            _arenaSelector(),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
            'Plan a network the way an operating system manages memory. Split, free, coalesce.',
            style: TextStyle(color: Palette.inkDim, fontSize: 14)),
      ],
    );
  }

  Widget _arenaSelector() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: Palette.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Palette.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('arena',
              style: TextStyle(color: Palette.inkFaint, fontSize: 12)),
          const SizedBox(width: 10),
          SizedBox(
            width: 150,
            child: TextField(
              controller: _arenaField,
              onSubmitted: (_) => _applyArena(),
              style: kMonoStyle.copyWith(color: Palette.ink, fontSize: 15),
              decoration: const InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: '10.0.0.0/22',
                hintStyle: TextStyle(color: Palette.inkFaint),
              ),
            ),
          ),
          IconButton(
            onPressed: _applyArena,
            icon: const Icon(Icons.check, size: 18),
            color: Palette.signal,
            splashRadius: 16,
            tooltip: 'Reset arena',
          ),
        ],
      ),
    );
  }

  Widget _noticeBar(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Palette.signalDim.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Palette.signal.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, size: 16, color: Palette.signal),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: const TextStyle(color: Palette.ink, fontSize: 13)),
          ),
        ],
      ),
    );
  }

  Widget _mapPanel() {
    return Panel(
      title: 'Address space  ·  ${controller.arena.label}',
      trailing: const Text('tap a tile to free it',
          style: TextStyle(color: Palette.inkFaint, fontSize: 12)),
      child: AspectRatio(
        aspectRatio: 16 / 10,
        child: SpaceMap(
          arena: controller.arena,
          allocations: controller.allocations,
          freeBlocks: controller.freeBlocks,
          colorFor: controller.colorFor,
          onFree: controller.freeBlock,
        ),
      ),
    );
  }

  Widget _body() {
    final left = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _mapPanel(),
        const SizedBox(height: 16),
        Panel(title: 'Instrument', child: MetricsBar(metrics: controller.metrics)),
      ],
    );

    final right = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ControlPanel(
          allocations: controller.allocations,
          colorFor: controller.colorFor,
          onAdd: controller.addDemand,
          onFree: controller.freeBlock,
          onRepack: controller.repackVlsm,
        ),
        const SizedBox(height: 16),
        SummaryPanel(
          summary: controller.summary,
          allocationCount: controller.allocations.length,
        ),
      ],
    );

    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth > 820) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 6, child: left),
            const SizedBox(width: 16),
            Expanded(flex: 5, child: right),
          ],
        );
      }
      return Column(
        children: [left, const SizedBox(height: 16), right],
      );
    });
  }
}
