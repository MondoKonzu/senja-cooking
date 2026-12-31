import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:senja/domain/qr_frames.dart';

void main() {
  Uint8List payload(int length, [int seed = 1]) {
    final random = Random(seed);
    return Uint8List.fromList(
        [for (var i = 0; i < length; i++) random.nextInt(256)]);
  }

  /// Feeds [frames] until complete; returns how many were used.
  int collect(QrFrameCollector c, Iterable<Uint8List> frames) {
    var used = 0;
    for (final f in frames) {
      if (c.isComplete) break;
      expect(c.add(f), isTrue);
      used++;
    }
    return used;
  }

  test('every frame in order rebuilds the payload', () {
    final data = payload(5000);
    final c = QrFrameCollector();
    final used = collect(c, qrFrames(data, blockSize: 800).take(100));
    expect(c.isComplete, isTrue);
    expect(used, qrBlockCount(5000, blockSize: 800));
    expect(c.payload, data);
  });

  test('missed frames are made up by later ones', () {
    final data = payload(20000);
    final count = qrBlockCount(data.length);
    final random = Random(7);
    // A third of the frames are lost, the rest arrive shuffled, twice.
    final frames = qrFrames(data, messageId: 42)
        .take(count * 4)
        .where((_) => random.nextInt(3) != 0)
        .toList()
      ..shuffle(random);
    final c = QrFrameCollector();
    final used = collect(c, [...frames, ...frames]);
    expect(c.isComplete, isTrue);
    expect(c.payload, data);
    expect(used, lessThan(count + 10), reason: 'little overhead');
  });

  test('progress grows to 1', () {
    final data = payload(3000);
    final c = QrFrameCollector();
    expect(c.progress, 0);
    final frames = qrFrames(data, blockSize: 1000).iterator;
    frames.moveNext();
    c.add(frames.current);
    expect(c.progress, closeTo(1 / 3, 1e-9));
    c.add(frames.current); // the same again: nothing new
    expect(c.progress, closeTo(1 / 3, 1e-9));
    while (!c.isComplete) {
      frames.moveNext();
      c.add(frames.current);
    }
    expect(c.progress, 1);
  });

  test('frames of another message and other codes are refused', () {
    final c = QrFrameCollector();
    final [a] = qrFrames(payload(2000), messageId: 1).take(1).toList();
    final [b] = qrFrames(payload(2000, 2), messageId: 2).take(1).toList();
    expect(c.add(a), isTrue);
    expect(c.add(b), isFalse);
    expect(c.add(Uint8List.fromList([1, 2, 3])), isFalse);
    expect(c.messageId, 1);
    expect(isQrFrame(a), isTrue);
    expect(isQrFrame(Uint8List.fromList('RCEXP…'.codeUnits)), isFalse);
    expect(isQrFrame(a.sublist(0, a.length - 1)), isFalse,
        reason: 'cut short');
  });

  test('a damaged frame fails the checksum', () {
    final data = payload(1500);
    final frames = qrFrames(data, blockSize: 1000).take(2).toList();
    frames[1][30] ^= 0xff;
    final c = QrFrameCollector();
    collect(c, frames);
    expect(c.isComplete, isTrue);
    expect(() => c.payload, throwsFormatException);
  });

  test('tiny payloads and exact multiples of the block size', () {
    for (final length in [1, 800, 1600]) {
      final data = payload(length);
      final c = QrFrameCollector();
      collect(c, qrFrames(data).skip(5).take(50)); // repair frames only
      expect(c.payload, data, reason: '$length bytes');
    }
  });

  test('the block sets are the same on every device', () {
    expect(qrFrameBlocks(42, 3, 10), [3]);
    expect(qrFrameBlocks(42, 10, 10), qrFrameBlocks(42, 10, 10));
    expect(qrFrameBlocks(42, 10, 1), [0]);
    // Pinned: changing the generator breaks transfers between versions.
    expect(qrFrameBlocks(42, 10, 10), [1, 2, 6, 8, 9]);
  });

  test('scan time estimate', () {
    expect(qrScanTime(25 * 1024), lessThan(const Duration(seconds: 15)));
  });
}
