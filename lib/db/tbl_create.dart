import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class TableManagement {
  static Future<void> createTables(Database db, int version) async {
    // Create ACTION_LOG table for undo/redo functionality
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ACTION_LOG (
        ID INTEGER PRIMARY KEY AUTOINCREMENT,
        UNDO_QUERY TEXT NOT NULL,
        REDO_QUERY TEXT NOT NULL,
        ASSOCIATED_SIDS TEXT NOT NULL DEFAULT '',
        TIMESTAMP INTEGER NOT NULL
      )
    ''');

    // Create ASSET_HASHES table for deduplication
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ASSET_HASHES (
        HASH TEXT PRIMARY KEY NOT NULL,
        AID INTEGER NOT NULL,
        FOREIGN KEY (AID) REFERENCES ASSETS (AID) ON DELETE CASCADE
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
      REPLACES_SID TEXT NOT NULL,
      COLOR INTEGER NOT NULL,
      BEZIER_POINTS BLOB NOT NULL,
      FOREIGN KEY (SID) REFERENCES STROKES (SID) ON DELETE CASCADE
      )
    ''');

    // Create indexes for better query performance
    await _createIndexes(db);
  }

  static Future<void> _createIndexes(Database db) async {
    // Indexes for STROKES table
    await db.execute('CREATE INDEX IF NOT EXISTS idx_strokes_sid ON STROKES (SID)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_strokes_type ON STROKES (TYPE)');

    // Indexes for POLYLINE_STROKES table
    await db.execute('CREATE INDEX IF NOT EXISTS idx_polyline_sid ON POLYLINE_STROKES (SID)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_polyline_bounds ON POLYLINE_STROKES (BOUNDING_BOX_LEFT, BOUNDING_BOX_TOP, BOUNDING_BOX_WIDTH, BOUNDING_BOX_HEIGHT)');

    // Indexes for IMAGE_STROKES table
    await db.execute('CREATE INDEX IF NOT EXISTS idx_image_sid ON IMAGE_STROKES (SID)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_image_asset_aid ON IMAGE_STROKES (ASSET_AID)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_image_bounds ON IMAGE_STROKES (BOUNDING_BOX_LEFT, BOUNDING_BOX_TOP, BOUNDING_BOX_WIDTH, BOUNDING_BOX_HEIGHT)');

    // Indexes for GENERIC_WIDGET_STROKES table
    await db.execute('CREATE INDEX IF NOT EXISTS idx_widget_sid ON GENERIC_WIDGET_STROKES (SID)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_widget_subtype ON GENERIC_WIDGET_STROKES (SUB_TYPE)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_widget_bounds ON GENERIC_WIDGET_STROKES (BOUNDING_BOX_LEFT, BOUNDING_BOX_TOP, BOUNDING_BOX_WIDTH, BOUNDING_BOX_HEIGHT)');

    // Indexes for BCURVE_STROKES table
    await db.execute('CREATE INDEX IF NOT EXISTS idx_bcurve_sid ON BCURVE_STROKES (SID)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_bcurve_bounds ON BCURVE_STROKES (BOUNDING_BOX_LEFT, BOUNDING_BOX_TOP, BOUNDING_BOX_WIDTH, BOUNDING_BOX_HEIGHT)');

    // Indexes for ASSETS table
    await db.execute('CREATE INDEX IF NOT EXISTS idx_assets_aid ON ASSETS (AID)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_assets_type ON ASSETS (TYPE)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_assets_mimetype ON ASSETS (MIMETYPE)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_assets_created_at ON ASSETS (CREATED_AT)');

    // Indexes for ACTION_LOG table
    await db.execute('CREATE INDEX IF NOT EXISTS idx_action_log_id ON ACTION_LOG (ID)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_action_log_timestamp ON ACTION_LOG (TIMESTAMP)');

    // Indexes for ASSET_HASHES table
    await db.execute('CREATE INDEX IF NOT EXISTS idx_asset_hashes_hash ON ASSET_HASHES (HASH)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_asset_hashes_aid ON ASSET_HASHES (AID)');
  }
}
