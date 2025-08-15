import 'dart:io';
import 'dart:typed_data';
import 'package:memoria/ctx.dart' as app_ctx;
import 'package:memoria/strokes/bstroke.dart';
import 'package:memoria/strokes/generic_stroke.dart';
import 'package:memoria/strokes/image.dart';
import 'package:memoria/strokes/polyline.dart';
import 'package:memoria/strokes/stroke.dart';
import 'package:memoria/strokes/text_widget_stroke.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart';

class DatabaseContext {
  static Database? _database;

  static Future<Database> get database async {
    // BaseStroke.createFromDBRecord()
    if (_database != null) return _database!;

    // Initialize FFI for desktop platforms
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    _database = await _initDatabase();
    return _database!;
  }

  static Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'memoria.db');
    print("Database path: $path");

    return await openDatabase(
      path,
      version: 3, // Bumped version for action log table
      onOpen: (db) => _createTables(db, 3),
      onConfigure: (db) async {
        // Enable foreign key constraints
        await db.execute('PRAGMA foreign_keys = ON');
      }
    );
  }

  static Future<void> _createTables(Database db, int version) async {
    // Create ACTION_LOG table for undo/redo functionality
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ACTION_LOG (
        ID INTEGER PRIMARY KEY AUTOINCREMENT,
        UNDO_QUERY TEXT NOT NULL,
        REDO_QUERY TEXT NOT NULL,
        TIMESTAMP INTEGER NOT NULL
      )
    ''');

    // Create ASSETS table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ASSETS (
        AID INTEGER PRIMARY KEY AUTOINCREMENT,
        TYPE TEXT NOT NULL,
        MIMETYPE TEXT NOT NULL,
        FILENAME TEXT,
        DATA BLOB NOT NULL,
        CREATED_AT INTEGER NOT NULL
      )
    ''');

    // Create main STROKES table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS STROKES (
        ID INTEGER PRIMARY KEY AUTOINCREMENT,
        TYPE TEXT NOT NULL,
        SID TEXT NOT NULL UNIQUE
      )
    ''');

    // Create stroke type tables with common structure
    // POLYLINE_STROKES table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS POLYLINE_STROKES (
      SID TEXT PRIMARY KEY NOT NULL,
      TRANSFORMATION_MATRIX BLOB NOT NULL,
      BOUNDING_BOX BLOB NOT NULL,
      BOUNDING_BOX_TOP REAL NOT NULL,
      BOUNDING_BOX_LEFT REAL NOT NULL,
      BOUNDING_BOX_WIDTH REAL NOT NULL,
      BOUNDING_BOX_HEIGHT REAL NOT NULL,
      STROKE_WIDTH REAL NOT NULL,
      COLOR INTEGER NOT NULL,
      POINTS BLOB NOT NULL,
      FOREIGN KEY (SID) REFERENCES STROKES (SID) ON DELETE CASCADE
      )
    ''');

    // IMAGE_STROKES table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS IMAGE_STROKES (
      SID TEXT PRIMARY KEY NOT NULL,
      TRANSFORMATION_MATRIX BLOB NOT NULL,
      BOUNDING_BOX BLOB NOT NULL,
      BOUNDING_BOX_TOP REAL NOT NULL,
      BOUNDING_BOX_LEFT REAL NOT NULL,
      BOUNDING_BOX_WIDTH REAL NOT NULL,
      BOUNDING_BOX_HEIGHT REAL NOT NULL,
      ASSET_AID INTEGER NOT NULL,
      FOREIGN KEY (SID) REFERENCES STROKES (SID) ON DELETE CASCADE,
      FOREIGN KEY (ASSET_AID) REFERENCES ASSETS (AID) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS GENERIC_WIDGET_STROKES  (
      SID TEXT PRIMARY KEY NOT NULL,
      TRANSFORMATION_MATRIX BLOB NOT NULL,
      BOUNDING_BOX BLOB NOT NULL,
      BOUNDING_BOX_TOP REAL NOT NULL,
      BOUNDING_BOX_LEFT REAL NOT NULL,
      BOUNDING_BOX_WIDTH REAL NOT NULL,
      BOUNDING_BOX_HEIGHT REAL NOT NULL,
      WIDGET_STATE JSONB NOT NULL,
      SUB_TYPE TEXT NOT NULL,
      FOREIGN KEY (SID) REFERENCES STROKES (SID) ON DELETE CASCADE
      )
    ''');

    // BCURVE_STROKES table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS BCURVE_STROKES (
      SID TEXT PRIMARY KEY NOT NULL,
      TRANSFORMATION_MATRIX BLOB NOT NULL,
      BOUNDING_BOX BLOB NOT NULL,
      BOUNDING_BOX_TOP REAL NOT NULL,
      BOUNDING_BOX_LEFT REAL NOT NULL,
      BOUNDING_BOX_WIDTH REAL NOT NULL,
      BOUNDING_BOX_HEIGHT REAL NOT NULL,
      STROKE_WIDTH REAL NOT NULL,
      COLOR INTEGER NOT NULL,
      BEZIER_POINTS BLOB NOT NULL,
      FOREIGN KEY (SID) REFERENCES STROKES (SID) ON DELETE CASCADE
      )
    ''');
  }

  // Helper: insert an asset and return its AID
  static Future<int> _insertAsset(Database db, String type, String mimetype, String? filename, Uint8List data) async {
    return await db.insert(
      'ASSETS',
      {
        'TYPE': type,
        'MIMETYPE': mimetype,
        'FILENAME': filename,
        'DATA': data,
        'CREATED_AT': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<int> insertAsset(String type, String mimetype, String? filename, Uint8List data) async {
    final db = await database;
    final aid = await _insertAsset(db, type, mimetype, filename, data);
    return aid;
  }

  // Insert a stroke based on its subclass type
  static Future<void> insertStrokeInTable(BaseStroke stroke) async {
    if (stroke.isTransient) {
      // print("Trying to save a transient widget (this is wrong)");
      // print(StackTrace.current);
      return;
    }
    final db = await database;
    String? type;
    String? table;
    Map<String, dynamic> strokeData;

    if (stroke is PolylineStroke) {
      type = 'POLYLINE';
      table = 'POLYLINE_STROKES';
      strokeData = await stroke.toDbRecord();
    } else if (stroke is BStroke) {
      type = 'BCURVE';
      table = 'BCURVE_STROKES';
      strokeData = await stroke.toDbRecord();
    } else if (stroke is ImageStroke) {
      type = 'IMAGE';
      table = 'IMAGE_STROKES';

      // Split IMAGE_DATA out
      final raw = await stroke.toDbRecord();
      final aid = await _insertAsset(db, 'IMAGE', 'image/jpeg', null, raw['IMAGE_DATA']);
      raw.remove('IMAGE_DATA');
      raw['ASSET_AID'] = aid;
      strokeData = raw;
    } else if (stroke is GenericStrokeState) {
      type = 'GENERIC_WIDGET';
      table = 'GENERIC_WIDGET_STROKES';
      strokeData = await stroke.toDbRecord();
    } else {
      throw Exception('Unknown stroke subclass: ${stroke.runtimeType}');
    }

    // Check if stroke already exists for undo query generation
    final existingStroke = await db.query('STROKES', where: 'SID = ?', whereArgs: [stroke.sid], limit: 1);
    
    // Generate undo and redo queries
    String undoQuery;
    String redoQuery;
    
    if (existingStroke.isEmpty) {
      // New stroke - undo is delete
      undoQuery = 'DELETE FROM STROKES WHERE SID = \'${stroke.sid}\'';
    } else {
      // Existing stroke - undo is restore previous values (simplified to delete for now)
      undoQuery = 'DELETE FROM STROKES WHERE SID = \'${stroke.sid}\'';
    }
    
    // Redo query is simplified - just the stroke SID for reconstruction
    redoQuery = 'RECONSTRUCT_STROKE:${stroke.sid}:$type';

    // Use INSERT OR REPLACE for STROKES table (will automatically handle CASCADE DELETE)
    await db.execute('''
      INSERT OR REPLACE INTO STROKES (TYPE, SID) VALUES (?, ?)
    ''', [type, stroke.sid]);

    // Use INSERT OR REPLACE for stroke type table
    final columns = strokeData.keys.join(', ');
    final placeholders = List.filled(strokeData.length, '?').join(', ');
    
    print('inserted ${stroke.runtimeType} [${stroke.sid}] in db');

    await db.execute('''
      INSERT OR REPLACE INTO $table ($columns) VALUES ($placeholders)
    ''', strokeData.values.toList());
    
    // Add to action log
    await _addToActionLog(db, undoQuery, redoQuery);
  }

  static Future<dynamic> _createGenericFromSubtype(String subtype, Map<String, dynamic> result) async {
    final typeMap = {
      'TEXT_WIDGET': TextWidgetStroke.fromDbRecordFn
    };
    if (!typeMap.containsKey(subtype)) {
      throw Exception('Unknown generic widget subtype: $subtype');
    }
    // print("${typeMa}")
    return (typeMap[subtype]!)(result);
  }

  // Retrieve a stroke by SID, switching on subclass type
  static Future<dynamic> retrieveStrokeFromTable(app_ctx.Context ctx, String sid) async {
    final db = await database;
    final strokes = await db.query(
      'STROKES',
      where: 'SID = ?',
      whereArgs: [sid],
      limit: 1,
    );
    if (strokes.isEmpty) return null;
    final type = strokes.first['TYPE'];

    if (type == 'POLYLINE') {
      final result = await db.query('POLYLINE_STROKES', where: 'SID = ?', whereArgs: [sid], limit: 1);
      if (result.isNotEmpty) return PolylineStroke.fromDbRecordFn(result.first);
    } else if (type == 'BCURVE') {
      final result = await db.query('BCURVE_STROKES', where: 'SID = ?', whereArgs: [sid], limit: 1);
      if (result.isNotEmpty) return BStroke.fromDbRecordFn(result.first);
    } else if (type == 'IMAGE') {
      final result = await db.rawQuery('''
        SELECT i.*, a.DATA AS IMAGE_DATA
        FROM IMAGE_STROKES i
        JOIN ASSETS a ON a.AID = i.ASSET_AID
        WHERE i.SID = ?
      ''', [sid]);
      if (result.isNotEmpty) return ImageStroke.fromDbRecordFn(result.first);
    } else if (type == 'GENERIC_WIDGET') {
      final result = await db.query('GENERIC_WIDGET_STROKES', where: 'SID = ?', whereArgs: [sid], limit: 1);
      if (result.isNotEmpty) return _createGenericFromSubtype(result.first['SUB_TYPE'] as String, result.first);
    } else {
      throw Exception('Unknown stroke type: $type');
    }
    return null;
  }

  // Update a stroke by SID, switching on subclass type
  static Future<int> updateStrokeInTable(String sid, dynamic stroke) async {
    final db = await database;
    String? table;

    if (stroke is PolylineStroke) {
      table = 'POLYLINE_STROKES';
    } else if (stroke is BStroke) {
      table = 'BCURVE_STROKES';
    } else if (stroke is ImageStroke) {
      table = 'IMAGE_STROKES';
    } else if (stroke is TextWidgetStroke) {
      table = 'TEXT_STROKES';
    } else {
      throw Exception('Unknown stroke subclass: ${stroke.runtimeType}');
    }

    // Get current stroke data for undo
    final currentData = await db.query(table, where: 'SID = ?', whereArgs: [sid], limit: 1);
    
    String undoQuery = 'DELETE FROM STROKES WHERE SID = \'$sid\''; // Default to delete if no previous data
    
    if (currentData.isNotEmpty) {
      // Create undo query to restore previous values
      final data = currentData.first;
      final columns = data.keys.join(', ');
      final values = data.values.map((v) {
        if (v is String) return '\'${v.replaceAll('\'', '\'\'')}\'';
        return v.toString();
      }).join(', ');
      undoQuery = 'INSERT OR REPLACE INTO $table ($columns) VALUES ($values)';
    }

    // Create redo query for current update
    final newData = await stroke.toDbRecord();
    final newColumns = newData.keys.join(', ');
    final newValues = newData.values.map((v) {
      if (v is String) return '\'${v.replaceAll('\'', '\'\'')}\'';
      return v.toString();
    }).join(', ');
    final redoQuery = 'INSERT OR REPLACE INTO $table ($newColumns) VALUES ($newValues)';

    final result = await db.update(
      table,
      newData,
      where: 'SID = ?',
      whereArgs: [sid],
    );

    // Add to action log
    await _addToActionLog(db, undoQuery, redoQuery);

    return result;
  }

  // Delete a stroke by SID with action logging
  static Future<int> deleteStroke(String sid) async {
    final db = await database;
    
    // Get stroke type and data for undo
    final strokeInfo = await db.query('STROKES', where: 'SID = ?', whereArgs: [sid], limit: 1);
    if (strokeInfo.isEmpty) return 0;
    
    final type = strokeInfo.first['TYPE'] as String;
    String? table;
    
    if (type == 'POLYLINE') {
      table = 'POLYLINE_STROKES';
    } else if (type == 'BCURVE') {
      table = 'BCURVE_STROKES';
    } else if (type == 'IMAGE') {
      table = 'IMAGE_STROKES';
    } else if (type == 'GENERIC_WIDGET') {
      table = 'GENERIC_WIDGET_STROKES';
    }
    
    if (table != null) {
      // Get stroke data for undo
      final strokeData = await db.query(table, where: 'SID = ?', whereArgs: [sid], limit: 1);
      
      if (strokeData.isNotEmpty) {
        final data = strokeData.first;
        final columns = data.keys.join(', ');
        final values = data.values.map((v) {
          if (v is String) return '\'${v.replaceAll('\'', '\'\'')}\'';
          return v.toString();
        }).join(', ');
        
        // Create undo query to restore the deleted stroke
        final undoQuery = 'INSERT OR REPLACE INTO STROKES (TYPE, SID) VALUES (\'$type\', \'$sid\'); INSERT OR REPLACE INTO $table ($columns) VALUES ($values)';
        final redoQuery = 'DELETE FROM STROKES WHERE SID = \'$sid\'';
        
        // Delete the stroke
        final result = await db.delete('STROKES', where: 'SID = ?', whereArgs: [sid]);
        
        // Add to action log
        await _addToActionLog(db, undoQuery, redoQuery);
        
        return result;
      }
    }
    
    return 0;
  }

  // Retrieve all strokes within a bounding box area
  static Future<List<dynamic>> retrieveStrokesInBounds(double left, double top, double width, double height) async {
    final db = await database;
    final List<dynamic> loadedStrokes = [];
    
    final double right = left + width;
    final double bottom = top + height;
    
    // Single query using UNION ALL to get all stroke types that intersect with the bounding box
    final results = await db.rawQuery('''
      SELECT SID, 'POLYLINE' as STROKE_TYPE, TRANSFORMATION_MATRIX, BOUNDING_BOX_TOP, BOUNDING_BOX_LEFT, 
             BOUNDING_BOX_WIDTH, BOUNDING_BOX_HEIGHT, BOUNDING_BOX, STROKE_WIDTH, COLOR, POINTS, NULL as IMAGE_DATA, 
             NULL as WIDGET_STATE, NULL as SUB_TYPE, NULL as BEZIER_POINTS
      FROM POLYLINE_STROKES 
      WHERE BOUNDING_BOX_LEFT < ? AND (BOUNDING_BOX_LEFT + BOUNDING_BOX_WIDTH) > ? 
          AND BOUNDING_BOX_TOP < ? AND (BOUNDING_BOX_TOP + BOUNDING_BOX_HEIGHT) > ?
          AND SID NOT IN (SELECT REPLACES_SID FROM BCURVE_STROKES WHERE REPLACES_SID IS NOT NULL)

      
      UNION ALL
      
      SELECT SID, 'BCURVE' as STROKE_TYPE, TRANSFORMATION_MATRIX, BOUNDING_BOX_TOP, BOUNDING_BOX_LEFT,
             BOUNDING_BOX_WIDTH, BOUNDING_BOX_HEIGHT, BOUNDING_BOX, STROKE_WIDTH, COLOR, NULL as POINTS, NULL as IMAGE_DATA,
             NULL as WIDGET_STATE, NULL as SUB_TYPE, BEZIER_POINTS
      FROM BCURVE_STROKES
      WHERE BOUNDING_BOX_LEFT < ? AND (BOUNDING_BOX_LEFT + BOUNDING_BOX_WIDTH) > ? AND
            BOUNDING_BOX_TOP < ? AND (BOUNDING_BOX_TOP + BOUNDING_BOX_HEIGHT) > ?
      
      UNION ALL
      
      SELECT i.SID, 'IMAGE' as STROKE_TYPE, i.TRANSFORMATION_MATRIX, i.BOUNDING_BOX_TOP, i.BOUNDING_BOX_LEFT,
             i.BOUNDING_BOX_WIDTH, i.BOUNDING_BOX_HEIGHT, i.BOUNDING_BOX, NULL as STROKE_WIDTH, NULL as COLOR, NULL as POINTS,
             a.DATA as IMAGE_DATA, NULL as WIDGET_STATE, NULL as SUB_TYPE, NULL as BEZIER_POINTS
      FROM IMAGE_STROKES i
      JOIN ASSETS a ON a.AID = i.ASSET_AID
      WHERE i.BOUNDING_BOX_LEFT < ? AND (i.BOUNDING_BOX_LEFT + i.BOUNDING_BOX_WIDTH) > ? AND
            i.BOUNDING_BOX_TOP < ? AND (i.BOUNDING_BOX_TOP + i.BOUNDING_BOX_HEIGHT) > ?
      
      UNION ALL
      
      SELECT SID, 'GENERIC_WIDGET' as STROKE_TYPE, TRANSFORMATION_MATRIX, BOUNDING_BOX_TOP, BOUNDING_BOX_LEFT,
             BOUNDING_BOX_WIDTH, BOUNDING_BOX_HEIGHT, BOUNDING_BOX, NULL as STROKE_WIDTH, NULL as COLOR, NULL as POINTS,
             NULL as IMAGE_DATA, WIDGET_STATE, SUB_TYPE, NULL as BEZIER_POINTS
      FROM GENERIC_WIDGET_STROKES
      WHERE BOUNDING_BOX_LEFT < ? AND (BOUNDING_BOX_LEFT + BOUNDING_BOX_WIDTH) > ? AND
            BOUNDING_BOX_TOP < ? AND (BOUNDING_BOX_TOP + BOUNDING_BOX_HEIGHT) > ?
    ''', [
      right, left, bottom, top,  // POLYLINE_STROKES params
      right, left, bottom, top,  // BCURVE_STROKES params
      right, left, bottom, top,  // IMAGE_STROKES params  
      right, left, bottom, top,  // GENERIC_WIDGET_STROKES params
    ]);
    
    for (final result in results) {
      dynamic stroke;
      final String strokeType = result['STROKE_TYPE'] as String;
      // print('Found stroke of type $strokeType with SID ${result['SID']}');

      try {
        if (strokeType == 'POLYLINE') {
          stroke = await PolylineStroke.fromDbRecordFn(result);
        } else if (strokeType == 'BCURVE') {
          stroke = await BStroke.fromDbRecordFn(result);
          // print('Loaded BStroke with SID ${result['SID']}');
        } else if (strokeType == 'IMAGE') {
          stroke = await ImageStroke.fromDbRecordFn(result);
        } else if (strokeType == 'GENERIC_WIDGET') {
          // print(result);
          stroke = await _createGenericFromSubtype(result['SUB_TYPE'] as String, result);
        }
      } catch(err, st) {
        print('Error creating stroke from DB record: $err [for type $strokeType]');
        print(st);
        continue; // Skip this stroke if there's an error
      }
      
      if (stroke != null) {
        loadedStrokes.add(stroke);
      }
    }
    
    return loadedStrokes;
  }

  // Asset Management Methods
  static Future<int> insertPdfDocument(String filename, Uint8List data) async {
    return await _insertAsset(await database, 'PDF', 'application/pdf', filename, data);
  }

  static Future<Map<String, dynamic>?> getAsset(int aid) async {
    final db = await database;
    final results = await db.query(
      'ASSETS',
      where: 'AID = ?',
      whereArgs: [aid],
      limit: 1,
    );
    return results.isNotEmpty ? results.first : null;
  }

  static Future<List<Map<String, dynamic>>> getAssetsByType(String type) async {
    final db = await database;
    return await db.query(
      'ASSETS', 
      where: 'TYPE = ?', 
      whereArgs: [type],
      orderBy: 'CREATED_AT DESC'
    );
  }

  static Future<List<Map<String, dynamic>>> getAssetsByMimetype(String mimetype) async {
    final db = await database;
    return await db.query(
      'ASSETS', 
      where: 'MIMETYPE = ?', 
      whereArgs: [mimetype],
      orderBy: 'CREATED_AT DESC'
    );
  }

  static Future<int> deleteAsset(int aid) async {
    final db = await database;
    return await db.delete('ASSETS', where: 'AID = ?', whereArgs: [aid]);
  }

  static Future<int> deletePdfDocument(int aid) async {
    return await deleteAsset(aid);
  }

  // Action Log Management for Undo/Redo functionality
  static Future<void> _addToActionLog(Database db, String undoQuery, String redoQuery) async {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    
    // Insert the new action
    await db.execute('''
      INSERT INTO ACTION_LOG (UNDO_QUERY, REDO_QUERY, TIMESTAMP) VALUES (?, ?, ?)
    ''', [undoQuery, redoQuery, timestamp]);
    
    // Check if we have more than 100 entries
    final countResult = await db.rawQuery('SELECT COUNT(*) as count FROM ACTION_LOG');
    final count = countResult.first['count'] as int;
    
    if (count > 100) {
      // Delete the oldest entries, keeping only the latest 100
      await db.execute('''
        DELETE FROM ACTION_LOG 
        WHERE ID NOT IN (
          SELECT ID FROM ACTION_LOG 
          ORDER BY ID DESC 
          LIMIT 100
        )
      ''');
    }
  }

  static Future<Map<String, String>?> getLatestUndoAction() async {
    final db = await database;
    final results = await db.query(
      'ACTION_LOG',
      orderBy: 'ID DESC',
      limit: 1,
    );
    
    if (results.isNotEmpty) {
      final result = results.first;
      return {
        'undo': result['UNDO_QUERY'] as String,
        'redo': result['REDO_QUERY'] as String,
      };
    }
    return null;
  }

  static Future<void> removeLatestAction() async {
    final db = await database;
    await db.execute('''
      DELETE FROM ACTION_LOG 
      WHERE ID = (SELECT MAX(ID) FROM ACTION_LOG)
    ''');
  }

  static Future<void> clearActionLog() async {
    final db = await database;
    await db.execute('DELETE FROM ACTION_LOG');
  }

  // Public Undo/Redo Methods
  static Future<bool> undoLastAction() async {
    final db = await database;
    final action = await getLatestUndoAction();
    
    if (action == null) return false;
    
    try {
      // Execute the undo query
      await db.execute(action['undo']!);
      
      // Remove this action from the log since it's been undone
      await removeLatestAction();
      
      print('Undid action: ${action['undo']}');
      return true;
    } catch (e) {
      print('Error during undo: $e');
      return false;
    }
  }

  static Future<bool> canUndo() async {
    final action = await getLatestUndoAction();
    return action != null;
  }

  static Future<int> getActionLogCount() async {
    final db = await database;
    final countResult = await db.rawQuery('SELECT COUNT(*) as count FROM ACTION_LOG');
    return countResult.first['count'] as int;
  }

  static Future<List<Map<String, dynamic>>> getActionHistory({int limit = 10}) async {
    final db = await database;
    return await db.query(
      'ACTION_LOG',
      orderBy: 'ID DESC',
      limit: limit,
    );
  }
}