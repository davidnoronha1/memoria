// binary_utils.dart
import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:vector_math/vector_math_64.dart';
import 'package:memoria/utils/avif_helper.dart';

/// Utilities for serialising / deserialising common Flutter objects
/// to / from raw binary blobs (`Uint8List`).
///
/// Only the six required helpers are provided.
class BinaryUtils {
  BinaryUtils._();

  /* ---------- Matrix4 ---------- */

  /// 128-byte blob.
  static Uint8List matrixToBlob(Matrix4 m) => m.storage.buffer.asUint8List();

  /// Recreates a [Matrix4] from a 128-byte blob.
  static Matrix4 matrixFromBlob(Uint8List blob) {
    if (blob.lengthInBytes != 128) {
      throw ArgumentError('Expected 128 bytes for a Matrix4');
    }
    return Matrix4.fromList(Float64List.view(blob.buffer));
  }

  /* ---------- ui.Image ---------- */

  /// Encodes image to AVIF bytes (falls back to PNG on error)
  /// AVIF provides excellent compression for images
  static Future<Uint8List> imageToBlob(ui.Image img) async {
    try {
      // Try to encode as AVIF for better compression
      return await AvifHelper.encodeImageToAvif(img);
    } catch (e) {
      print('AVIF encoding failed, falling back to PNG: $e');
      // Fallback to PNG if AVIF encoding fails
      return await AvifHelper.encodeImageToPng(img);
    }
  }

  /// Decodes image bytes (AVIF, PNG, JPEG, etc.) back into a [ui.Image].
  /// Uses AVIF helper which supports AVIF format through flutter_avif
  static Future<ui.Image?> imageFromBlob(Uint8List blob) =>
      AvifHelper.decodeImageToUiImage(blob);

  /* ---------- ui.Rect ---------- */

  /// 32-byte blob.
  static Uint8List rectToBlob(ui.Rect r) {
    final doubles = Float64List(4)
      ..[0] = r.left
      ..[1] = r.top
      ..[2] = r.right
      ..[3] = r.bottom;
    return doubles.buffer.asUint8List();
  }

  /// Recreates a [ui.Rect] from a 32-byte blob.
  static ui.Rect rectFromBlob(Uint8List blob) {
    if (blob.lengthInBytes != 32) {
      throw ArgumentError('Expected 32 bytes for a Rect');
    }
    final d = Float64List.view(blob.buffer);
    return ui.Rect.fromLTRB(d[0], d[1], d[2], d[3]);
  }

  /* ---------- List<ui.Offset> ---------- */

  /// Serialises a `List<ui.Offset>` into a blob.
  /// Layout: [count (4 bytes)] [x0, y0, x1, y1, ...] as Float32 values.
  static Uint8List offsetsToBlob(List<ui.Offset> offsets) {
    final byteData = ByteData(4 + offsets.length * 8);
    byteData.setUint32(0, offsets.length, Endian.little);
    var offset = 4;
    for (final o in offsets) {
      byteData.setFloat32(offset, o.dx, Endian.little);
      offset += 4;
      byteData.setFloat32(offset, o.dy, Endian.little);
      offset += 4;
    }
    return byteData.buffer.asUint8List();
  }

  static ui.Rect rectFromData(Map<String, dynamic> d) {
    return ui.Rect.fromLTWH(
      d['BOUNDING_BOX_LEFT'],
      d['BOUNDING_BOX_TOP'],
      d['BOUNDING_BOX_WIDTH'],
      d['BOUNDING_BOX_HEIGHT'],
    );
  }

  static void printMapTypes(Map data, {int indent = 0}) {
    final String indentStr = '  ' * indent;

    data.forEach((key, value) {
      if (value is List) {
        print(
          '$indentStr$key: List<${_getListType(value)}> (${value.length} items)',
        );
      } else if (value is Map) {
        print('$indentStr$key: Map');
        printMapTypes(value, indent: indent + 1);
      } else {
        print('$indentStr$key: ${value.runtimeType}');
      }
    });
  }

  static String _getListType(List list) {
    if (list.isEmpty) return 'dynamic';
    return list.first.runtimeType.toString();
  }

  /// Recreates a `List<ui.Offset>` from a blob produced by [offsetsToBlob].
  static List<ui.Offset> offsetsFromBlob(Uint8List blob) {
    final byteData = ByteData.sublistView(blob);
    final count = byteData.getUint32(0, Endian.little);
    final offsets = <ui.Offset>[];
    var offset = 4;
    for (var i = 0; i < count; i++) {
      final dx = byteData.getFloat32(offset, Endian.little);
      offset += 4;
      final dy = byteData.getFloat32(offset, Endian.little);
      offset += 4;
      offsets.add(ui.Offset(dx, dy));
    }
    return offsets;
  }

  static Float32List blobTof32List(Uint8List blob) {
    return blob.buffer.asFloat32List(4);
  }

  static Uint8List f32ListToBlob(Float32List list) {
    final blob = Uint8List(4 + list.length * 4);
    final byteData = ByteData.sublistView(blob);
    byteData.setUint32(0, list.length, Endian.little);

    // Copy all float bytes directly into the blob
    final floatBytes = list.buffer.asUint8List(
      list.offsetInBytes,
      list.lengthInBytes,
    );
    blob.setRange(4, 4 + floatBytes.length, floatBytes);

    return blob;
  }
}
