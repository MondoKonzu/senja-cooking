import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:senja/domain/qr.dart';

void main() {
  test('QR payloads have a size limit in bytes', () {
    expect(fitsInQr(List.filled(qrMaxBytes, 0)), isTrue);
    expect(fitsInQr(List.filled(qrMaxBytes + 1, 0)), isFalse);
    expect(fitsInQr(utf8.encode('à' * (qrMaxBytes ~/ 2 + 1))), isFalse,
        reason: 'text is counted in UTF-8 bytes');
  });
}
