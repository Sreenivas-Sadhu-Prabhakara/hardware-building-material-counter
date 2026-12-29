import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/app_state.dart';
import '../domain/export.dart';
import 'app_scope.dart';
import 'widgets.dart';

/// Shows one finalised bill as a plain receipt the shopkeeper can copy and
/// hand over, and offers to record a correction (a new bill that replaces this
/// one) — never an edit of the recorded bill.
class ReceiptScreen extends StatelessWidget {
  const ReceiptScreen({required this.billId, super.key});

  final String billId;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final bill = state.register.byId(billId);
    final theme = Theme.of(context);

    if (bill == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Bill')),
        body: const EmptyHint(
          icon: Icons.receipt_long_outlined,
          title: 'Bill not found',
          body: 'This bill is no longer in the register.',
        ),
      );
    }

    final superseded = state.register.isSuperseded(bill.id);
    final text =
        billReceiptText(bill, state.currency, shopName: state.shopName);

    return Scaffold(
      appBar: AppBar(title: Text('Bill no. ${bill.billNo}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (superseded)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'A later correction replaced this bill, so it no longer counts '
                'in the totals. It is kept here for the record.',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onErrorContainer),
              ),
            ),
          if (bill.isCorrection)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'This bill was recorded as a correction of an earlier bill.',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onSecondaryContainer),
              ),
            ),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: SelectionArea(
              child: Text(
                text,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: text));
              ScaffoldMessenger.of(context)
                ..clearSnackBars()
                ..showSnackBar(
                    const SnackBar(content: Text('Receipt copied.')));
            },
            icon: const Icon(Icons.copy),
            label: const Text('Copy receipt'),
          ),
          const SizedBox(height: 8),
          if (!superseded && !state.isDamaged)
            FilledButton.icon(
              onPressed: () => _startCorrection(context, state, bill.id),
              icon: const Icon(Icons.edit_note),
              label: const Text('Record a correction'),
            ),
        ],
      ),
    );
  }

  Future<void> _startCorrection(
      BuildContext context, AppState state, String id) async {
    final error = state.startCorrection(id);
    if (!context.mounted) return;
    if (error != null) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    Navigator.of(context).popUntil((r) => r.isFirst);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(const SnackBar(
        content: Text(
            'Correction started on the Counter tab. Adjust the lines and '
            'finalise to replace the old bill.'),
      ));
  }
}
