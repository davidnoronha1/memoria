import 'dart:typed_data';
import 'package:memoria/db/database.dart';

class AssetLoader {
  static final AssetLoader _instance = AssetLoader._internal();
  factory AssetLoader() => _instance;
  AssetLoader._internal();

  final Map<int, Uint8List> _dataCache = {};
  
  // Cache size limit in bytes (10MB)
  static const int _maxCacheSize = 10 * 1024 * 1024;
  int _currentCacheSize = 0;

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
    _dataCache.clear();
    _currentCacheSize = 0;
  }

  void removeFromCache(int assetId) {
    final data = _dataCache.remove(assetId);
    
    if (data != null) {
      // Recalculate cache size (simplified approach)
      _currentCacheSize = 0;
      for (final cachedData in _dataCache.values) {
        _currentCacheSize += cachedData.lengthInBytes;
      }
    }
  }
}
