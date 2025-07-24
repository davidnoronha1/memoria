import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:path/path.dart';
import 'package:memoria/database/models.dart';
import 'package:memoria/strokes/polyline_stroke.dart';
import 'package:memoria/strokes/image_stroke.dart';
import 'package:memoria/strokes/generic_stroke.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class DatabaseService {
  static Database? _database;
  static const String _dbName = 'memoria_strokes.db';
  static int? _workspaceCreationTime;

  static Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  static Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), _dbName);
    // var databaseFactory = databaseFactoryFfi; // Use FFI for better performance
    var ret = await databaseFactoryFfi.openDatabase(
      path
    );
    await _createTables(ret);
    return ret;
  }

  static Future<void> _createTables(Database db) async {

    assert(() {
      db.execute('DROP TABLE IF EXISTS strokes');
      db.execute('DROP TABLE IF EXISTS polylines');
      db.execute('DROP TABLE IF EXISTS images');
      db.execute('DROP TABLE IF EXISTS workspace');
      return true;
    }());

    // Create workspace table first
    await db.execute('''
      CREATE TABLE IF NOT EXISTS workspace (
        workspaceId INTEGER PRIMARY KEY AUTOINCREMENT,
        createdTimestamp INTEGER NOT NULL,
        name TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS strokes (
        strokeId INTEGER PRIMARY KEY AUTOINCREMENT,
        x0 REAL NOT NULL,
        y0 REAL NOT NULL,
        x1 REAL NOT NULL,
        y1 REAL NOT NULL,
        type TEXT NOT NULL,
        specificId INTEGER NOT NULL,
        timestampOffset INTEGER NOT NULL DEFAULT 0,
        transformation_matrix BLOB
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS polylines (
        polylineId INTEGER PRIMARY KEY AUTOINCREMENT,
        points BLOB NOT NULL,
        color INTEGER NOT NULL,
        strokeWidth REAL NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS images (
        imageId INTEGER PRIMARY KEY AUTOINCREMENT,
        width REAL NOT NULL,
        height REAL NOT NULL,
        imageData BLOB NOT NULL
      )
    ''');

    // Initialize workspace if it doesn't exist
    await _initializeWorkspace(db);
  }

  // Initialize workspace with current timestamp if it doesn't exist
  static Future<void> _initializeWorkspace(Database db) async {
    final workspaceMaps = await db.query('workspace');
    
    if (workspaceMaps.isEmpty) {
      // Create new workspace
      final currentTime = DateTime.now().millisecondsSinceEpoch;
      final workspaceRecord = WorkspaceRecord(
        createdTimestamp: currentTime,
        name: 'Main Workspace',
      );
      await db.insert('workspace', workspaceRecord.toMap());
      _workspaceCreationTime = currentTime;
    } else {
      // Load existing workspace creation time
      final workspaceRecord = WorkspaceRecord.fromMap(workspaceMaps.first);
      _workspaceCreationTime = workspaceRecord.createdTimestamp;
    }
  }

  // Get the workspace creation time
  static Future<int> get workspaceCreationTime async {
    if (_workspaceCreationTime != null) return _workspaceCreationTime!;
    
    final db = await database;
    final workspaceMaps = await db.query('workspace');
    
    if (workspaceMaps.isNotEmpty) {
      final workspaceRecord = WorkspaceRecord.fromMap(workspaceMaps.first);
      _workspaceCreationTime = workspaceRecord.createdTimestamp;
      return _workspaceCreationTime!;
    }
    
    // If no workspace exists, this shouldn't happen, but return current time as fallback
    final currentTime = DateTime.now().millisecondsSinceEpoch;
    _workspaceCreationTime = currentTime;
    return currentTime;
  }

  // Calculate timestamp offset from workspace creation
  static Future<int> _calculateTimestampOffset() async {
    final workspaceTime = await workspaceCreationTime;
    final currentTime = DateTime.now().millisecondsSinceEpoch;
    return currentTime - workspaceTime;
  }

  // Get absolute timestamp from offset
  static Future<DateTime> getAbsoluteTimestamp(int timestampOffset) async {
    final workspaceTime = await workspaceCreationTime;
    final absoluteTime = workspaceTime + timestampOffset;
    return DateTime.fromMillisecondsSinceEpoch(absoluteTime);
  }

  // Get workspace info
  static Future<WorkspaceRecord?> getWorkspaceInfo() async {
    final db = await database;
    final workspaceMaps = await db.query('workspace');
    
    if (workspaceMaps.isNotEmpty) {
      return WorkspaceRecord.fromMap(workspaceMaps.first);
    }
    return null;
  }

  // Get formatted workspace creation time
  static Future<String> getWorkspaceCreationTimeFormatted() async {
    final workspaceInfo = await getWorkspaceInfo();
    if (workspaceInfo != null) {
      final creationTime = DateTime.fromMillisecondsSinceEpoch(workspaceInfo.createdTimestamp);
      return '${creationTime.day}/${creationTime.month}/${creationTime.year} ${creationTime.hour.toString().padLeft(2, '0')}:${creationTime.minute.toString().padLeft(2, '0')}';
    }
    return 'Unknown';
  }

  // Convert List<Offset> to packed f32 array
  static Uint8List _packPoints(List<Offset> points) {
    final byteData = ByteData(points.length * 8); // 2 floats * 4 bytes each
    for (int i = 0; i < points.length; i++) {
      byteData.setFloat32(i * 8, points[i].dx, Endian.little);
      byteData.setFloat32(i * 8 + 4, points[i].dy, Endian.little);
    }
    return byteData.buffer.asUint8List();
  }

  // Convert packed f32 array back to List<Offset>
  static List<Offset> _unpackPoints(Uint8List packedPoints) {
    final byteData = ByteData.sublistView(packedPoints);
    final points = <Offset>[];
    for (int i = 0; i < packedPoints.length; i += 8) {
      final x = byteData.getFloat32(i, Endian.little);
      final y = byteData.getFloat32(i + 4, Endian.little);
      points.add(Offset(x, y));
    }
    return points;
  }

  // Convert 4x4 transformation matrix to packed float32 array
  static Uint8List? _packTransformationMatrix(Matrix4? matrix) {
    if (matrix == null) return null;
    final byteData = ByteData(64); // 16 floats * 4 bytes each
    final storage = matrix.storage;
    for (int i = 0; i < 16; i++) {
      byteData.setFloat32(i * 4, storage[i], Endian.little);
    }
    return byteData.buffer.asUint8List();
  }

  // Convert packed float32 array back to 4x4 transformation matrix
  static Matrix4? _unpackTransformationMatrix(Uint8List? packedMatrix) {
    if (packedMatrix == null) return null;
    final byteData = ByteData.sublistView(packedMatrix);
    final storage = Float64List(16);
    for (int i = 0; i < 16; i++) {
      storage[i] = byteData.getFloat32(i * 4, Endian.little);
    }
    return Matrix4.fromFloat64List(storage);
  }

  // Calculate bounding box for a list of points
  static Rect _calculateBoundingBox(List<Offset> points) {
    if (points.isEmpty) return Rect.zero;
    
    double minX = points.first.dx;
    double minY = points.first.dy;
    double maxX = points.first.dx;
    double maxY = points.first.dy;

    for (final point in points) {
      minX = point.dx < minX ? point.dx : minX;
      minY = point.dy < minY ? point.dy : minY;
      maxX = point.dx > maxX ? point.dx : maxX;
      maxY = point.dy > maxY ? point.dy : maxY;
    }

    return Rect.fromLTRB(minX, minY, maxX, maxY);
  }

  // Save a polyline stroke to the database
  static Future<int> savePolylineStroke(PolylineStroke stroke) async {
    final db = await database;
    
    // First, save the polyline data
    final packedPoints = _packPoints(stroke.points);
    final polylineRecord = PolylineRecord(
      points: packedPoints,
      color: stroke.color.value, // Store color as ARGB int
      strokeWidth: stroke.strokeWidth,
    );
    final polylineId = await db.insert('polylines', polylineRecord.toMap());
    
    // Calculate bounding box
    final boundingBox = _calculateBoundingBox(stroke.points);
    
    // Calculate timestamp offset
    final timestampOffset = await _calculateTimestampOffset();
    
    // Then save the stroke metadata
    final strokeRecord = StrokeRecord(
      x0: boundingBox.left,
      y0: boundingBox.top,
      x1: boundingBox.right,
      y1: boundingBox.bottom,
      type: 'polyline',
      specificId: polylineId,
      timestampOffset: timestampOffset,
      transformationMatrix: _packTransformationMatrix(stroke.transformationMatrix),
    );
    
    final strokeId = await db.insert('strokes', strokeRecord.toMap());
    return strokeId;
  }

  // Save an image stroke to the database
  static Future<Map<String, int>> saveImageStroke(ImageStroke stroke) async {
    final db = await database;

    // Image data to be saved or updated
    final imageRecord = ImageRecord(
      width: stroke.width,
      height: stroke.height,
      imageData: stroke.imageData,
    );

    int imageId = stroke.imageId ?? 0;
    int strokeId = stroke.strokeId ?? 0;

    if (stroke.imageId != null) {
      // Update existing image
      await db.update(
        'images',
        imageRecord.toMap(),
        where: 'imageId = ?',
        whereArgs: [stroke.imageId],
      );
    } else {
      // Insert new image
      imageId = await db.insert('images', imageRecord.toMap());
    }

    // Bounding box for the stroke
    final boundingBox = stroke.getBoundingBox();

    // Stroke data to be saved or updated
    final strokeRecord = StrokeRecord(
      x0: boundingBox.left,
      y0: boundingBox.top,
      x1: boundingBox.right,
      y1: boundingBox.bottom,
      type: 'image',
      specificId: imageId,
      timestampOffset: await _calculateTimestampOffset(),
      transformationMatrix: _packTransformationMatrix(stroke.transformationMatrix),
    );

    if (stroke.strokeId != null) {
      // Update existing stroke
      await db.update(
        'strokes',
        strokeRecord.toMap(),
        where: 'strokeId = ?',
        whereArgs: [stroke.strokeId],
      );
    } else {
      // Insert new stroke
      strokeId = await db.insert('strokes', strokeRecord.toMap());
    }

    return {'strokeId': strokeId, 'imageId': imageId};
  }

  // Load strokes visible in viewport
  static Future<List<Stroke>> loadVisibleStrokes(double x0, double y0, double x1, double y1) async {
    final db = await database;
    
    final strokeMaps = await db.query(
      'strokes',
      where: 'x1 >= ? AND x0 <= ? AND y1 >= ? AND y0 <= ?',
      whereArgs: [x0, x1, y0, y1],
      orderBy: 'strokeId ASC'
    );
    
    return _buildStrokesFromRecords(db, strokeMaps);
  }

  // Load all strokes from the database
  static Future<List<Stroke>> loadAllStrokes() async {
    final db = await database;
    
    final strokeMaps = await db.query('strokes', orderBy: 'strokeId ASC');
    return _buildStrokesFromRecords(db, strokeMaps);
  }

  // Fetch all strokes from the database
  static Future<List<Stroke>> getAllStrokes() async {
    final db = await database;
    final strokeMaps = await db.query('strokes');

    List<Stroke> strokes = [];
    for (var strokeMap in strokeMaps) {
      final strokeRecord = StrokeRecord.fromMap(strokeMap);
      
      if (strokeRecord.type == 'polyline') {
        final polyline = await db.query('polylines',
            where: 'polylineId = ?', whereArgs: [strokeRecord.specificId]);
        if (polyline.isNotEmpty) {
          final polylineRecord = PolylineRecord.fromMap(polyline.first);
          final points = _unpackPoints(polylineRecord.points);
          final transformationMatrix = _unpackTransformationMatrix(strokeRecord.transformationMatrix);
          
          final stroke = PolylineStroke(
            points: points,
            color: Color(polylineRecord.color),
            strokeWidth: polylineRecord.strokeWidth,
            transformationMatrix: transformationMatrix,
          );
          strokes.add(stroke);
        }
      } else if (strokeRecord.type == 'image') {
        final image = await db.query('images',
            where: 'imageId = ?', whereArgs: [strokeRecord.specificId]);
        if (image.isNotEmpty) {
          final imageRecord = ImageRecord.fromMap(image.first);
          final transformationMatrix = _unpackTransformationMatrix(strokeRecord.transformationMatrix);
          
          final stroke = ImageStroke(
            strokeId: strokeRecord.strokeId,
            imageId: imageRecord.imageId,
            position: Offset(strokeRecord.x0, strokeRecord.y0),
            width: imageRecord.width,
            height: imageRecord.height,
            imageData: imageRecord.imageData,
            transformationMatrix: transformationMatrix,
          );
          strokes.add(stroke);
        }
      }
    }

    return strokes;
  }

  // Clear all strokes from the database
  static Future<void> clearAllStrokes() async {
    final db = await database;
    await db.delete('strokes');
    await db.delete('polylines');
    await db.delete('images');
  }

  // Get stroke count
  static Future<int> getStrokeCount() async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) as count FROM strokes');
    return result.first['count'] as int;
  }

  // Load strokes created within a time range (using timestamp offsets)
  static Future<List<Stroke>> loadStrokesByTimeRange(int startOffsetMs, int endOffsetMs) async {
    final db = await database;
    
    final strokeMaps = await db.query(
      'strokes',
      where: 'timestampOffset >= ? AND timestampOffset <= ?',
      whereArgs: [startOffsetMs, endOffsetMs],
      orderBy: 'timestampOffset ASC'
    );
    
    return _buildStrokesFromRecords(db, strokeMaps);
  }

  // Load strokes created after a specific timestamp offset
  static Future<List<Stroke>> loadStrokesAfterTime(int timestampOffsetMs) async {
    final db = await database;
    
    final strokeMaps = await db.query(
      'strokes',
      where: 'timestampOffset >= ?',
      whereArgs: [timestampOffsetMs],
      orderBy: 'timestampOffset ASC'
    );
    
    return _buildStrokesFromRecords(db, strokeMaps);
  }

  // Get the newest stroke timestamp offset
  static Future<int?> getNewestStrokeTimestamp() async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT MAX(timestampOffset) as maxTimestamp FROM strokes'
    );
    
    return result.first['maxTimestamp'] as int?;
  }

  // Get the oldest stroke timestamp offset
  static Future<int?> getOldestStrokeTimestamp() async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT MIN(timestampOffset) as minTimestamp FROM strokes'
    );
    
    return result.first['minTimestamp'] as int?;
  }

  // Helper method to build strokes from database records
  static Future<List<Stroke>> _buildStrokesFromRecords(Database db, List<Map<String, dynamic>> strokeMaps) async {
    final strokes = <Stroke>[];

    for (final strokeMap in strokeMaps) {
      final strokeRecord = StrokeRecord.fromMap(strokeMap);

      if (strokeRecord.type == 'polyline') {
        // Load the corresponding polyline data
        final polylineMaps = await db.query(
          'polylines',
          where: 'polylineId = ?',
          whereArgs: [strokeRecord.specificId],
        );

        if (polylineMaps.isNotEmpty) {
          final polylineRecord = PolylineRecord.fromMap(polylineMaps.first);
          final points = _unpackPoints(polylineRecord.points);
          final transformationMatrix = _unpackTransformationMatrix(strokeRecord.transformationMatrix);

          // Create PolylineStroke with saved color and stroke width
          final stroke = PolylineStroke(
            points: points,
            color: Color(polylineRecord.color), // Convert int back to Color
            strokeWidth: polylineRecord.strokeWidth,
            transformationMatrix: transformationMatrix,
          );
          strokes.add(stroke);
        }
      } else if (strokeRecord.type == 'image') {
        // Load the corresponding image data
        final imageMaps = await db.query(
          'images',
          where: 'imageId = ?',
          whereArgs: [strokeRecord.specificId],
        );

        if (imageMaps.isNotEmpty) {
          final imageRecord = ImageRecord.fromMap(imageMaps.first);
          final transformationMatrix = _unpackTransformationMatrix(strokeRecord.transformationMatrix);

          // Create ImageStroke with saved data (position comes from stroke record bounds)
          final stroke = ImageStroke(
            strokeId: strokeRecord.strokeId,
            imageId: imageRecord.imageId,
            position: Offset(strokeRecord.x0, strokeRecord.y0),
            width: imageRecord.width,
            height: imageRecord.height,
            imageData: imageRecord.imageData,
            transformationMatrix: transformationMatrix,
          );
          // Note: Image loading will be handled by the drawing canvas
          strokes.add(stroke);
        }
      }
    }

    return strokes;
  }
}
