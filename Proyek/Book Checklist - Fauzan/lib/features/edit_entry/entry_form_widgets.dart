import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Small building blocks of the add/edit entry form.

Widget entrySectionLabel(BuildContext context, String text) => Text(
  text.toUpperCase(),
  style: Theme.of(context).textTheme.labelMedium?.copyWith(
    letterSpacing: 1.1,
    fontWeight: FontWeight.w800,
    color: Theme.of(context).colorScheme.onSurfaceVariant,
  ),
);

Widget entryTextField(
  TextEditingController controller,
  String label, {
  bool required = false,
  int maxLines = 1,
  TextInputType? keyboardType,
  TextCapitalization textCapitalization = TextCapitalization.none,
  List<TextInputFormatter>? inputFormatters,
  String? Function(String?)? validator,
  ValueChanged<String>? onChanged,
}) => TextFormField(
  controller: controller,
  maxLines: maxLines,
  keyboardType: keyboardType,
  textCapitalization: textCapitalization,
  inputFormatters: inputFormatters,
  onChanged: onChanged,
  validator:
      validator ??
      (required
          ? (value) => value == null || value.trim().isEmpty
                ? 'Please enter a title'
                : null
          : null),
  decoration: InputDecoration(
    labelText: label,
    suffixText: required ? '*' : null,
    alignLabelWithHint: maxLines > 1,
  ),
);

Widget entryDateButton(
  String label,
  DateTime? date,
  VoidCallback onPressed, {
  VoidCallback? onClear,
}) => Row(
  children: [
    Expanded(
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.calendar_month_rounded, size: 18),
        label: Text(
          date == null
              ? label
              : '$label · ${date.day}/${date.month}/${date.year}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ),
    if (date != null && onClear != null) ...[
      const SizedBox(width: 4),
      IconButton(
        visualDensity: VisualDensity.compact,
        tooltip: 'Clear $label date',
        onPressed: onClear,
        icon: const Icon(Icons.close_rounded, size: 18),
      ),
    ],
  ],
);
