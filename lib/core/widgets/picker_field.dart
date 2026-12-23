import 'package:flutter/material.dart';

class PickerField extends StatelessWidget {
  const PickerField({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.helper,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? helper;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: '$label: $value',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: label,
              helperText: helper,
              prefixIcon: Icon(icon),
            ),
            child: Text(value, style: theme.textTheme.bodyLarge),
          ),
        ),
      ),
    );
  }
}
