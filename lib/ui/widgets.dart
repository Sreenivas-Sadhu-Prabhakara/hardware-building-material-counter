import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/money.dart';

/// A text field that reads a number as it is typed, shows the parser's own
/// message inline when it cannot, and reports the parsed value (null while it
/// is empty or invalid) so a parent can enable or block a button.
///
/// The same parser drives both the live read and the pre-fill: whatever text
/// is put in [initialText] must come from the formatter that matches [parse],
/// so an edited figure always reads back.
class ParsedField extends StatefulWidget {
  const ParsedField({
    required this.label,
    required this.parse,
    required this.onChanged,
    this.initialText = '',
    this.hint,
    this.prefix,
    this.suffix,
    this.autofocus = false,
    super.key,
  });

  final String label;
  final String? hint;
  final String? prefix;
  final String? suffix;
  final String initialText;
  final bool autofocus;
  final NumberParse Function(String) parse;
  final void Function(int? value) onChanged;

  @override
  State<ParsedField> createState() => _ParsedFieldState();
}

class _ParsedFieldState extends State<ParsedField> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialText);
  String? _error;

  @override
  void initState() {
    super.initState();
    // Report the pre-filled value up on first build.
    WidgetsBinding.instance.addPostFrameCallback((_) => _handle(_controller.text));
  }

  void _handle(String text) {
    if (text.trim().isEmpty) {
      setState(() => _error = null);
      widget.onChanged(null);
      return;
    }
    final result = widget.parse(text);
    setState(() => _error = result.error);
    widget.onChanged(result.ok ? result.value : null);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      autofocus: widget.autofocus,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
      ],
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: widget.hint,
        helperText: ' ',
        errorText: _error,
        prefixText: widget.prefix,
        suffixText: widget.suffix,
      ),
      onChanged: _handle,
    );
  }
}

/// A labelled value, label above the value, so nothing is cut mid-digit on a
/// narrow phone.
class StatLine extends StatelessWidget {
  const StatLine({
    required this.label,
    required this.value,
    this.valueColor,
    this.big = false,
    super.key,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 2),
        Text(
          value,
          style: (big ? theme.textTheme.headlineMedium : theme.textTheme.titleMedium)
              ?.copyWith(
            color: valueColor,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// An empty-state message in the middle of a screen.
class EmptyHint extends StatelessWidget {
  const EmptyHint({required this.icon, required this.title, required this.body, super.key});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 52, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: 14),
            Text(title,
                textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(body,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}
