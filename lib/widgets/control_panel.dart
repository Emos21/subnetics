import 'package:arena_core/arena_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme.dart';
import 'panel.dart';

/// Add a demand (a department and its host count) and review what is placed.
class ControlPanel extends StatefulWidget {
  final List<Allocation> allocations;
  final Color Function(String) colorFor;
  final void Function(String name, int hosts) onAdd;
  final void Function(Cidr block) onFree;
  final VoidCallback onRepack;

  const ControlPanel({
    super.key,
    required this.allocations,
    required this.colorFor,
    required this.onAdd,
    required this.onFree,
    required this.onRepack,
  });

  @override
  State<ControlPanel> createState() => _ControlPanelState();
}

class _ControlPanelState extends State<ControlPanel> {
  final _name = TextEditingController();
  final _hosts = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _hosts.dispose();
    super.dispose();
  }

  void _submit() {
    final hosts = int.tryParse(_hosts.text.trim());
    if (hosts == null || hosts <= 0) return;
    widget.onAdd(_name.text, hosts);
    _name.clear();
    _hosts.clear();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Panel(
      title: 'Demands',
      trailing: TextButton.icon(
        onPressed: widget.allocations.isEmpty ? null : widget.onRepack,
        icon: const Icon(Icons.auto_awesome_motion, size: 15),
        label: const Text('Re-pack VLSM'),
        style: TextButton.styleFrom(
          foregroundColor: Palette.signal,
          textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                flex: 5,
                child: _field(_name, 'department', TextInputType.text, null),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: _field(_hosts, 'hosts', TextInputType.number,
                    [FilteringTextInputFormatter.digitsOnly]),
              ),
              const SizedBox(width: 8),
              _addButton(),
            ],
          ),
          const SizedBox(height: 14),
          if (widget.allocations.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('No demands placed yet. Add one above.',
                  style: TextStyle(color: Palette.inkFaint, fontSize: 13)),
            )
          else
            ...widget.allocations.map(_row),
        ],
      ),
    );
  }

  Widget _field(TextEditingController c, String hint, TextInputType type,
      List<TextInputFormatter>? fmt) {
    return TextField(
      controller: c,
      keyboardType: type,
      inputFormatters: fmt,
      onSubmitted: (_) => _submit(),
      style: const TextStyle(color: Palette.ink, fontSize: 14),
      decoration: InputDecoration(
        isDense: true,
        hintText: hint,
        hintStyle: const TextStyle(color: Palette.inkFaint, fontSize: 13),
        filled: true,
        fillColor: Palette.surfaceHigh,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Palette.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Palette.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Palette.signal),
        ),
      ),
    );
  }

  Widget _addButton() {
    return SizedBox(
      height: 44,
      child: FilledButton(
        onPressed: _submit,
        style: FilledButton.styleFrom(
          backgroundColor: Palette.signal,
          foregroundColor: Palette.base,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: const Icon(Icons.add, size: 20),
      ),
    );
  }

  Widget _row(Allocation a) {
    final color = widget.colorFor(a.owner);
    final fillPct = (a.fill * 100).clamp(0, 100).toStringAsFixed(0);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(3),
              boxShadow: [
                BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 6)
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.owner,
                    style: const TextStyle(
                        color: Palette.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w600)),
                Text(
                    '${a.block.label}   ·   wants ${grouped(a.requestedHosts)} of ${grouped(a.block.usableHosts)}  ($fillPct%)',
                    style: kMonoStyle.copyWith(
                        color: Palette.inkDim, fontSize: 11)),
              ],
            ),
          ),
          IconButton(
            onPressed: () => widget.onFree(a.block),
            icon: const Icon(Icons.close, size: 16),
            color: Palette.inkFaint,
            splashRadius: 18,
            tooltip: 'Free ${a.block.label}',
          ),
        ],
      ),
    );
  }
}
