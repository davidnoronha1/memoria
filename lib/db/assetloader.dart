import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:memoria/db/database.dart';
import 'package:memoria/utils/bin.dart';

class AssetLoader {
  static final AssetLoader _instance = AssetLoader._internal();
  factory AssetLoader() => _instance;
  AssetLoader._internal();

  final Map<int, ui.Image> _imageCache = {};
  final Map<int, Uint8List> _dataCache = {};
  final Map<int, Future<ui.Image?>> _pendingImageLoads = {};
  
  // Cache size limit in bytes (10MB)
  static const int _maxCacheSize = 10 * 1024 * 1024;
  int _currentCacheSize = 0;

  Future<ui.Image?> loadImage(int assetId) async {
    // Check if already cached - return the SAME instance
    if (_imageCache.containsKey(assetId)) {
      return _imageCache[assetId];
    }

    // Check if already loading - await the SAME future to get the SAME image
    if (_pendingImageLoads.containsKey(assetId)) {
      return await _pendingImageLoads[assetId];
    }

    // Start loading and cache the future to prevent duplicate loads
    final loadFuture = _loadImageFromDatabase(assetId);
    _pendingImageLoads[assetId] = loadFuture;

    try {
      final image = await loadFuture;
      return image;
    } finally {
      // Remove from pending loads when done
      _pendingImageLoads.remove(assetId);
    }
  }

  Future<ui.Image?> _loadImageFromDatabase(int assetId) async {
    // Load from database
    final asset = await DatabaseContext.getAsset(assetId);
    if (asset == null) {
      return null;
    }

    final imageData = asset['DATA'] as Uint8List;
    final image = await BinaryUtils.imageFromBlob(imageData);
    
    if (image != null) {
      // Always cache the image so all ImageStrokes share the same instance
      _imageCache[assetId] = image;
      
      // Track cache size for data only (images are always cached for sharing)
      final dataSize = imageData.lengthInBytes;
      if (_currentCacheSize + dataSize <= _maxCacheSize) {
        _currentCacheSize += dataSize;
      }
    }

    return image;
  }

  Future<Uint8List?> loadAssetData(int assetId) async {
    // Check if already cached
    if (_dataCache.containsKey(assetId)) {
      return _dataCache[assetId];
    }

    // Load from database
    final asset = await DatabaseContext.getAsset(assetId);
    if (asset == null) {
      return null;
    }

    final data = asset['DATA'] as Uint8List;
    
    // Cache if not too large
    final dataSize = data.lengthInBytes;
    if (_currentCacheSize + dataSize <= _maxCacheSize) {
      _dataCache[assetId] = data;
      _currentCacheSize += dataSize;
    }

    return data;
  }

  void clearCache() {
    _imageCache.clear();
    _dataCache.clear();
    _pendingImageLoads.clear();
    _currentCacheSize = 0;
  }

  void removeFromCache(int assetId) {
    final image = _imageCache.remove(assetId);
    final data = _dataCache.remove(assetId);
    _pendingImageLoads.remove(assetId);
    
    if (image != null || data != null) {
      // Recalculate cache size (simplified approach)
      _currentCacheSize = 0;
      for (final cachedData in _dataCache.values) {
        _currentCacheSize += cachedData.lengthInBytes;
      }
    }
  }
}
