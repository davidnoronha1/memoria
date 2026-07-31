import 'dart:io';
import 'dart:typed_data';
import 'package:xxh3/xxh3.dart';
import 'package:memoria/ctx.dart' as app_ctx;
import 'package:memoria/db/tbl_create.dart';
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
    if (Platform.isWindows || Platform.isLinux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    _database = await _initDatabase();
    return _database!;
  }

  static Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'memoria.db');
    print("Database path: $path");

    final db = await openDatabase(
      path,
      version: 5, // Bumped version for ASSET_HASHES table
      onOpen: (db) => TableManagement.createTables(db, 5),
      onCreate: (db, version) => TableManagement.createTables(db, version),
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 4) {
          // Add ASSOCIATED_SIDS column to existing ACTION_LOG table
          await db.execute('''
            ALTER TABLE ACTION_LOG ADD COLUMN ASSOCIATED_SIDS TEXT DEFAULT ''
          ''');
          print('Migrated ACTION_LOG table to version 4');
        }
        if (oldVersion < 5) {
          // Create ASSET_HASHES table for deduplication
          await db.execute('''
            CREATE TABLE IF NOT EXISTS ASSET_HASHES (
              HASH TEXT PRIMARY KEY NOT NULL,
              AID INTEGER NOT NULL,
              FOREIGN KEY (AID) REFERENCES ASSETS (AID) ON DELETE CASCADE
            )
          ''');
          await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_asset_hashes_hash ON ASSET_HASHES (HASH)',
          );
          await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_asset_hashes_aid ON ASSET_HASHES (AID)',
          );
          print('Created ASSET_HASHES table for version 5');
        }
      },
      onConfigure: (db) async {
        // Enable foreign key constraints
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );

    db.execute('PRAGMA foreign_keys = ON');
    return db;
  }

  // Helper: insert an asset and return its AID
  static Future<int> insertAsset(
    String type,
    String mimetype,
    String? filename,
    Uint8List data,
  ) async {
    return (await database).transaction((db) async {
      // Calculate xxHash of the data (fast and efficient)
      final hash = xxh3(data).toString();

      // Check if this hash already exists
      final existing = await db.query(
        'ASSET_HASHES',
        where: 'HASH = ?',
        whereArgs: [hash],
        limit: 1,
      );

      if (existing.isNotEmpty) {
        // Asset already exists, return existing AID
        final existingAid = existing.first['AID'] as int;
        print(
          'Asset with hash $hash already exists (AID: $existingAid), reusing...',
        );
        return existingAid;
      }

      // Asset doesn't exist, insert new one
      final aid = await db.insert('ASSETS', {
        'TYPE': type,
        'MIMETYPE': mimetype,
        'FILENAME': filename,
        'DATA': data,
        'CREATED_AT': DateTime.now().millisecondsSinceEpoch,
      }, conflictAlgorithm: ConflictAlgorithm.replace);

      // Store the hash mapping
      await db.insert('ASSET_HASHES', {
        'HASH': hash,
        'AID': aid,
      }, conflictAlgorithm: ConflictAlgorithm.replace);

      print('Inserted new asset with hash $hash (AID: $aid)');
      return aid;
    });
  }

  static Future<void> clearAllStrokes() async {
    print("Clearing STROKES table");
    (await database).transaction((db) async {
      await db.execute('DELETE FROM POLYLINE_STROKES');
      await db.execute('DELETE FROM BCURVE_STROKES');
      await db.execute('DELETE FROM IMAGE_STROKES');
      await db.execute('DELETE FROM GENERIC_WIDGET_STROKES');
      await db.execute('DELETE FROM STROKES');
    });
  }

  // Insert a stroke based on its subclass type
  static Future<void> insertStrokeInTable(BaseStroke stroke) async {
    if (stroke.isTransient) {
      return;
    }

    return (await database).transaction((db) async {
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
        strokeData = await stroke.toDbRecord();
      } else if (stroke is GenericStrokeState) {
        type = 'GENERIC_WIDGET';
        table = 'GENERIC_WIDGET_STROKES';
        strokeData = await stroke.toDbRecord();
      } else {
        throw Exception('Unknown stroke subclass: ${stroke.runtimeType}');
      }

      // Check if stroke already exists for undo query generation
      final existingStroke = await db.query(
        'STROKES',
        where: 'SID = ?',
        whereArgs: [stroke.sid],
        limit: 1,
      );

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
      await db.execute(
        '''
      INSERT OR REPLACE INTO STROKES (TYPE, SID) VALUES (?, ?)
    ''',
        [type, stroke.sid],
      );

      // Use INSERT OR REPLACE for stroke type table
      final columns = strokeData.keys.join(', ');
      final placeholders = List.filled(strokeData.length, '?').join(', ');

      print('inserted ${stroke.runtimeType} [${stroke.sid}] in db');

      await db.execute('''
      INSERT OR REPLACE INTO $table ($columns) VALUES ($placeholders)
    ''', strokeData.values.toList());

      // Add to action log
      await _addToActionLog(
        db,
        undoQuery,
        redoQuery,
        associatedSids: [stroke.sid],
      );
    });
  }

  static Future<dynamic> _createGenericFromSubtype(
    String subtype,
    Map<String, dynamic> result,
  ) async {
    final typeMap = {'TEXT_WIDGET': TextWidgetStroke.fromDbRecordFn};
    if (!typeMap.containsKey(subtype)) {
      throw Exception('Unknown generic widget subtype: $subtype');
    }
    // print("${typeMa}")
    return (typeMap[subtype]!)(result);
  }

  // Retrieve a stroke by SID, switching on subclass type
  static Future<dynamic> retrieveStrokeFromTable(
    app_ctx.Context ctx,
    String sid,
  ) async {
    return (await database).transaction((db) async {
      final strokes = await db.query(
        'STROKES',
        where: 'SID = ?',
        whereArgs: [sid],
        limit: 1,
      );
      if (strokes.isEmpty) return null;
      final type = strokes.first['TYPE'];

      if (type == 'POLYLINE') {
        final result = await db.query(
          'POLYLINE_STROKES',
          where: 'SID = ?',
          whereArgs: [sid],
          limit: 1,
        );
        if (result.isNotEmpty) {
          return PolylineStroke.fromDbRecordFn(result.first);
        }
      } else if (type == 'BCURVE') {
        final result = await db.query(
          'BCURVE_STROKES',
          where: 'SID = ?',
          whereArgs: [sid],
          limit: 1,
        );
        if (result.isNotEmpty) return BStroke.fromDbRecordFn(result.first);
      } else if (type == 'IMAGE') {
        final result = await db.rawQuery(
          '''
        SELECT i.*, a.DATA AS IMAGE_DATA
        FROM IMAGE_STROKES i
        JOIN ASSETS a ON a.AID = i.ASSET_AID
        WHERE i.SID = ?
      ''',
          [sid],
        );
        if (result.isNotEmpty) return ImageStroke.fromDbRecordFn(result.first);
      } else if (type == 'GENERIC_WIDGET') {
        final result = await db.query(
          'GENERIC_WIDGET_STROKES',
          where: 'SID = ?',
          whereArgs: [sid],
          limit: 1,
        );
        if (result.isNotEmpty) {
          return _createGenericFromSubtype(
            result.first['SUB_TYPE'] as String,
            result.first,
          );
        }
      } else {
        throw Exception('Unknown stroke type: $type');
      }
      return null;
    });
  }

  // Update a stroke by SID, switching on subclass type
  static Future<int> updateStrokeInTable(String sid, dynamic stroke) async {
    return (await database).transaction((db) async {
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
      final currentData = await db.query(
        table,
        where: 'SID = ?',
        whereArgs: [sid],
        limit: 1,
      );

      String undoQuery =
          'DELETE FROM STROKES WHERE SID = \'$sid\''; // Default to delete if no previous data

      if (currentData.isNotEmpty) {
        // Create undo query to restore previous values
        final data = currentData.first;
        final columns = data.keys.join(', ');
        final values = data.values
            .map((v) {
              if (v is String) return '\'${v.replaceAll('\'', '\'\'')}\'';
              return v.toString();
            })
            .join(', ');
        undoQuery = 'INSERT OR REPLACE INTO $table ($columns) VALUES ($values)';
      }

      // Create redo query for current update
      final newData = await stroke.toDbRecord();
      final newColumns = newData.keys.join(', ');
      final newValues = newData.values
          .map((v) {
            if (v is String) return '\'${v.replaceAll('\'', '\'\'')}\'';
            return v.toString();
          })
          .join(', ');
      final redoQuery =
          'INSERT OR REPLACE INTO $table ($newColumns) VALUES ($newValues)';

      final result = await db.update(
        table,
        newData,
        where: 'SID = ?',
        whereArgs: [sid],
      );

      // Add to action log
      await _addToActionLog(db, undoQuery, redoQuery, associatedSids: [sid]);

      return result;
    });
  }

  // Delete a stroke by SID with action logging
  static Future<bool> deleteStroke(String sid) async {
    // final db = await database;
    return (await database).transaction((db) async {
      // Get stroke type and data for undo
      final strokeInfo = await db.query(
        'STROKES',
        where: 'SID = ?',
        whereArgs: [sid],
        limit: 1,
      );
      if (strokeInfo.isEmpty) return false;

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
        final strokeData = await db.query(
          table,
          where: 'SID = ?',
          whereArgs: [sid],
          limit: 1,
        );

        if (strokeData.isNotEmpty) {
          final data = strokeData.first;
          final columns = data.keys.join(', ');
          final values = data.values
              .map((v) {
                if (v is String) return '\'${v.replaceAll('\'', '\'\'')}\'';
                return v.toString();
              })
              .join(', ');

          // Create undo query to restore the deleted stroke
          final undoQuery =
              'INSERT OR REPLACE INTO STROKES (TYPE, SID) VALUES (\'$type\', \'$sid\'); INSERT OR REPLACE INTO $table ($columns) VALUES ($values)';
          final redoQuery = 'DELETE FROM STROKES WHERE SID = \'$sid\'';

          // Delete the stroke
          final result = await db.delete(
            'STROKES',
            where: 'SID = ?',
            whereArgs: [sid],
          );

          // Add to action log
          await _addToActionLog(
            db,
            undoQuery,
            redoQuery,
            associatedSids: [sid],
          );

          return result == 0;
        } else {
          return true;
        }
      } else {
        return false;
      }
    });
  }

  static Future<bool> verifyStroke(String sid) async {
    final db = await database;
    final res = await db.query(
      'STROKES',
      where: 'SID = ?',
      whereArgs: [sid],
      limit: 1,
    );
    return res.isNotEmpty;
  }

  // Retrieve all strokes within a bounding box area
  static Future<List<dynamic>> retrieveStrokesInBounds(
    double left,
    double top,
    double width,
    double height,
  ) async {
    final db = await database;
    final List<dynamic> loadedStrokes = [];

    final double right = left + width;
    final double bottom = top + height;

    // Single query using UNION ALL to get all stroke types that intersect with the bounding box
    final results = await db.rawQuery(
      '''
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
    ''',
      [
        right, left, bottom, top, // POLYLINE_STROKES params
        right, left, bottom, top, // BCURVE_STROKES params
        right, left, bottom, top, // IMAGE_STROKES params
        right, left, bottom, top, // GENERIC_WIDGET_STROKES params
      ],
    );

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
          stroke = await _createGenericFromSubtype(
            result['SUB_TYPE'] as String,
            result,
          );
        }
      } catch (err, st) {
        print(
          'Error creating stroke from DB record: $err [for type $strokeType]',
        );
        print(st);
        continue; // Skip this stroke if there's an error
      }

      if (stroke != null) {
        loadedStrokes.add(stroke);
      }
    }

    return loadedStrokes;
  }

  static Future<dynamic> getAsset({
    int? aid,
    String? type,
    String? mimetype,
    bool single = false,
  }) async {
    final db = await database;

    if (aid != null) {
      final res = await db.query(
        'ASSETS',
        where: 'AID = ?',
        whereArgs: [aid],
        limit: 1,
      );
      return res.isNotEmpty ? res.first : null;
    }

    final where = [
      if (type != null) 'TYPE = ?',
      if (mimetype != null) 'MIMETYPE = ?',
    ].join(' AND ');

    final args = [if (type != null) type, if (mimetype != null) mimetype];

    final res = await db.query(
      'ASSETS',
      where: where.isEmpty ? null : where,
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'CREATED_AT DESC',
    );

    return single ? (res.isNotEmpty ? res.first : null) : res;
  }

  static Future<int> deleteAsset(int aid) async {
    final db = await database;
    return await db.delete('ASSETS', where: 'AID = ?', whereArgs: [aid]);
  }

  // Action Log Management for Undo/Redo functionality
  static Future<void> _addToActionLog(
    DatabaseExecutor db,
    String undoQuery,
    String redoQuery, {
    List<String> associatedSids = const [],
  }) async {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final sidsString = associatedSids.join(',');

    // Insert the new action
    await db.execute(
      '''
      INSERT INTO ACTION_LOG (UNDO_QUERY, REDO_QUERY, ASSOCIATED_SIDS, TIMESTAMP) VALUES (?, ?, ?, ?)
    ''',
      [undoQuery, redoQuery, sidsString, timestamp],
    );
  }

  void _cleanActionLog({all = false}) async {
    final db = await database;

    if (all) {
      await db.execute('DELETE FROM ACTION_LOG');
      return;
    }
    // Check if we have more than 100 entries
    final countResult = await db.rawQuery(
      'SELECT COUNT(*) as count FROM ACTION_LOG',
    );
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

  static Future<Map<String, String>?> getLatestAction() async {
    final db = await database;
    final results = await db.query('ACTION_LOG', orderBy: 'ID DESC', limit: 1);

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

  // Public Undo/Redo Methods
  static Future<bool> undoLastAction() async {
    final db = await database;
    final action = await getLatestAction();

    if (action == null) return false;

    try {
      // Execute the undo query
      await db.execute(action['undo']!);

      // Remove this action from the log since it's been undone
      // await removeLatestAction();

      print('Undid action: ${action['undo']}');
      return true;
    } catch (e) {
      print('Error during undo: $e');
      return false;
    }
  }

  static Future<bool> redoLatestAction() async {
    final db = await database;
    final action = await getLatestAction();

    if (action == null) return false;

    try {
      // Execute the redo query
      await db.execute(action['redo']!);

      print('Redid action: ${action['redo']}');
      return true;
    } catch (e) {
      print('Error during redo: $e');
      return false;
    }
  }
}
