import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import '../domain/season.dart';
import '../domain/units.dart';
import '../l10n/app_localizations.dart';

/// "320", "0,5" (it) or "0.5" (en): at most two decimals, no trailing zeros.
String formatQuantity(BuildContext context, double quantity) =>
    NumberFormat('0.##', Localizations.localeOf(context).toString())
        .format(quantity);

/// Accepts both "," and "." as decimal separator. Null when empty or invalid.
double? parseQuantity(String text) =>
    double.tryParse(text.trim().replaceAll(',', '.'));

/// Singular label, as in the unit picker; [plural] after quantities above 1.
String unitLabel(AppLocalizations l10n, Unit unit, {bool plural = false}) =>
    plural ? l10n.unitNamePlural(unit.code) : l10n.unitName(unit.code);

/// "320 g", "2 cloves", "4", or "to taste" when there is no quantity.
String formatAmount(BuildContext context, double? quantity, Unit? unit) {
  final l10n = AppLocalizations.of(context);
  if (quantity == null) return l10n.toTaste;
  final q = formatQuantity(context, quantity);
  return unit == null
      ? q
      : '$q ${unitLabel(l10n, unit, plural: quantity > 1)}';
}

String seasonLabel(AppLocalizations l10n, Season season) => switch (season) {
      Season.spring => l10n.seasonSpring,
      Season.summer => l10n.seasonSummer,
      Season.autumn => l10n.seasonAutumn,
      Season.winter => l10n.seasonWinter,
    };

/// "Summer", "Spring, Summer", or "All year" when all four are set.
String seasonsLabel(AppLocalizations l10n, Set<Season> seasons) =>
    seasons.length == Season.values.length
        ? l10n.allYear
        : [for (final s in Season.values) if (seasons.contains(s)) seasonLabel(l10n, s)]
            .join(', ');
