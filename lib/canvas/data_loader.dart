import 'package:flutter/material.dart';
import 'package:memoria/database/database_service.dart';
import 'package:memoria/canvas/stroke_manager.dart';
import 'package:memoria/canvas/viewport_manager.dart';

class DataLoader {
  final StrokeManager strokeManager;
  final ViewportManager viewportManager;
  final VoidCallback onStateChanged;
  final Function(int) onStrokeCountChanged;

  DataLoader({
    required this.strokeManager,
    required this.viewportManager,
    required this.onStateChanged,
    required this.onStrokeCountChanged,
  });

  Future<void> loadAllStrokesFromDatabase() async {
    try {
      final loadedStrokes = await DatabaseService.loadAllStrokes();
      final count = await DatabaseService.getStrokeCount();
      
      strokeManager.setDatabaseStrokes(loadedStrokes);
      onStrokeCountChanged(count);
      
      // Set up image loading callbacks for any image strokes
      strokeManager.setupImageLoadingCallbacks(onStateChanged);
      
      onStateChanged();
    } catch (e) {
      print('Error loading strokes from database: $e');
    }
  }

  Future<void> loadVisibleStrokes(
    TransformationController transformationController,
    BuildContext context,
  ) async {
    // Only reload if we actually need to (viewport changed significantly)
    if (!viewportManager.needsDataReload(transformationController, context)) {
      return;
    }
    print('Loading visible strokes from database...');
    try {
      final currentViewport = viewportManager.getCurrentViewport(
        transformationController, 
        context
      );
      
      final loadedStrokes = await DatabaseService.loadVisibleStrokes(
        currentViewport.left, 
        currentViewport.top, 
        currentViewport.right, 
        currentViewport.bottom
      );
      
      strokeManager.setDatabaseStrokes(loadedStrokes);
      viewportManager.updateLoadedDataBounds(currentViewport);
      
      // Set up image loading callbacks for any image strokes
      strokeManager.setupImageLoadingCallbacks(onStateChanged);
      
      onStateChanged();
    } catch (e) {
      print('Error loading visible strokes: $e');
    }
  }

  Future<void> clearDatabase() async {
    try {
      await DatabaseService.clearAllStrokes();
      
      strokeManager.clearAll();
      onStrokeCountChanged(0);
      
      // Force reload from database on next viewport change
      viewportManager.forceReload();
      
      onStateChanged();
    } catch (e) {
      print('Error clearing database: $e');
    }
  }

  Future<void> syncLocalStrokes() async {
    await strokeManager.syncLocalStrokesToDatabase();
  }
}
