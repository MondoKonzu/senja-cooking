import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

/// Lets the user pick one option or "Any". Returns null when dismissed,
/// otherwise a record holding the choice (null for "Any").
Future<(T?,)?> pickOne<T>(BuildContext context, String title,
    List<(T, String)> options, T? current) {
  final l10n = AppLocalizations.of(context);
  return showModalBottomSheet<(T?,)>(
    context: context,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.7),
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(title,
                  style: Theme.of(context).textTheme.titleMedium),
            ),
            RadioGroup<(T?,)>(
              groupValue: (current,),
              onChanged: (v) => Navigator.of(context).pop(v),
              child: Column(children: [
                RadioListTile<(T?,)>(
                    value: (null,), title: Text(l10n.anyOption)),
                for (final (value, label) in options)
                  RadioListTile<(T?,)>(value: (value,), title: Text(label)),
              ]),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A chip that looks like a dropdown and is highlighted while active.
class MenuChip extends StatelessWidget {
  const MenuChip({
    super.key,
    required this.label,
    required this.active,
    required this.onPressed,
  });

  final String label;
  final bool active;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilterChip(
        label: Row(mainAxisSize: MainAxisSize.min, children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 180),
            child: Text(label, overflow: TextOverflow.ellipsis),
          ),
          const Icon(Icons.arrow_drop_down, size: 18),
        ]),
        selected: active,
        showCheckmark: false,
        onSelected: (_) => onPressed(),
      );
}
