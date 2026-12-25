import 'package:flutter/material.dart';

import '../services/gate_activity_export_service.dart';

class GateActivityExportButton extends StatefulWidget {
  const GateActivityExportButton({
    super.key,
    this.expanded = false,
    this.compact = false,
  });

  final bool expanded;
  final bool compact;

  @override
  State<GateActivityExportButton> createState() =>
      _GateActivityExportButtonState();
}

class _GateActivityExportButtonState extends State<GateActivityExportButton> {
  bool _exporting = false;

  Future<void> _export() async {
    setState(() => _exporting = true);
    try {
      final count = await GateActivityExportService.exportAll();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Excel file saved with $count gate activity records.'),
        backgroundColor: Colors.green,
      ));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Could not export gate activity: $error'),
        backgroundColor: Colors.red,
      ));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = _exporting ? 'Preparing Excel...' : 'Export Gate Activity';
    if (widget.compact) {
      return IconButton(
        tooltip: label,
        onPressed: _exporting ? null : _export,
        icon: _exporting
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.file_download_outlined),
        color: Colors.white,
      );
    }
    if (widget.expanded) {
      return SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: _exporting ? null : _export,
          icon: _exporting
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.download),
          label: Text(label),
        ),
      );
    }
    return FilledButton.icon(
      onPressed: _exporting ? null : _export,
      icon: _exporting
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.download),
      label: Text(label),
    );
  }
}
