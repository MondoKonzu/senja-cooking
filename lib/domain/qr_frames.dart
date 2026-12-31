import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart' show getCrc32;

/// Payload bytes in each frame of an animated QR code ([qrFrames]).
const qrFrameBytes = 800;

/// How long each frame of an animated QR code stays on screen.
const qrFrameInterval = Duration(milliseconds: 200);

/// The most bytes sent as an animated QR code (about 20–30 seconds of
/// scanning); past this the file is offered instead.
const qrMaxAnimatedBytes = 64 * 1024;

// Frame header: magic "SQ", version, message id (u32), payload length
// (u32), payload CRC32 (u32), block size (u16), frame index (u32), then
// one block. Big endian.
const _magic0 = 0x53, _magic1 = 0x51;
const _version = 1;
const _headerBytes = 21;

/// How many blocks (frames to send at the least) [length] bytes take.
int qrBlockCount(int length, {int blockSize = qrFrameBytes}) =>
    (length + blockSize - 1) ~/ blockSize;

/// About how long scanning [length] bytes as an animated QR code takes,
/// counting a few missed frames.
Duration qrScanTime(int length, {int blockSize = qrFrameBytes}) =>
    qrFrameInterval *
    ((qrBlockCount(length, blockSize: blockSize) * 1.3).ceil() + 2);

/// The frames of an animated QR code holding [payload], without end. A
/// fountain code: the first frames hold the blocks of the payload one by
/// one, the next ones each the XOR of a pseudorandom set of blocks, so the
/// receiver ([QrFrameCollector]) needs about as many frames as there are
/// blocks, whichever ones it catches, and never waits for a missed frame
/// to come round again. Frames of one call share [messageId] (random by
/// default), so codes from another transfer are told apart.
Iterable<Uint8List> qrFrames(Uint8List payload,
    {int blockSize = qrFrameBytes, int? messageId}) sync* {
  if (payload.isEmpty) throw ArgumentError.value(payload, 'payload', 'empty');
  if (blockSize < 1 || blockSize > 0xffff) {
    throw RangeError.range(blockSize, 1, 0xffff, 'blockSize');
  }
  final id = messageId ?? Random.secure().nextInt(1 << 32);
  final count = qrBlockCount(payload.length, blockSize: blockSize);
  final crc = getCrc32(payload);
  Uint8List block(int i) {
    final b = Uint8List(blockSize);
    final start = i * blockSize;
    b.setRange(0, min(blockSize, payload.length - start), payload, start);
    return b;
  }

  final blocks = [for (var i = 0; i < count; i++) block(i)];
  for (var index = 0;; index++) {
    final frame = Uint8List(_headerBytes + blockSize);
    final header = ByteData.sublistView(frame);
    frame[0] = _magic0;
    frame[1] = _magic1;
    frame[2] = _version;
    header.setUint32(3, id);
    header.setUint32(7, payload.length);
    header.setUint32(11, crc);
    header.setUint16(15, blockSize);
    header.setUint32(17, index);
    final data = Uint8List.sublistView(frame, _headerBytes);
    for (final i in qrFrameBlocks(id, index, count)) {
      _xorInto(data, blocks[i]);
    }
    yield frame;
  }
}

/// The blocks XORed together in frame [index] of message [id], out of
/// [count]: block [index] alone for the first [count] frames, then a
/// pseudorandom set (each block with a chance of one half, never none),
/// the same on every device.
List<int> qrFrameBlocks(int id, int index, int count) {
  if (index < count) return [index];
  final random = _XorShift32(id ^ _mix(index));
  final picked = [
    for (var i = 0; i < count; i++)
      if (random.next() & 0x10000 != 0) i,
  ];
  return picked.isEmpty ? [random.next() % count] : picked;
}

/// Whether [bytes] are a frame of an animated QR code.
bool isQrFrame(Uint8List bytes) => _Frame.read(bytes) != null;

/// Collects the frames of an animated QR code ([qrFrames]) in any order,
/// as the camera catches them, until the payload can be rebuilt.
class QrFrameCollector {
  _Frame? _first;

  /// Reduced frames by pivot: the lowest block in each, with no two
  /// sharing a pivot (Gaussian elimination over GF(2)).
  final _rows = <int, ({Uint32List blocks, Uint8List data})>{};

  /// Frame indexes already added: the camera reads each one many times.
  final _seen = <int>{};

  /// The message being collected, null before the first frame.
  int? get messageId => _first?.id;

  int get _count => _first == null
      ? 0
      : qrBlockCount(_first!.length, blockSize: _first!.blockSize);

  /// From 0 to 1: how much of the payload has arrived.
  double get progress => _first == null ? 0 : _rows.length / _count;

  bool get isComplete => _first != null && _rows.length == _count;

  /// Adds [bytes], a scanned code. Returns false, and changes nothing,
  /// when it is not a frame or belongs to another message than the first
  /// frame added; true otherwise, even when it brings nothing new.
  bool add(Uint8List bytes) {
    final frame = _Frame.read(bytes);
    if (frame == null) return false;
    final first = _first ??= frame;
    if (frame.id != first.id ||
        frame.length != first.length ||
        frame.crc != first.crc ||
        frame.blockSize != first.blockSize) {
      return false;
    }
    if (isComplete || !_seen.add(frame.index)) return true;
    final count = _count;
    final blocks = Uint32List((count + 31) >> 5);
    for (final i in qrFrameBlocks(frame.id, frame.index, count)) {
      blocks[i >> 5] |= 1 << (i & 31);
    }
    final data = Uint8List.fromList(frame.data);
    for (;;) {
      final pivot = _lowestBit(blocks);
      if (pivot == null) return true; // nothing new
      final row = _rows[pivot];
      if (row == null) {
        _rows[pivot] = (blocks: blocks, data: data);
        return true;
      }
      for (var w = 0; w < blocks.length; w++) {
        blocks[w] ^= row.blocks[w];
      }
      _xorInto(data, row.data);
    }
  }

  /// The payload, once [isComplete]. Throws a [FormatException] when it
  /// doesn't match the checksum the frames carry.
  Uint8List get payload {
    if (!isComplete) throw StateError('Frames missing');
    final first = _first!;
    final count = _count;
    // Back substitution: each row holds its pivot and higher blocks only.
    final solved = List<Uint8List?>.filled(count, null);
    for (var p = count - 1; p >= 0; p--) {
      final row = _rows[p]!;
      final data = Uint8List.fromList(row.data);
      for (var q = p + 1; q < count; q++) {
        if (row.blocks[q >> 5] & (1 << (q & 31)) != 0) {
          _xorInto(data, solved[q]!);
        }
      }
      solved[p] = data;
    }
    final out = Uint8List(first.length);
    for (var i = 0; i < count; i++) {
      final start = i * first.blockSize;
      out.setRange(
          start, min(start + first.blockSize, first.length), solved[i]!);
    }
    if (getCrc32(out) != first.crc) {
      throw const FormatException('Checksum mismatch');
    }
    return out;
  }
}

class _Frame {
  const _Frame(this.id, this.length, this.crc, this.blockSize, this.index,
      this.data);

  final int id, length, crc, blockSize, index;
  final Uint8List data;

  static _Frame? read(Uint8List bytes) {
    if (bytes.length <= _headerBytes ||
        bytes[0] != _magic0 ||
        bytes[1] != _magic1 ||
        bytes[2] != _version) {
      return null;
    }
    final header = ByteData.sublistView(bytes);
    final length = header.getUint32(7);
    final blockSize = header.getUint16(15);
    if (length == 0 ||
        blockSize == 0 ||
        bytes.length != _headerBytes + blockSize) {
      return null;
    }
    return _Frame(header.getUint32(3), length, header.getUint32(11),
        blockSize, header.getUint32(17), Uint8List.sublistView(bytes, 21));
  }
}

void _xorInto(Uint8List target, Uint8List other) {
  for (var i = 0; i < target.length; i++) {
    target[i] ^= other[i];
  }
}

int? _lowestBit(Uint32List bits) {
  for (var w = 0; w < bits.length; w++) {
    final word = bits[w];
    if (word == 0) continue;
    var b = 0;
    while (word & (1 << b) == 0) {
      b++;
    }
    return (w << 5) + b;
  }
  return null;
}

/// Spreads consecutive frame indexes over the seed space.
int _mix(int index) {
  var x = (index * 0x9e3779b1) & 0xffffffff;
  x ^= x >> 16;
  x = (x * 0x85ebca6b) & 0xffffffff;
  x ^= x >> 13;
  return x;
}

/// Marsaglia's xorshift32: the same numbers on every device and Dart
/// version, unlike [Random].
class _XorShift32 {
  _XorShift32(int seed) : _state = (seed & 0xffffffff) == 0 ? 1 : seed & 0xffffffff;

  int _state;

  int next() {
    var x = _state;
    x ^= (x << 13) & 0xffffffff;
    x ^= x >> 17;
    x ^= (x << 5) & 0xffffffff;
    return _state = x;
  }
}
