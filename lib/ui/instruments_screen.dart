import 'package:flutter/material.dart';

import '../data/app_state.dart';
import '../domain/dates.dart';
import '../domain/instruments.dart';
import 'app_scope.dart';
import 'theme.dart';
import 'widgets.dart';

/// The shop's weights and measures and when each is next due for
/// reverification. Shows the rule and the date; it never calls an instrument
/// compliant or legal — the shopkeeper reads the verdict.
class InstrumentsScreen extends StatelessWidget {
  const InstrumentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final now = DateTime.now();
    final list = state.instruments.byUrgency(now);

    return Scaffold(
      appBar: AppBar(title: const Text('Weights & measures')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: state.isDamaged
            ? null
            : () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const InstrumentEditorScreen())),
        icon: const Icon(Icons.add),
        label: const Text('Add instrument'),
      ),
      body: list.isEmpty
          ? const EmptyHint(
              icon: Icons.straighten_outlined,
              title: 'No instruments listed',
              body:
                  'Add each scale, balance, weight, measure or tape you weigh '
                  'and measure on. The tool reminds you before each is due for '
                  'reverification under Legal Metrology rule 27(2).',
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 90),
              itemCount: list.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                if (i == list.length) return const _RuleNote();
                return _InstrumentCard(instrument: list[i], now: now);
              },
            ),
    );
  }
}

class _InstrumentCard extends StatelessWidget {
  const _InstrumentCard({required this.instrument, required this.now});

  final Instrument instrument;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = instrument.statusAt(now);
    final days = instrument.daysUntilDue(now);
    final (color, statusText) = switch (status) {
      ReverificationStatus.overdue => (
          AppTheme.alertInk,
          'Overdue by ${-days} ${-days == 1 ? "day" : "days"}'
        ),
      ReverificationStatus.dueSoon => (
          const Color(0xFFB45309),
          'Due in $days ${days == 1 ? "day" : "days"}'
        ),
      ReverificationStatus.ok => (
          AppTheme.okInk,
          'Due in $days days'
        ),
    };

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => InstrumentEditorScreen(editing: instrument))),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                      child: Text(instrument.name,
                          style: theme.textTheme.titleMedium)),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(statusText,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(instrument.kind.label,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 4),
              Text('Reverification due: ${formatDayMonthYear(instrument.nextDue)}',
                  style: theme.textTheme.bodyLarge),
              Text(
                'Last verified ${formatDayMonthYear(instrument.lastVerified)} · '
                'interval ${instrument.intervalMonths} months'
                '${instrument.intervalVerified ? "" : " (check current rules)"}',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              if (instrument.certificateNo.isNotEmpty)
                Text('Certificate ${instrument.certificateNo}',
                    style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

class _RuleNote extends StatelessWidget {
  const _RuleNote();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Where the intervals come from',
              style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          Text(
            '$reverificationRule: 24 months for weights, capacity and length '
            'measures, tapes, beam scales, counter machines and fuel '
            'dispensers; 60 months for storage tanks; 12 months for every '
            'other weight or measure. Electronic scales and weighbridges are '
            'not named in the 24-month list, so this tool reads them as 12 '
            'months and marks that "(check current rules)". An instrument must '
            'also be reverified after repair or reinstallation. These are a '
            'reminder, not a certificate — confirm each date against your own '
            'certificate and the current rules.',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant, height: 1.4),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- editor

class InstrumentEditorScreen extends StatefulWidget {
  const InstrumentEditorScreen({this.editing, super.key});

  final Instrument? editing;

  @override
  State<InstrumentEditorScreen> createState() => _InstrumentEditorScreenState();
}

class _InstrumentEditorScreenState extends State<InstrumentEditorScreen> {
  late final TextEditingController _name =
      TextEditingController(text: widget.editing?.name ?? '');
  late final TextEditingController _cert =
      TextEditingController(text: widget.editing?.certificateNo ?? '');
  late InstrumentKind _kind = widget.editing?.kind ?? InstrumentKind.counterMachine;
  // "Today" is read at the moment the editor opens, not when the app started.
  late DateTime _lastVerified = widget.editing?.lastVerified ?? DateTime.now();
  late DateTime? _nextDueOverride = widget.editing?.nextDueOverride;
  late final int? _intervalOverride = widget.editing?.intervalMonthsOverride;

  @override
  void dispose() {
    _name.dispose();
    _cert.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final theme = Theme.of(context);
    final editing = widget.editing != null;
    final preview = Instrument(
      id: 'preview',
      name: _name.text.trim().isEmpty ? 'instrument' : _name.text.trim(),
      kind: _kind,
      lastVerified: _lastVerified,
      intervalMonthsOverride: _intervalOverride,
      nextDueOverride: _nextDueOverride,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Edit instrument' : 'Add instrument'),
        actions: [
          if (editing)
            IconButton(
              tooltip: 'Delete',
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
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
                labelText: 'Name (e.g. Front counter balance)',
                helperText: ' '),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<InstrumentKind>(
            initialValue: _kind,
            decoration: const InputDecoration(labelText: 'Type', helperText: ' '),
            items: [
              for (final k in InstrumentKind.values)
                DropdownMenuItem(value: k, child: Text(k.label)),
            ],
            onChanged: (k) => setState(() => _kind = k ?? _kind),
          ),
          Text(
            _kind.intervalVerified
                ? 'Rule interval: ${_kind.defaultIntervalMonths} months'
                : 'This tool reads ${_kind.defaultIntervalMonths} months — not '
                    'named in the rule; check current rules',
            style: theme.textTheme.bodySmall?.copyWith(
                color: _kind.intervalVerified
                    ? theme.colorScheme.onSurfaceVariant
                    : AppTheme.alertInk),
          ),
          const SizedBox(height: 16),
          _DateTile(
            label: 'Last verified / stamped',
            value: _lastVerified,
            onPick: (d) => setState(() => _lastVerified = d),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _cert,
            decoration: const InputDecoration(
                labelText: 'Certificate number (optional)', helperText: ' '),
          ),
          const SizedBox(height: 8),
          _OverrideSection(
            nextDueOverride: _nextDueOverride,
            onNextDue: (d) => setState(() => _nextDueOverride = d),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Reverification due',
                    style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onPrimaryContainer)),
                Text(formatDayMonthYear(preview.nextDue),
                    style: theme.textTheme.titleLarge?.copyWith(
                        color: theme.colorScheme.onPrimaryContainer)),
                Text(
                  _nextDueOverride != null
                      ? 'From the date you entered.'
                      : 'Last verified + ${preview.intervalMonths} months'
                          '${preview.intervalVerified ? "" : " (check current rules)"}.',
                  style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onPrimaryContainer),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _name.text.trim().isEmpty
                ? null
                : () => _save(context, state),
            child: Text(editing ? 'Save changes' : 'Add instrument'),
          ),
        ],
      ),
    );
  }

  Future<void> _save(BuildContext context, AppState state) async {
    final error = widget.editing == null
        ? state.addInstrument(
            name: _name.text,
            kind: _kind,
            lastVerified: _lastVerified,
            intervalMonthsOverride: _intervalOverride,
            nextDueOverride: _nextDueOverride,
            certificateNo: _cert.text,
          )
        : state.updateInstrument(
            widget.editing!.id,
            name: _name.text,
            kind: _kind,
            lastVerified: _lastVerified,
            intervalMonthsOverride: _intervalOverride,
            nextDueOverride: _nextDueOverride,
            certificateNo: _cert.text,
          );
    if (!context.mounted) return;
    if (error != null) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    Navigator.of(context).pop();
  }

  Future<void> _confirmDelete(BuildContext context, AppState state) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove this instrument?'),
        content: const Text('It is removed from the reminder list.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Remove')),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      state.removeInstrument(widget.editing!.id);
      Navigator.of(context).pop();
    }
  }
}

class _DateTile extends StatelessWidget {
  const _DateTile(
      {required this.label, required this.value, required this.onPick});

  final String label;
  final DateTime value;
  final void Function(DateTime) onPick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return OutlinedButton(
      onPressed: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: value,
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
        );
        if (picked != null) onPick(picked);
      },
      style: OutlinedButton.styleFrom(alignment: Alignment.centerLeft),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          Text(formatDayMonthYear(value), style: theme.textTheme.titleMedium),
        ],
      ),
    );
  }
}

class _OverrideSection extends StatelessWidget {
  const _OverrideSection({
    required this.nextDueOverride,
    required this.onNextDue,
  });

  final DateTime? nextDueOverride;
  final void Function(DateTime?) onNextDue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: 8),
      title: const Text('Override the interval or due date'),
      subtitle: Text(
          'Use the date on your certificate if it differs from the rule.',
          style: theme.textTheme.bodySmall),
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(nextDueOverride == null
              ? 'Due date: computed from the rule'
              : 'Due date (from certificate): ${formatDayMonthYear(nextDueOverride!)}'),
          trailing: nextDueOverride == null
              ? TextButton(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: DateTime.now(),
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) onNextDue(picked);
                  },
                  child: const Text('Set'),
                )
              : TextButton(
                  onPressed: () => onNextDue(null),
                  child: const Text('Clear'),
                ),
        ),
      ],
    );
  }
}
