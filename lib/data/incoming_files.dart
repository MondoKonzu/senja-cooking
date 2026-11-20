import 'dart:async';
import 'dart:developer';
import 'dart:io';

import 'package:flutter/services.dart';

/// Recipe files opened with this app ("Open with") or shared to it from
/// another app, as delivered by `MainActivity.kt`. Android only; elsewhere
/// the stream stays empty. The file the app was launched with comes first.
Stream<Uint8List> incomingFiles() {
  if (!Platform.isAndroid) return const Stream.empty();
  const channel = MethodChannel('senja/incoming_files');
  final controller = StreamController<Uint8List>();
  channel.setMethodCallHandler((call) async {
    if (call.method == 'onFile' && call.arguments is Uint8List) {
      controller.add(call.arguments as Uint8List);
    }
  });
  channel.invokeMethod<Uint8List>('takeInitialFile').then(
    (bytes) {
      if (bytes != null) controller.add(bytes);
    },
    onError: (Object e) => log('No initial file', error: e),
  );
  return controller.stream;
}
