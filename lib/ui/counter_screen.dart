import 'package:flutter/material.dart';

import '../data/app_state.dart';
import '../domain/bill.dart';
import '../domain/catalog.dart';
import '../domain/money.dart';
import '../domain/units.dart';
import 'app_scope.dart';
import 'receipt_screen.dart';
import 'theme.dart';
import 'widgets.dart';

/// The counter: build a bill of mixed-unit lines, then finalise it into the
/// register.
class CounterScreen extends StatelessWidget {
  const CounterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final bill = state.draft;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Counter'),
        actions: [
          if (!bill.isEmpty)
            TextButton(
              onPressed: () => _confirmClear(context, state),
              child: const Text('Clear'),
            ),
        ],
      ),
      body: Column(
        children: [
          if (state.correctingBillNo != null)
            Material(
              color: theme.colorScheme.tertiaryContainer,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Correcting bill no. ${state.correctingBillNo}. '
                        'Finalising adds a new bill that replaces it; the '
                        'original stays in the register.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onTertiaryContainer),
                      ),
                    ),
                    TextButton(
                        onPressed: () => _confirmClear(context, state),
                        child: const Text('Cancel')),
                  ],
                ),
              ),
            ),
          Expanded(
            child: state.catalog.skus.isEmpty
                ? const EmptyHint(
                    icon: Icons.inventory_2_outlined,
                    title: 'The price list is empty',
                    body:
                        'Add your items in the Items tab first — each with its '
                        'unit (piece, metre, kg or bundle) and rate. Then bill '
                        'them here.',
                  )
                : bill.isEmpty
                    ? _emptyBill(context, state)
                    : _billView(context, state, bill),
          ),
        ],
      ),
    );
  }

  Widget _emptyBill(BuildContext context, AppState state) => Column(
        children: [
          const Expanded(
            child: EmptyHint(
              icon: Icons.point_of_sale_outlined,
              title: 'No bill started',
              body: 'Tap "Add item" to put the first line on the bill. Each '
                  'item is billed in its own unit.',
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: FilledButton.icon(
                onPressed: () => _addItem(context, state),
                icon: const Icon(Icons.add),
                label: const Text('Add item'),
              ),
            ),
          ),
        ],
      );

  Widget _billView(BuildContext context, AppState state, Bill bill) {
    final c = state.currency;
    return Column(
      children: [
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            itemCount: bill.lines.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) =>
                _LineCard(line: bill.lines[i], currency: c, state: state),
          ),
        ),
        _Totals(bill: bill, currency: c),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _addItem(context, state),
                    icon: const Icon(Icons.add),
                    label: const Text('Add item'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: () => _finalise(context, state),
                    icon: const Icon(Icons.check_circle_outline),
                    label: Text('Finalise · ${formatMoney(bill.total, c)}'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _addItem(BuildContext context, AppState state) async {
    final sku = await Navigator.of(context).push<Sku>(
      MaterialPageRoute(builder: (_) => const _SkuPickerScreen()),
    );
    if (sku == null || !context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => LineEditorScreen(sku: sku)),
    );
  }

  Future<void> _confirmClear(BuildContext context, AppState state) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear this bill?'),
        content: const Text('The lines you have added will be removed. The '
            'bill has not been finalised, so nothing is recorded.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Clear')),
        ],
      ),
    );
    if (ok == true) state.clearDraft();
  }

  Future<void> _finalise(BuildContext context, AppState state) async {
    final result = await showDialog<_FinaliseChoice>(
      context: context,
      builder: (context) => const _FinaliseDialog(),
    );
    if (result == null || !context.mounted) return;
    final bill = state.finaliseBill(note: result.note);
    if (bill == null || !context.mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text('Bill no. ${bill.billNo} recorded.'),
        action: SnackBarAction(
          label: 'Receipt',
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => ReceiptScreen(billId: bill.id))),
        ),
      ));
  }
}

class _LineCard extends StatelessWidget {
  const _LineCard(
      {required this.line, required this.currency, required this.state});

  final BillLine line;
  final Currency currency;
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isReturn = line.kind == LineKind.salesReturn;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (isReturn)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: _Tag(text: 'RETURN', color: AppTheme.returnInk),
                        ),
                      Expanded(
                          child: Text(line.name,
                              style: theme.textTheme.titleMedium)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${formatQuantity(line.qtyMilli, line.unit)} × '
                    '${formatMoney(line.ratePaise, currency)} ${line.unit.rateLabel}',
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  if (line.slabApplied)
                    Text(
                      'Whole quantity at the ${formatQuantity(line.appliedSlabMinMilli, line.unit)}+ slab rate',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.primary),
                    ),
                  if (line.cutChargePaise > 0)
                    Text('+ cutting ${formatMoney(line.cutChargePaise, currency)}',
                        style: theme.textTheme.bodySmall),
                  if (line.roundsToZero)
                    Text('Rounds to ${formatMoney(0, currency)} — too small to charge',
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: AppTheme.alertInk)),
                  if (line.note.isNotEmpty)
                    Text(line.note, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatMoney(line.lineTotal, currency),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: AppTheme.amountInk(line.lineTotal, theme.colorScheme),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                IconButton(
                  tooltip: 'Remove line',
                  onPressed: () => state.removeLine(line.id),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals({required this.bill, required this.currency});

  final Bill bill;
  final Currency currency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        border: Border(top: BorderSide(color: theme.colorScheme.outlineVariant)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _totalRow(theme, 'Goods', formatMoney(bill.saleGoods, currency)),
          if (bill.cutCharges > 0)
            _totalRow(theme, 'Cutting', formatMoney(bill.cutCharges, currency)),
          if (bill.hasReturns)
            _totalRow(theme, 'Returns',
                '-${formatMoney(bill.returnGoods, currency)}'),
          const Divider(height: 16),
          _totalRow(
            theme,
            'Total',
            formatMoney(bill.total, currency),
            big: true,
          ),
        ],
      ),
    );
  }

  Widget _totalRow(ThemeData theme, String label, String value,
      {bool big = false}) {
    final style = (big ? theme.textTheme.titleLarge : theme.textTheme.bodyLarge)
        ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style),
          Flexible(
            child: Text(value,
                textAlign: TextAlign.right,
                style: style?.copyWith(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(text,
          style: const TextStyle(
              color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }
}

// --------------------------------------------------------------- picker

class _SkuPickerScreen extends StatefulWidget {
  const _SkuPickerScreen();

  @override
  State<_SkuPickerScreen> createState() => _SkuPickerScreenState();
}

class _SkuPickerScreenState extends State<_SkuPickerScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final results = state.catalog.search(_query);
    return Scaffold(
      appBar: AppBar(title: const Text('Pick an item')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Search by name or local name',
                prefixIcon: Icon(Icons.search),
                helperText: ' ',
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: results.isEmpty
                ? EmptyHint(
                    icon: Icons.search_off,
                    title: 'No item matches',
                    body: _query.isEmpty
                        ? 'Add items in the Items tab.'
                        : 'Nothing in the list reads like "$_query". Check the '
                            'spelling or add it in the Items tab.',
                  )
                : ListView.separated(
                    itemCount: results.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final s = results[i];
                      return ListTile(
                        title: Text(s.name),
                        subtitle: Text(
                          [
                            if (s.localName.isNotEmpty) s.localName,
                            s.hasSlabs
                                ? 'slab rates, ${s.unit.rateLabel}'
                                : '${formatMoney(s.slabs.first.ratePaise, state.currency)} ${s.unit.rateLabel}',
                          ].join(' · '),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).pop(s),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------- line editor

class LineEditorScreen extends StatefulWidget {
  const LineEditorScreen({required this.sku, super.key});

  final Sku sku;

  @override
  State<LineEditorScreen> createState() => _LineEditorScreenState();
}

class _LineEditorScreenState extends State<LineEditorScreen> {
  int? _qty;
  int? _cut = 0;
  LineKind _kind = LineKind.sale;
  final TextEditingController _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final sku = widget.sku;
    final c = state.currency;
    final theme = Theme.of(context);

    BillLine? preview;
    if (_qty != null && _qty! > 0) {
      preview = BillLine.fromSku(
        id: 'preview',
        sku: sku,
        qtyMilli: _qty!,
        kind: _kind,
        cutChargePaise: _kind == LineKind.sale ? (_cut ?? 0) : 0,
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(sku.name)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Sold ${sku.unit.rateLabel}', style: theme.textTheme.bodyLarge),
          if (sku.unit == Unit.bundle && sku.piecesPerBundle != null)
            Text('1 bundle = ${sku.piecesPerBundle} pieces (shown only; not converted)',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 16),
          SegmentedButton<LineKind>(
            segments: const [
              ButtonSegment(value: LineKind.sale, label: Text('Sale')),
              ButtonSegment(
                  value: LineKind.salesReturn, label: Text('Return')),
            ],
            selected: {_kind},
            onSelectionChanged: (s) => setState(() => _kind = s.first),
          ),
          const SizedBox(height: 16),
          ParsedField(
            label: 'Quantity (${sku.unit.abbrevMany})',
            hint: sku.unit.fractional ? 'e.g. 2.25' : 'e.g. 5',
            autofocus: true,
            parse: (t) => parseQuantity(t, sku.unit),
            onChanged: (v) => setState(() => _qty = v),
          ),
          if (_kind == LineKind.sale) ...[
            ParsedField(
              label: 'Cutting / labour charge (optional)',
              prefix: '${c.symbol} ',
              parse: parsePaise,
              onChanged: (v) => setState(() => _cut = v ?? 0),
            ),
          ],
          TextField(
            controller: _note,
            decoration: const InputDecoration(
                labelText: 'Note (optional)', helperText: ' '),
          ),
          const SizedBox(height: 12),
          if (preview != null) _LinePreview(line: preview, currency: c),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: preview == null
                ? null
                : () {
                    state.addLine(
                      sku: sku,
                      qtyMilli: _qty!,
                      kind: _kind,
                      cutChargePaise: _kind == LineKind.sale ? (_cut ?? 0) : 0,
                      note: _note.text.trim(),
                    );
                    Navigator.of(context).pop();
                  },
            child: const Text('Add to bill'),
          ),
        ],
      ),
    );
  }
}

class _LinePreview extends StatelessWidget {
  const _LinePreview({required this.line, required this.currency});

  final BillLine line;
  final Currency currency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${formatQuantity(line.qtyMilli, line.unit)} × '
            '${formatMoney(line.ratePaise, currency)} ${line.unit.rateLabel}',
            style: theme.textTheme.bodyLarge
                ?.copyWith(color: theme.colorScheme.onPrimaryContainer),
          ),
          if (line.slabApplied)
            Text(
                'The whole quantity is at the ${formatQuantity(line.appliedSlabMinMilli, line.unit)}+ slab rate.',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onPrimaryContainer)),
          const SizedBox(height: 6),
          StatLine(
            label: 'Line total',
            value: formatMoney(line.lineTotal, currency),
            big: true,
            valueColor: theme.colorScheme.onPrimaryContainer,
          ),
          if (line.roundsToZero)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'This quantity is too small to come to even ${formatMoney(1, currency)} at this rate.',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: AppTheme.alertInk),
              ),
            ),
        ],
      ),
    );
  }
}

class _FinaliseChoice {
  const _FinaliseChoice(this.note);
  final String note;
}

class _FinaliseDialog extends StatefulWidget {
  const _FinaliseDialog();

  @override
  State<_FinaliseDialog> createState() => _FinaliseDialogState();
}

class _FinaliseDialogState extends State<_FinaliseDialog> {
  final TextEditingController _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Finalise this bill?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
              'The bill gets a number and goes into the register. A recorded '
              'bill is not edited or deleted — to correct it later, make a new '
              'bill from the register.'),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            decoration: const InputDecoration(
                labelText: 'Customer / note (optional)', helperText: ' '),
          ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Not yet')),
        FilledButton(
          onPressed: () =>
              Navigator.pop(context, _FinaliseChoice(_note.text.trim())),
          child: const Text('Finalise'),
        ),
      ],
    );
  }
}
