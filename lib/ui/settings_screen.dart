import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/app_state.dart';
import '../domain/export.dart';
import '../domain/money.dart';
import 'app_scope.dart';

/// Currency and shop name, a CSV backup of the register, deleting all data,
/// and a plain statement of what the app does not do.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Shop', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          _ShopNameField(state: state),
          const SizedBox(height: 12),
          Text('Currency', style: theme.textTheme.bodyMedium),
          const SizedBox(height: 6),
          SegmentedButton<Currency>(
            segments: const [
              ButtonSegment(value: Currency.inr, label: Text('₹ INR')),
              ButtonSegment(value: Currency.php, label: Text('₱ PHP')),
            ],
            selected: {state.currency},
            onSelectionChanged: state.isDamaged
                ? null
                : (s) => state.setCurrency(s.first),
          ),
          const SizedBox(height: 8),
          Text(
            'One shop, one currency. Rates and bills already recorded keep '
            'their numbers; only the symbol changes.',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const Divider(height: 36),
          Text('Backup', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(
            'There is no cloud backup and no sync. The data is only on this '
            'device. Export the register now and then and keep the copy '
            'somewhere safe.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: state.register.bills.isEmpty
                ? null
                : () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => _ExportScreen(state: state))),
            icon: const Icon(Icons.description_outlined),
            label: const Text('Export the register (CSV)'),
          ),
          const Divider(height: 36),
          Text('Danger', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _confirmDelete(context, state),
            style: OutlinedButton.styleFrom(
                foregroundColor: theme.colorScheme.error),
            icon: const Icon(Icons.delete_forever_outlined),
            label: const Text('Delete everything on this device'),
          ),
          const Divider(height: 36),
          Text('What this app does not do', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          const _NotList(items: [
            'No account, no cloud, no sync, and no network calls at all. The '
                'data never leaves this device, and two devices cannot share a '
                'book.',
            'It is not an accounting or GST package. The receipt is a plain '
                'working layout, not a prescribed tax invoice, and the app '
                'adds no tax.',
            'It does not weigh or measure. It bills what you weigh or measure '
                'on your own instruments; keeping those verified is the '
                '"Weights & measures" tab\'s reminder, not a certificate.',
            'It does not decide that anything is legal or compliant. It shows '
                'the rule and the dates; you read the verdict.',
            'Statutory figures can change. Check the reverification intervals '
                'and any penalty against the current rules before you rely on '
                'them.',
          ]),
          const SizedBox(height: 16),
          Text(
            'Part of Open MSME — open-source tools for micro and small '
            'businesses in India and the Philippines. MIT licensed.',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, AppState state) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete everything?'),
        content: const Text(
            'This erases the price list, the whole register and the '
            'instruments on this device. There is no copy elsewhere unless you '
            'exported one. This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete everything')),
        ],
      ),
    );
    if (ok == true) await state.deleteEverything();
  }
}

class _ShopNameField extends StatefulWidget {
  const _ShopNameField({required this.state});
  final AppState state;

  @override
  State<_ShopNameField> createState() => _ShopNameFieldState();
}

class _ShopNameFieldState extends State<_ShopNameField> {
  late final TextEditingController _c =
      TextEditingController(text: widget.state.shopName);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _c,
      textCapitalization: TextCapitalization.words,
      decoration: const InputDecoration(
          labelText: 'Shop name (shown on receipts)', helperText: ' '),
      onChanged: widget.state.isDamaged ? null : widget.state.setShopName,
    );
  }
}

class _NotList extends StatelessWidget {
  const _NotList({required this.items});
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('•  ', style: theme.textTheme.bodyMedium),
                Expanded(
                    child: Text(item,
                        style: theme.textTheme.bodyMedium?.copyWith(height: 1.35))),
              ],
            ),
          ),
      ],
    );
  }
}

class _ExportScreen extends StatelessWidget {
  const _ExportScreen({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final csv = exportRegisterCsv(state.register, state.currency);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Register CSV')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Every bill line, oldest first. "active = no" marks a bill a '
            'correction replaced, so the numbers add up to the same total the '
            'app shows. Copy it and paste into a spreadsheet or a message to '
            'yourself.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: csv));
              ScaffoldMessenger.of(context)
                ..clearSnackBars()
                ..showSnackBar(const SnackBar(content: Text('CSV copied.')));
            },
            icon: const Icon(Icons.copy),
            label: const Text('Copy all'),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
            ),
            child: SelectionArea(
              child: Text(csv,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
            ),
          ),
        ],
      ),
    );
  }
}
