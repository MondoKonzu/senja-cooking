import 'package:flutter/material.dart';

/// A large title above a group of list items.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
        child: Text(text, style: Theme.of(context).textTheme.titleLarge),
      );
}
