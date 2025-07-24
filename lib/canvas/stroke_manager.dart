import 'package:flutter/material.dart';
import 'package:memoria/strokes/generic_stroke.dart';
import 'package:memoria/strokes/polyline_stroke.dart';
import 'package:memoria/strokes/image_stroke.dart';
import 'package:memoria/database/database_service.dart';

class StrokeManager {
  List<Stroke> _strokes = [];
  List<Stroke> _localStrokes = []; // Strokes created locally since last DB sync
  
  // Get all strokes (database + local)
  List<Stroke> get allStrokes => [..._strokes, ..._localStrokes];
  
  // Get database strokes
  List<Stroke> get databaseStrokes => _strokes;
  
  // Get local strokes
  List<Stroke> get localStrokes => _localStrokes;

  // Add a stroke to local list
  void addLocalStroke(Stroke stroke) {
    _localStrokes.add(stroke);
  }

  // Remove a stroke from local list
  void removeLocalStroke(Stroke stroke) {
    _localStrokes.remove(stroke);
  }

  // Move stroke from local to database list
  void moveStrokeToDatabase(Stroke stroke) {
    _localStrokes.remove(stroke);
    _strokes.add(stroke);
  }

  // Set database strokes
  void setDatabaseStrokes(List<Stroke> strokes) {
    _strokes = strokes;
  }

  // Clear all strokes
  void clearAll() {
    _strokes.clear();
    _localStrokes.clear();
  }
  
  // Set all strokes (useful for image manipulation updates)
  void setAllStrokes(List<Stroke> allStrokes) {
    // Split back into database and local strokes
    // This is a simplified approach - in reality you'd want to track origins
    _strokes.clear();
    _localStrokes.clear();
    _localStrokes.addAll(allStrokes);
  }

  // Helper method to separate strokes after erasing
  void separateStrokesAfterErasing(List<Stroke> resultStrokes) {
    // This is a simplified approach - in a more complex implementation,
    // you might want to track which strokes were originally from DB vs local
    // For now, we'll consider all remaining strokes as local changes
    _localStrokes = resultStrokes.where((stroke) => !_strokes.contains(stroke)).toList();
    _strokes = resultStrokes.where((stroke) => _strokes.contains(stroke)).toList();
  }

  // Sync any remaining local strokes to database
  Future<int> syncLocalStrokesToDatabase() async {
    if (_localStrokes.isEmpty) return 0;
    
    final strokesToSync = List<Stroke>.from(_localStrokes);
    int syncedCount = 0;
    
    for (final stroke in strokesToSync) {
      try {
        if (stroke is PolylineStroke) {
          await DatabaseService.savePolylineStroke(stroke);
        } else if (stroke is ImageStroke) {
          await DatabaseService.saveImageStroke(stroke);
        }
        
        // Move from local to database strokes
        moveStrokeToDatabase(stroke);
        syncedCount++;
      } catch (e) {
        print('Error syncing stroke to database: $e');
      }
    }
    
    return syncedCount;
  }

  // Save a single stroke to database
  Future<bool> saveStrokeToDatabase(Stroke stroke) async {
    try {
      if (stroke is PolylineStroke) {
        await DatabaseService.savePolylineStroke(stroke);
        return true;
      } else if (stroke is ImageStroke) {
        await DatabaseService.saveImageStroke(stroke);
        return true;
      }
    } catch (e) {
      print('Error saving stroke to database: $e');
    }
    return false;
  }

  // Update stroke in the database after modifications
  Future<void> updateStrokeInDatabase(Stroke stroke) async {
    try {
      if (stroke is PolylineStroke) {
        await DatabaseService.savePolylineStroke(stroke);
      } else if (stroke is ImageStroke) {
        await DatabaseService.saveImageStroke(stroke);
      }
    } catch (e) {
      print('Error updating stroke in database: $e');
    }
  }

  // Setup image loading callbacks for all image strokes
  void setupImageLoadingCallbacks(VoidCallback onImageLoaded) {
    // Set up callbacks for database-loaded strokes
    for (final stroke in _strokes) {
      if (stroke is ImageStroke) {
        stroke.setOnImageLoadedCallback(onImageLoaded);
        // Ensure image loading starts
        stroke.ensureImageLoaded();
      }
    }
    
    // Set up callbacks for local strokes
    for (final stroke in _localStrokes) {
      if (stroke is ImageStroke) {
        stroke.setOnImageLoadedCallback(onImageLoaded);
        // Ensure image loading starts
        stroke.ensureImageLoaded();
      }
    }
  }

  // Update database after erase operation
  Future<void> updateDatabaseAfterErase() async {
    try {
      // Clear the database and re-save all current strokes
      await DatabaseService.clearAllStrokes();
      
      // Save all remaining strokes (both database and local)
      final allRemainingStrokes = [..._strokes, ..._localStrokes];
      for (final stroke in allRemainingStrokes) {
        if (stroke is PolylineStroke) {
          await DatabaseService.savePolylineStroke(stroke);
        } else if (stroke is ImageStroke) {
          await DatabaseService.saveImageStroke(stroke);
        }
      }
      
      // Update state - all strokes are now saved to database
      _strokes = allRemainingStrokes;
      _localStrokes.clear();
    } catch (e) {
      print('Error updating database after erase: $e');
      rethrow;
    }
  }

  // Write local state to the database
  Future<void> writeLocalStateToDatabase() async {
    try {
      for (final stroke in _localStrokes) {
        if (stroke is PolylineStroke) {
          await DatabaseService.savePolylineStroke(stroke);
        } else if (stroke is ImageStroke) {
          await DatabaseService.saveImageStroke(stroke);
        }
      }
      _strokes.addAll(_localStrokes);
      _localStrokes.clear();
    } catch (e) {
      print('Error writing local state to database: $e');
    }
  }

  // Load strokes from the database
  Future<void> loadStrokesFromDatabase() async {
    try {
      final strokes = await DatabaseService.getAllStrokes();
      setDatabaseStrokes(strokes);
    } catch (e) {
      print('Error loading strokes from database: $e');
    }
  }

  // Update local state after erase
  void updateLocalStateAfterErase() {
    // Logic to update local state after erase
    // This could involve removing erased strokes from _localStrokes
    _localStrokes = _localStrokes.where((stroke) => !stroke.isErased).toList();
  }
}
