import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_zxing/scanner.dart';

import '../data/recipe_file.dart';
import '../domain/qr.dart';
import '../domain/qr_frames.dart';
import '../domain/shopping_markdown.dart';
import '../l10n/app_localizations.dart';
import 'import_file.dart';
import 'shopping/add_to_shopping_list.dart';

/// What a QR code holds: its [text], and its raw [bytes] for binary
/// payloads (a recipe, [RecipeFile.encode]). For an animated code, the
/// whole payload put back together.
typedef ScannedQr = ({String text, Uint8List bytes});

/// Opens the camera and returns the first QR code read, or the payload of
/// an animated one ([qrFrames]) once all of it has arrived; null when the
/// user closes the scanner. Scanning runs on the device (zxing-cpp),
/// without network or Google services. Tests override this.
typedef ScanQr = Future<ScannedQr?> Function(BuildContext context);

final scanQrProvider = Provider<ScanQr>(
  (ref) => (context) => Navigator.of(context).push<ScannedQr>(
      MaterialPageRoute(
          fullscreenDialog: true, builder: (_) => const _QrScanPage())),
);

/// Scans a Senja QR code and imports what it holds: recipes (a recipe
/// file) through [importFile], which opens a single one, or a shopping
/// list through [importShoppingList]. Says so when the code holds
/// neither.
Future<void> scanQrCode(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final code = await ref.read(scanQrProvider)(context);
  if (code == null || !context.mounted) return;
  final RecipeFile file;
  try {
    file = RecipeFile.decode(code.bytes);
  } on FormatException {
    final list = parseShoppingMarkdown(code.text);
    if (list == null) {
      messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(l10n.scanQrUnknown)));
      return;
    }
    return importShoppingList(context, ref, list);
  }
  await importFile(context, ref, file);
}

/// Shows a QR code for another phone to scan, black on white in either
/// theme so cameras read it: [text] ([shoppingQrPayload]) or binary
/// [bytes] (a recipe file), with [hint] under it. Up to [qrMaxBytes] it is
/// one code, past that an animated one ([qrFrames]); callers keep the
/// payload within [qrMaxAnimatedBytes]. [withPhotos] gives the payload
/// with photos (reduced covers) for an "Include photos" switch, turned on
/// unless that payload is too large.
Future<void> showQrCode(BuildContext context, String title,
        {String? text,
        Uint8List? bytes,
        required String hint,
        Future<Uint8List> Function()? withPhotos}) =>
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => _QrPage(
          title: title,
          text: text,
          bytes: bytes,
          hint: hint,
          withPhotos: withPhotos),
    ));

class _QrPage extends StatefulWidget {
  const _QrPage(
      {required this.title,
      this.text,
      this.bytes,
      required this.hint,
      this.withPhotos})
      : assert((text == null) != (bytes == null));

  final String title;
  final String? text;
  final Uint8List? bytes;
  final String hint;
  final Future<Uint8List> Function()? withPhotos;

  @override
  State<_QrPage> createState() => _QrPageState();
}

class _QrPageState extends State<_QrPage> {
  late bool _photos = widget.withPhotos != null;
  Uint8List? _photoPayload;
  bool _photosTooLarge = false;

  @override
  void initState() {
    super.initState();
    widget.withPhotos?.call().then((bytes) {
      if (!mounted) return;
      setState(() {
        if (bytes.length > qrMaxAnimatedBytes) {
          _photosTooLarge = true;
          _photos = false;
        } else {
          _photoPayload = bytes;
        }
      });
    }, onError: (Object _) {
      if (mounted) {
        setState(() {
          _photosTooLarge = true;
          _photos = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final side = MediaQuery.sizeOf(context).shortestSide - 48;
    final width = side.clamp(160.0, 480.0) - 32;
    final text = widget.text;
    final bytes = _photos ? _photoPayload : widget.bytes;
    final payload = bytes ?? (_photos ? null : utf8.encode(text!));
    final Widget code;
    Duration? scanTime;
    if (payload == null) {
      code = SizedBox.square(
          dimension: width,
          child: const Center(child: CircularProgressIndicator()));
    } else if (fitsInQr(payload)) {
      const writer = BarcodeWriter(BarcodeFormat.qrCode,
          errorCorrection: ErrorCorrection.medium);
      code = bytes == null
          ? BarcodeView(text!,
              writer: writer, width: width, semanticLabel: l10n.shareAsQr)
          : BarcodeView.bytes(bytes,
              writer: writer, width: width, semanticLabel: l10n.shareAsQr);
    } else {
      scanTime = qrScanTime(payload.length);
      code = _AnimatedQr(payload,
          key: ObjectKey(payload), width: width, label: l10n.shareAsQr);
    }
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(padding: const EdgeInsets.all(16), child: code),
              ),
              const SizedBox(height: 24),
              if (scanTime != null) ...[
                Text(
                    l10n.qrAnimatedHint(
                        (scanTime.inMilliseconds / 1000).ceil()),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium),
                const SizedBox(height: 12),
              ],
              Text(widget.hint,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge),
              if (widget.withPhotos != null) ...[
                const SizedBox(height: 16),
                SwitchListTile(
                  value: _photos,
                  title: Text(l10n.qrIncludePhotos),
                  subtitle: Text(_photosTooLarge
                      ? l10n.qrPhotosTooLarge
                      : l10n.qrIncludePhotosHint),
                  onChanged: _photosTooLarge
                      ? null
                      : (on) => setState(() => _photos = on),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// The frames of [payload] ([qrFrames]), one every [qrFrameInterval],
/// without end.
class _AnimatedQr extends StatefulWidget {
  const _AnimatedQr(this.payload,
      {super.key, required this.width, required this.label});

  final Uint8List payload;
  final double width;
  final String label;

  @override
  State<_AnimatedQr> createState() => _AnimatedQrState();
}

class _AnimatedQrState extends State<_AnimatedQr> {
  late final Iterator<Uint8List> _frames =
      qrFrames(widget.payload).iterator..moveNext();
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(
        qrFrameInterval, (_) => setState(() => _frames.moveNext()));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  // BarcodeView keeps the last frame on screen while it encodes the next.
  // Low error correction: the fountain code makes up for missed frames,
  // and smaller codes read faster.
  @override
  Widget build(BuildContext context) => BarcodeView.bytes(_frames.current,
      writer: const BarcodeWriter(BarcodeFormat.qrCode,
          errorCorrection: ErrorCorrection.low),
      width: widget.width,
      semanticLabel: widget.label);
}

/// The camera, reading every frame: a plain QR code closes it at once,
/// the frames of an animated one fill a progress bar until the payload is
/// complete.
class _QrScanPage extends StatefulWidget {
  const _QrScanPage();

  @override
  State<_QrScanPage> createState() => _QrScanPageState();
}

class _QrScanPageState extends State<_QrScanPage> {
  final _controller = ScannerController(
      formats: const {BarcodeFormat.qrCode},
      detection: DetectionMode.continuous);
  var _frames = QrFrameCollector();
  bool _done = false;
  bool _failed = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finish(ScannedQr code) {
    _done = true;
    Navigator.of(context).pop(code);
  }

  void _onDetect(BarcodeCapture capture) {
    if (_done) return;
    final before = _frames.progress;
    for (final barcode in capture.barcodes) {
      final bytes = barcode.bytes;
      if (!isQrFrame(bytes)) {
        if (_frames.messageId == null) {
          return _finish((text: barcode.text, bytes: bytes));
        }
        continue;
      }
      if (!_frames.add(bytes)) {
        // Another transfer started on the other phone: follow it.
        _frames = QrFrameCollector()..add(bytes);
      }
      if (!_frames.isComplete) continue;
      try {
        final payload = _frames.payload;
        return _finish(
            (text: utf8.decode(payload, allowMalformed: true), bytes: payload));
      } on FormatException {
        _frames = QrFrameCollector();
        setState(() => _failed = true);
        return;
      }
    }
    if (_frames.progress != before) setState(() => _failed = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final receiving = _frames.messageId != null;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(l10n.scanQr),
      ),
      body: Stack(fit: StackFit.expand, children: [
        BarcodeScanner(
          controller: _controller,
          onDetect: _onDetect,
          texts: Localizations.localeOf(context).languageCode == 'it'
              ? _ScannerTextsIt()
              : null,
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 24,
          child: SafeArea(
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(
                      _failed
                          ? l10n.qrTransferFailed
                          : receiving
                              ? l10n.qrReceiving(
                                  (_frames.progress * 100).floor())
                              : l10n.scanQrHint,
                      textAlign: TextAlign.center),
                  if (receiving) ...[
                    const SizedBox(height: 12),
                    LinearProgressIndicator(value: _frames.progress),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// The scanner's texts in Italian (flutter_zxing has no Italian). Only the
/// ones a plain QR scanner shows; the rest stay in English.
class _ScannerTextsIt extends ScannerLocalizationsEn {
  _ScannerTextsIt() : super('it');

  @override
  String get close => 'Chiudi lo scanner';
  @override
  String get torchOn => 'Accendi la torcia';
  @override
  String get torchOff => 'Spegni la torcia';
  @override
  String get switchCamera => 'Cambia fotocamera';
  @override
  String get pickImage => 'Leggi un codice da una foto';
  @override
  String get zoom => 'Zoom';
  @override
  String get autoZoom => 'Auto';
  @override
  String get autoZoomOn => 'Attiva lo zoom automatico';
  @override
  String get autoZoomOff => 'Disattiva lo zoom automatico';
  @override
  String get starting => 'Avvio della fotocamera…';
  @override
  String get permissionTitle => 'Accesso alla fotocamera disattivato';
  @override
  String get permissionMessage =>
      'Attiva l\'accesso alla fotocamera per questa app nelle Impostazioni '
      'per scansionare i codici.';
  @override
  String get unavailableTitle => 'La fotocamera non è disponibile';
  @override
  String get unavailableMessage =>
      'Un\'altra app potrebbe usarla, oppure il dispositivo non ne ha una.';
  @override
  String get inUseMessage =>
      'Un\'altra app sta usando la fotocamera. Chiudila e riprova.';
  @override
  String get unsupportedMessage =>
      'L\'accesso alla fotocamera non è disponibile qui.';
  @override
  String get photoFallback => 'Puoi comunque leggere un codice da una foto.';
  @override
  String get openSettings => 'Apri Impostazioni';
  @override
  String get tryAgain => 'Riprova';
  @override
  String get choosePhoto => 'Scegli una foto';
  @override
  String get noCodeInPhoto => 'Nessun codice in questa foto';
  @override
  String get backToCamera => 'Torna alla fotocamera';
}
