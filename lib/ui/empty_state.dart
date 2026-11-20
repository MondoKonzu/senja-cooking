import 'package:flutter/material.dart';

/// A centered message over a soft round icon, for empty lists.
class EmptyState extends StatelessWidget {
  const EmptyState(this.text,
      {super.key,
      this.icon = Icons.ramen_dining_outlined,
      this.hint,
      this.action});

  final String text;
  final IconData icon;
  final String? hint;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 40,
              backgroundColor: theme.colorScheme.secondaryContainer,
              child: Icon(icon,
                  size: 36, color: theme.colorScheme.onSecondaryContainer),
            ),
            const SizedBox(height: 20),
            Text(text,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge),
            if (hint != null) ...[
              const SizedBox(height: 6),
              Text(hint!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ],
            if (action != null) ...[const SizedBox(height: 8), action!],
          ],
        ),
      ),
    );
  }
}
