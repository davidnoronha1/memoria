import 'dart:typed_data';
import 'package:memoria/db/database.dart';

class AssetLoader {
  static final Map<int, Uint8List> _dataCache = {};
  
  // Cache size limit in bytes (10MB)
  static const int _maxCacheSize = 10 * 1024 * 1024;
  static int _currentCacheSize = 0;

  static Future<Uint8List?> loadAssetData(int assetId) async {
    // Check if already cached
    if (_dataCache.containsKey(assetId)) {
      return _dataCache[assetId];
    }

    // Load from database
    final asset = await DatabaseContext.getAsset(aid: assetId);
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

  static void clearCache() {
    _dataCache.clear();
    _currentCacheSize = 0;
  }

  static Future<bool> verifyAssetId(int id, String expectedType) async {
    try {

      // Load asset from database
      final asset = await DatabaseContext.getAsset(aid: id);
      if (asset == null) {
        return false;
      }

      // Check if TYPE matches
      final assetType = asset['TYPE'] as String?;
      return assetType == expectedType;
    } catch (e) {
      return false;
    }
  }

  static void removeFromCache(int assetId) {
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
