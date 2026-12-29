import 'package:flutter/material.dart';

import '../data/app_state.dart';
import '../domain/catalog.dart';
import '../domain/money.dart';
import '../domain/units.dart';
import 'app_scope.dart';
import 'widgets.dart';

/// The price list: add, edit and search SKUs. Each carries its own unit and
/// either a single rate or a set of quantity slabs.
class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key});

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final results = state.catalog.search(_query);

    return Scaffold(
      appBar: AppBar(title: const Text('Items')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: state.isDamaged
            ? null
            : () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const SkuEditorScreen())),
        icon: const Icon(Icons.add),
        label: const Text('New item'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(
                labelText: 'Search by name or local name',
                prefixIcon: Icon(Icons.search),
                helperText: ' ',
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: state.catalog.skus.isEmpty
                ? const EmptyHint(
                    icon: Icons.inventory_2_outlined,
                    title: 'No items yet',
                    body: 'Add each thing you sell with its unit and rate. '
                        'The examples on the website show the shape; start '
                        'with your fastest-moving items.',
                  )
                : results.isEmpty
                    ? EmptyHint(
                        icon: Icons.search_off,
                        title: 'No item matches',
                        body: 'Nothing reads like "$_query".',
                      )
                    : ListView.separated(
                        itemCount: results.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, i) {
                          final s = results[i];
                          return ListTile(
                            title: Text(s.name),
                            subtitle: Text(_subtitle(s, state.currency)),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (_) => SkuEditorScreen(editing: s)),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  String _subtitle(Sku s, Currency c) {
    final parts = <String>[
      if (s.localName.isNotEmpty) s.localName,
      s.unit.rateLabel,
    ];
    if (s.hasSlabs) {
      parts.add('${s.slabs.length} slabs from '
          '${formatMoney(s.slabs.first.ratePaise, c)}');
    } else {
      parts.add(formatMoney(s.slabs.first.ratePaise, c));
    }
    return parts.join(' · ');
  }
}

// ---------------------------------------------------------------- editor

class _SlabRow {
  _SlabRow({required this.key, this.fromMilli, this.ratePaise});
  final Key key;
  int? fromMilli; // null = base (0) for the first row
  int? ratePaise;
}

class SkuEditorScreen extends StatefulWidget {
  const SkuEditorScreen({this.editing, super.key});

  final Sku? editing;

  @override
  State<SkuEditorScreen> createState() => _SkuEditorScreenState();
}

class _SkuEditorScreenState extends State<SkuEditorScreen> {
  late final TextEditingController _name =
      TextEditingController(text: widget.editing?.name ?? '');
  late final TextEditingController _localName =
      TextEditingController(text: widget.editing?.localName ?? '');
  late Unit _unit = widget.editing?.unit ?? Unit.piece;
  int? _piecesPerBundle;
  int _rowSeq = 0;

  /// The base rate (row for quantity 0) and any extra slabs.
  late int? _baseRate = widget.editing?.slabs.first.ratePaise;
  late final List<_SlabRow> _extraSlabs = _initExtraSlabs();

  List<_SlabRow> _initExtraSlabs() {
    final rows = <_SlabRow>[];
    final slabs = widget.editing?.slabs;
    if (slabs != null) {
      for (final s in slabs.where((s) => s.minQtyMilli != 0)) {
        rows.add(_SlabRow(
            key: ValueKey('slab${_rowSeq++}'),
            fromMilli: s.minQtyMilli,
            ratePaise: s.ratePaise));
      }
    }
    return rows;
  }

  @override
  void initState() {
    super.initState();
    _piecesPerBundle = widget.editing?.piecesPerBundle;
  }

  @override
  void dispose() {
    _name.dispose();
    _localName.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final theme = Theme.of(context);
    final editing = widget.editing != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Edit item' : 'New item'),
        actions: [
          if (editing)
            IconButton(
              tooltip: 'Delete item',
              onPressed: () => _confirmDelete(context, state),
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
                labelText: 'Item name', helperText: ' '),
            onChanged: (_) => setState(() {}),
          ),
          TextField(
            controller: _localName,
            decoration: const InputDecoration(
              labelText: 'Local name (optional)',
              helperText: 'What staff say and search for',
            ),
          ),
          const SizedBox(height: 8),
          Text('Sold by', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          DropdownButtonFormField<Unit>(
            initialValue: _unit,
            decoration: const InputDecoration(helperText: ' '),
            items: const [
              DropdownMenuItem(value: Unit.piece, child: Text('Piece')),
              DropdownMenuItem(value: Unit.metre, child: Text('Metre')),
              DropdownMenuItem(value: Unit.kg, child: Text('Kilogram')),
              DropdownMenuItem(value: Unit.bundle, child: Text('Bundle')),
            ],
            onChanged: (u) => setState(() => _unit = u ?? _unit),
          ),
          if (_unit == Unit.bundle)
            _BundlePieces(
              initial: _piecesPerBundle,
              onChanged: (v) => _piecesPerBundle = v,
            ),
          const SizedBox(height: 8),
          Text('Rate (${_unit.rateLabel})', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          ParsedField(
            key: ValueKey('base-${_unit.code}'),
            label: 'Base rate',
            prefix: '${state.currency.symbol} ',
            initialText: _baseRate == null ? '' : minorToInputString(_baseRate!),
            parse: _parseRate,
            onChanged: (v) => setState(() => _baseRate = v),
          ),
          const SizedBox(height: 4),
          Text(
            'Bigger-quantity slabs (optional). From each quantity up, the '
            'whole line is billed at that slab\'s rate.',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          for (final row in _extraSlabs) _slabRow(state, row),
          OutlinedButton.icon(
            onPressed: () => setState(() => _extraSlabs.add(
                _SlabRow(key: ValueKey('slab${_rowSeq++}')))),
            icon: const Icon(Icons.add),
            label: const Text('Add a slab'),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _canSave(state) ? () => _save(context, state) : null,
            child: Text(editing ? 'Save changes' : 'Add item'),
          ),
        ],
      ),
    );
  }

  NumberParse _parseRate(String t) {
    final r = parsePaise(t);
    if (r.ok && r.value == 0) return const NumberParse.fail('A rate above zero.');
    return r;
  }

  Widget _slabRow(AppState state, _SlabRow row) {
    return Padding(
      key: row.key,
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ParsedField(
              key: ValueKey('from-${row.key}-${_unit.code}'),
              label: 'From qty (${_unit.abbrevMany})',
              initialText:
                  row.fromMilli == null ? '' : milliToInputString(row.fromMilli!),
              parse: (t) => parseQuantity(t, _unit),
              onChanged: (v) => setState(() => row.fromMilli = v),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: ParsedField(
              key: ValueKey('rate-${row.key}'),
              label: 'Rate',
              prefix: '${state.currency.symbol} ',
              initialText:
                  row.ratePaise == null ? '' : minorToInputString(row.ratePaise!),
              parse: _parseRate,
              onChanged: (v) => setState(() => row.ratePaise = v),
            ),
          ),
          IconButton(
            tooltip: 'Remove slab',
            onPressed: () => setState(() => _extraSlabs.remove(row)),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }

  bool _canSave(AppState state) {
    if (_name.text.trim().isEmpty) return false;
    if (_baseRate == null || _baseRate! <= 0) return false;
    for (final r in _extraSlabs) {
      if (r.fromMilli == null || r.fromMilli! <= 0) return false;
      if (r.ratePaise == null || r.ratePaise! <= 0) return false;
    }
    return true;
  }

  List<Slab>? _buildSlabs() {
    final slabs = <Slab>[Slab(minQtyMilli: 0, ratePaise: _baseRate!)];
    final seen = <int>{0};
    for (final r in _extraSlabs) {
      if (seen.contains(r.fromMilli!)) return null; // duplicate break
      seen.add(r.fromMilli!);
      slabs.add(Slab(minQtyMilli: r.fromMilli!, ratePaise: r.ratePaise!));
    }
    return slabs;
  }

  Future<void> _save(BuildContext context, AppState state) async {
    final slabs = _buildSlabs();
    if (slabs == null) {
      _toast(context, 'Two slabs start at the same quantity.');
      return;
    }
    final ppb = _unit == Unit.bundle ? _piecesPerBundle : null;
    final error = widget.editing == null
        ? state.addSku(
            name: _name.text,
            unit: _unit,
            slabs: slabs,
            localName: _localName.text,
            piecesPerBundle: ppb,
          )
        : state.updateSku(
            widget.editing!.id,
            name: _name.text,
            unit: _unit,
            slabs: slabs,
            localName: _localName.text,
            piecesPerBundle: ppb,
          );
    if (!context.mounted) return;
    if (error != null) {
      _toast(context, error);
      return;
    }
    Navigator.of(context).pop();
  }

  void _toast(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _confirmDelete(BuildContext context, AppState state) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this item?'),
        content: const Text(
            'It is removed from the price list. Bills already recorded keep '
            'their own copy of the price and are not changed.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      state.removeSku(widget.editing!.id);
      Navigator.of(context).pop();
    }
  }
}

class _BundlePieces extends StatefulWidget {
  const _BundlePieces({required this.initial, required this.onChanged});
  final int? initial;
  final void Function(int?) onChanged;

  @override
  State<_BundlePieces> createState() => _BundlePiecesState();
}

class _BundlePiecesState extends State<_BundlePieces> {
  @override
  Widget build(BuildContext context) {
    return ParsedField(
      label: 'Pieces per bundle (optional, shown only)',
      initialText: widget.initial == null ? '' : widget.initial.toString(),
      parse: (t) {
        final r = parseQuantity(t, Unit.piece);
        return r;
      },
      onChanged: (v) => widget.onChanged(v == null ? null : v ~/ 1000),
    );
  }
}
