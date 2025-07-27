import 'dart:io';
import 'package:memoria/ctx.dart' as app_ctx;
import 'package:memoria/strokes/generic_stroke.dart';
import 'package:memoria/strokes/image.dart';
import 'package:memoria/strokes/polyline.dart';
import 'package:memoria/strokes/stroke.dart';
import 'package:memoria/strokes/text_widget_stroke.dart';
import 'package:memoria/strokes/widget_stroke.dart';
import 'package:memoria/utils/bin.dart' show BinaryUtils;
import 'package:sqflite/sqflite.dart';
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
      version: 2, // Bumped version for migration
      onOpen: (db) => _createTables(db, 2),
      onConfigure: (db) async {
        // Enable foreign key constraints
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _migrateV1toV2(db);
        }
      },
    );
  }

  static Future<void> _createTables(Database db, int version) async {
    // Create ASSETS table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ASSETS (
        AID INTEGER PRIMARY KEY AUTOINCREMENT,
        TYPE TEXT NOT NULL,
        DATA BLOB NOT NULL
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
  }

  static Future<void> _migrateV1toV2(Database db) async {
    // Migration from v1 to v2
    // 1. Create ASSETS table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ASSETS (
        AID INTEGER PRIMARY KEY AUTOINCREMENT,
        TYPE TEXT NOT NULL,
        DATA BLOB NOT NULL
      )
    ''');

    // 2. Create new IMAGE_STROKES table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS IMAGE_STROKES_V2 (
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

    // 3. Migrate existing IMAGE_STROKES data
    final oldImages = await db.query('IMAGE_STROKES');
    for (final row in oldImages) {
      final aid = await db.insert('ASSETS', {
        'TYPE': 'IMAGE',
        'DATA': row['IMAGE_DATA'],
      });
      await db.insert('IMAGE_STROKES_V2', {
        'SID': row['SID'],
        'TRANSFORMATION_MATRIX': row['TRANSFORMATION_MATRIX'],
        'BOUNDING_BOX': row['BOUNDING_BOX'],
        'BOUNDING_BOX_TOP': row['BOUNDING_BOX_TOP'],
        'BOUNDING_BOX_LEFT': row['BOUNDING_BOX_LEFT'],
        'BOUNDING_BOX_WIDTH': row['BOUNDING_BOX_WIDTH'],
        'BOUNDING_BOX_HEIGHT': row['BOUNDING_BOX_HEIGHT'],
        'ASSET_AID': aid,
      });
    }

    // 4. Clean up old tables
    await db.execute('DROP TABLE IMAGE_STROKES');
    await db.execute('ALTER TABLE IMAGE_STROKES_V2 RENAME TO IMAGE_STROKES');
  }

  // Helper: insert an asset and return its AID
  static Future<int> _insertAsset(Database db, String type, List<int> data) async {
    return await db.insert(
      'ASSETS',
      {'TYPE': type, 'DATA': data},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // Insert a stroke based on its subclass type
  static Future<void> insertStrokeInTable(BaseStroke stroke) async {
    final db = await database;
    String? type;
    String? table;
    Map<String, dynamic> strokeData;

    if (stroke is PolylineStroke) {
      type = 'POLYLINE';
      table = 'POLYLINE_STROKES';
      strokeData = await stroke.toDbRecord();
    } else if (stroke is ImageStroke) {
      type = 'IMAGE';
      table = 'IMAGE_STROKES';

      // Split IMAGE_DATA out
      final raw = await stroke.toDbRecord();
      final aid = await _insertAsset(db, 'IMAGE', raw['IMAGE_DATA']);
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
  }

  static Future<dynamic> _createGenericFromSubtype(String subtype, Map<String, dynamic> result) async {
    final typeMap = {
      'TEXT_WIDGET': TextWidgetStroke.fromDbRecord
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
      if (result.isNotEmpty) return PolylineStroke.fromDbRecord(result.first);
    } else if (type == 'IMAGE') {
      final result = await db.rawQuery('''
        SELECT i.*, a.DATA AS IMAGE_DATA
        FROM IMAGE_STROKES i
        JOIN ASSETS a ON a.AID = i.ASSET_AID
        WHERE i.SID = ?
      ''', [sid]);
      if (result.isNotEmpty) return ImageStroke.fromDbRecord(result.first);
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
    } else if (stroke is ImageStroke) {
      table = 'IMAGE_STROKES';
    } else if (stroke is TextWidgetStroke) {
      table = 'TEXT_STROKES';
    } else {
      throw Exception('Unknown stroke subclass: ${stroke.runtimeType}');
    }

    return await db.update(
      table,
      await stroke.toDbRecord(),
      where: 'SID = ?',
      whereArgs: [sid],
    );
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
             NULL as WIDGET_STATE, NULL as SUB_TYPE
      FROM POLYLINE_STROKES 
      WHERE BOUNDING_BOX_LEFT < ? AND (BOUNDING_BOX_LEFT + BOUNDING_BOX_WIDTH) > ? AND
            BOUNDING_BOX_TOP < ? AND (BOUNDING_BOX_TOP + BOUNDING_BOX_HEIGHT) > ?
      
      UNION ALL
      
      SELECT i.SID, 'IMAGE' as STROKE_TYPE, i.TRANSFORMATION_MATRIX, i.BOUNDING_BOX_TOP, i.BOUNDING_BOX_LEFT,
             i.BOUNDING_BOX_WIDTH, i.BOUNDING_BOX_HEIGHT, i.BOUNDING_BOX, NULL as STROKE_WIDTH, NULL as COLOR, NULL as POINTS,
             a.DATA as IMAGE_DATA, NULL as WIDGET_STATE, NULL as SUB_TYPE
      FROM IMAGE_STROKES i
      JOIN ASSETS a ON a.AID = i.ASSET_AID
      WHERE i.BOUNDING_BOX_LEFT < ? AND (i.BOUNDING_BOX_LEFT + i.BOUNDING_BOX_WIDTH) > ? AND
            i.BOUNDING_BOX_TOP < ? AND (i.BOUNDING_BOX_TOP + i.BOUNDING_BOX_HEIGHT) > ?
      
      UNION ALL
      
      SELECT SID, 'GENERIC_WIDGET' as STROKE_TYPE, TRANSFORMATION_MATRIX, BOUNDING_BOX_TOP, BOUNDING_BOX_LEFT,
             BOUNDING_BOX_WIDTH, BOUNDING_BOX_HEIGHT, BOUNDING_BOX, NULL as STROKE_WIDTH, NULL as COLOR, NULL as POINTS,
             NULL as IMAGE_DATA, WIDGET_STATE, SUB_TYPE
      FROM GENERIC_WIDGET_STROKES
      WHERE BOUNDING_BOX_LEFT < ? AND (BOUNDING_BOX_LEFT + BOUNDING_BOX_WIDTH) > ? AND
            BOUNDING_BOX_TOP < ? AND (BOUNDING_BOX_TOP + BOUNDING_BOX_HEIGHT) > ?
    ''', [
      right, left, bottom, top,  // POLYLINE_STROKES params
      right, left, bottom, top,  // IMAGE_STROKES params  
      right, left, bottom, top,  // GENERIC_WIDGET_STROKES params
    ]);
    
    for (final result in results) {
      dynamic stroke;
      final String strokeType = result['STROKE_TYPE'] as String;
      print('Found stroke of type $strokeType with SID ${result['SID']}');

      try {
        if (strokeType == 'POLYLINE') {
          stroke = await PolylineStroke.fromDbRecord(result);
        } else if (strokeType == 'IMAGE') {
          stroke = await ImageStroke.fromDbRecord(result);
        } else if (strokeType == 'GENERIC_WIDGET') {
          print(result);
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
}