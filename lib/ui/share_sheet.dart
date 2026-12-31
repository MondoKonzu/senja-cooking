import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

/// The two ways anything is shared in the app, and only these: a file, for
/// a phone with Senja anywhere, or a QR code, for one right here.
enum ShareWay { file, qr }

/// Asks how to share, with the same sheet everywhere: [title] and
/// [subtitle] say what is shared, [fileHint] what the file holds.
Future<ShareWay?> pickShareWay(BuildContext context,
    {required String title, String? subtitle, required String fileHint}) {
  final l10n = AppLocalizations.of(context);
  return showModalBottomSheet<ShareWay>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          title: Text(title, style: Theme.of(context).textTheme.titleMedium),
          subtitle: subtitle == null ? null : Text(subtitle),
        ),
        for (final (way, icon, label, hint) in [
          (ShareWay.file, Icons.description_outlined, l10n.shareAsFile,
              fileHint),
          (ShareWay.qr, Icons.qr_code_2, l10n.shareAsQr, l10n.shareAsQrHint),
        ])
          ListTile(
            leading: Icon(icon),
            title: Text(label),
            subtitle: Text(hint),
            onTap: () => Navigator.of(context).pop(way),
          ),
      ]),
    ),
  );
}
