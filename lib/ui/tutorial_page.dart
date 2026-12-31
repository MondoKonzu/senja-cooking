import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/providers.dart';
import '../data/settings_storage.dart';
import '../l10n/app_localizations.dart';

/// The welcome tutorial: a few pages, one per part of the app. Opens by
/// itself on the first launch ([showTutorialIfNew], from the home shell)
/// and from Settings → Guide. However it is closed, it counts as seen.
/// Update its pages when a feature they describe changes.
class TutorialPage extends ConsumerStatefulWidget {
  const TutorialPage({super.key});

  @override
  ConsumerState<TutorialPage> createState() => _TutorialPageState();
}

/// Opens [TutorialPage] unless it was already seen.
void showTutorialIfNew(BuildContext context, WidgetRef ref) {
  if (ref.read(settingsStorageProvider).getBool(tutorialSeenKey) == true) {
    return;
  }
  openTutorial(context);
}

Future<void> openTutorial(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute(
        fullscreenDialog: true, builder: (_) => const TutorialPage()));

class _TutorialPageState extends ConsumerState<TutorialPage> {
  final _pages = PageController();
  int _page = 0;

  @override
  void initState() {
    super.initState();
    // Seen as soon as it is open: closing the app halfway doesn't bring
    // it back.
    ref.read(settingsStorageProvider).setBool(tutorialSeenKey, true);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final pages = [
      (Icons.restaurant, l10n.tutorialWelcomeTitle, l10n.tutorialWelcomeBody),
      (Icons.menu_book, l10n.tutorialRecipesTitle, l10n.tutorialRecipesBody),
      (Icons.home, l10n.tutorialHomeTitle, l10n.tutorialHomeBody),
      (Icons.kitchen, l10n.tutorialCookTitle, l10n.tutorialCookBody),
      (Icons.shopping_basket, l10n.tutorialShoppingTitle,
          l10n.tutorialShoppingBody),
      (Icons.qr_code_2, l10n.tutorialShareTitle, l10n.tutorialShareBody),
    ];
    final last = _page == pages.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Padding(
                padding: const EdgeInsets.all(8),
                // Hidden on the last page, where "Start" closes it.
                child: Visibility(
                  visible: !last,
                  maintainSize: true,
                  maintainAnimation: true,
                  maintainState: true,
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(l10n.tutorialSkip),
                  ),
                ),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  for (final (icon, title, body) in pages)
                    _TutorialStep(icon: icon, title: title, body: body),
                ],
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < pages.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: i == _page ? 20 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _page
                          ? scheme.primary
                          : scheme.outlineVariant,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: last
                      ? () => Navigator.of(context).pop()
                      : () => _pages.nextPage(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOut),
                  child: Text(last ? l10n.tutorialStart : l10n.tutorialNext),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One page: a large icon, a title and a few lines.
class _TutorialStep extends StatelessWidget {
  const _TutorialStep(
      {required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 128,
              height: 128,
              decoration: BoxDecoration(
                  color: scheme.primaryContainer, shape: BoxShape.circle),
              child: Icon(icon, size: 64, color: scheme.onPrimaryContainer),
            ),
            const SizedBox(height: 32),
            Text(title,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall),
            const SizedBox(height: 12),
            Text(body,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge
                    ?.copyWith(color: scheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}
