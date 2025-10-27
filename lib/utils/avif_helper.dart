import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter_avif/flutter_avif.dart';

class AvifHelper {
  /// Encode a ui.Image to AVIF format
  /// Uses flutter_avif's encodeAvif function
  static Future<Uint8List> encodeImageToAvif(ui.Image image) async {
    // Convert ui.Image to PNG first (as intermediate format)
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw Exception('Failed to convert image to PNG bytes');
    }

    final pngBytes = byteData.buffer.asUint8List();
    
    // Encode PNG to AVIF using flutter_avif
    final avifBytes = await encodeAvif(pngBytes);
    
    return avifBytes;
  }

  /// Encode image with PNG format (lossless fallback)
  static Future<Uint8List> encodeImageToPng(ui.Image image) async {
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      throw Exception('Failed to convert image to PNG bytes');
    }
    return byteData.buffer.asUint8List();
  }

  /// Decode image bytes (supports AVIF, PNG, JPEG, etc.) to ui.Image
  /// Uses flutter_avif's decodeAvif for AVIF files
  static Future<ui.Image?> decodeImageToUiImage(Uint8List imageBytes) async {
    try {
      // Check if it's AVIF format
      if (isAvifFormat(imageBytes)) {
        // Use flutter_avif's decodeAvif function
        final frames = await decodeAvif(imageBytes);
        
        if (frames.isEmpty) {
          return null;
        }
        
        // Get the first frame's image
        return frames.first.image;
      }
      
      // Fall back to standard Flutter codec for PNG/JPEG/etc
      final codec = await ui.instantiateImageCodec(imageBytes);
      final frame = await codec.getNextFrame();
      return frame.image;
    } catch (e) {
      print('Error decoding image: $e');
      return null;
    }
  }

  /// Check if bytes are AVIF format
  static bool isAvifFormat(Uint8List bytes) {
    if (bytes.length < 12) return false;
    
    // AVIF files start with specific signatures
    // Check for 'ftyp' box and AVIF brand codes
    if (bytes.length > 4) {
      final ftyp = String.fromCharCodes(bytes.sublist(4, 8));
      if (ftyp == 'ftyp') {
        // Check for avif/avis brand
        if (bytes.length > 11) {
          final brand = String.fromCharCodes(bytes.sublist(8, 12));
          return brand == 'avif' || brand == 'avis';
        }
      }
    }
    
    return false;
  }
}
