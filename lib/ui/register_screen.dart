import 'package:flutter/material.dart';

import '../domain/dates.dart';
import '../domain/money.dart';
import '../domain/register.dart';
import 'app_scope.dart';
import 'receipt_screen.dart';
import 'theme.dart';
import 'widgets.dart';

/// The sales register: every finalised bill, newest first, with the day's and
/// the running total derived by replaying it. A bill a correction replaced is
/// shown struck through and left out of the totals.
class RegisterScreen extends StatelessWidget {
  const RegisterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final register = state.register;
    final c = state.currency;
    final theme = Theme.of(context);
    final bills = register.allNewestFirst;
    final today = formatDate(DateTime.now());

    return Scaffold(
      appBar: AppBar(title: const Text('Register')),
      body: bills.isEmpty
          ? const EmptyHint(
              icon: Icons.receipt_long_outlined,
              title: 'No bills yet',
              body: 'Finalised bills appear here. The day total and the '
                  'running total are added up from this list.',
            )
          : Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  color: theme.colorScheme.surfaceContainerHighest,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: StatLine(
                            label: 'Today ($today)',
                            value: formatMoney(register.totalForDay(today), c),
                            big: true),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: StatLine(
                            label: 'All recorded',
                            value: formatMoney(register.grandTotal, c)),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    itemCount: bills.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, i) =>
                        _BillTile(bill: bills[i], register: register),
                  ),
                ),
              ],
            ),
    );
  }
}

class _BillTile extends StatelessWidget {
  const _BillTile({required this.bill, required this.register});

  final FinalisedBill bill;
  final Register register;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = state.currency;
    final theme = Theme.of(context);
    final superseded = register.isSuperseded(bill.id);
    final lineCount = bill.lines.length;

    return ListTile(
      title: Row(
        children: [
          Text('Bill ${bill.billNo}',
              style: theme.textTheme.titleMedium?.copyWith(
                decoration:
                    superseded ? TextDecoration.lineThrough : TextDecoration.none,
              )),
          if (bill.isCorrection)
            const Padding(
              padding: EdgeInsets.only(left: 8),
              child: Icon(Icons.edit_note, size: 18),
            ),
        ],
      ),
      subtitle: Text(
        '${formatDayMonth(bill.at, now: DateTime.now())} ${formatTime(bill.at)}'
        ' · $lineCount ${lineCount == 1 ? "line" : "lines"}'
        '${bill.hasReturns ? " · has a return" : ""}'
        '${superseded ? " · replaced" : ""}'
        '${bill.note.isNotEmpty ? " · ${bill.note}" : ""}',
      ),
      trailing: Text(
        formatMoney(bill.total, c),
        style: theme.textTheme.titleMedium?.copyWith(
          color: superseded
              ? theme.colorScheme.onSurfaceVariant
              : AppTheme.amountInk(bill.total, theme.colorScheme),
          decoration:
              superseded ? TextDecoration.lineThrough : TextDecoration.none,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => ReceiptScreen(billId: bill.id)),
      ),
    );
  }
}
