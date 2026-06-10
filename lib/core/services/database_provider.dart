import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class DatabaseProvider {
  static const String _databaseName = 'interface_stage.db';
  static Database? _database;

  static Future<Database> openAppDatabase() async {
    if (_database != null) return _database!;

    final String databasesPath = await getDatabasesPath();
    final String databasePath = p.join(databasesPath, _databaseName);

    final Database database = await openDatabase(
      databasePath,
      version: 1,
      onCreate: (Database db, int version) async {
        await db.execute('''
          CREATE TABLE IF NOT EXISTS referentiel_entries (
            model TEXT NOT NULL,
            item_id INTEGER NOT NULL,
            code TEXT NOT NULL,
            label TEXT NOT NULL,
            category TEXT NOT NULL,
            is_active INTEGER NOT NULL,
            is_cs INTEGER NOT NULL,
            is_hz INTEGER NOT NULL,
            is_chd INTEGER NOT NULL,
            is_chud INTEGER NOT NULL,
            center_display_name TEXT,
            auth_token TEXT,
            synced_at TEXT NOT NULL,
            PRIMARY KEY (model, item_id)
          )
        ''');

        await db.execute('''
          CREATE TABLE IF NOT EXISTS hospitalisation_records (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            created_at TEXT NOT NULL,
            center_display_name TEXT,
            auth_token TEXT,
            patient_card_id TEXT,
            patient_first_name TEXT,
            patient_last_name TEXT,
            patient_birth_date TEXT,
            patient_gender TEXT,
            patient_country TEXT,
            patient_address TEXT,
            patient_phone TEXT,
            date_debut TEXT,
            date_fin TEXT,
            medecin TEXT,
            anesthesiste TEXT,
            affections TEXT,
            actes TEXT,
            medicaments TEXT,
            analyses TEXT,
            imageries TEXT,
            prestation_id TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE IF NOT EXISTS prestations (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            created_at TEXT NOT NULL,
            center_display_name TEXT,
            auth_token TEXT,
            patient_card_id TEXT,
            patient_first_name TEXT,
            patient_last_name TEXT,
            patient_birth_date TEXT,
            patient_gender TEXT,
            patient_country TEXT,
            patient_address TEXT,
            patient_phone TEXT,
            actes TEXT,
            cim10 TEXT,
            pharmacie TEXT,
            labo TEXT,
            radio TEXT,
            hospitalisation_record_id INTEGER,
            prestation_id TEXT
          )
        ''');
      },
      onOpen: (Database db) async {
        try {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS referentiel_entries (
              model TEXT NOT NULL,
              item_id INTEGER NOT NULL,
              code TEXT NOT NULL,
              label TEXT NOT NULL,
              category TEXT NOT NULL,
              is_active INTEGER NOT NULL,
              is_cs INTEGER NOT NULL,
              is_hz INTEGER NOT NULL,
              is_chd INTEGER NOT NULL,
              is_chud INTEGER NOT NULL,
              center_display_name TEXT,
              auth_token TEXT,
              synced_at TEXT NOT NULL,
              PRIMARY KEY (model, item_id)
            )
          ''');
        } catch (_) {
          // ignore
        }

        try {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS hospitalisation_records (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              created_at TEXT NOT NULL,
              center_display_name TEXT,
              auth_token TEXT,
              patient_card_id TEXT,
              patient_first_name TEXT,
              patient_last_name TEXT,
              patient_birth_date TEXT,
              patient_gender TEXT,
              patient_country TEXT,
              patient_address TEXT,
              patient_phone TEXT,
              date_debut TEXT,
              date_fin TEXT,
              medecin TEXT,
              anesthesiste TEXT,
              affections TEXT,
              actes TEXT,
              medicaments TEXT,
              analyses TEXT,
              imageries TEXT,
              prestation_id TEXT
            )
          ''');
        } catch (_) {
          // ignore
        }

        try {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS prestations (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              created_at TEXT NOT NULL,
              center_display_name TEXT,
              auth_token TEXT,
              patient_card_id TEXT,
              patient_first_name TEXT,
              patient_last_name TEXT,
              patient_birth_date TEXT,
              patient_gender TEXT,
              patient_country TEXT,
              patient_address TEXT,
              patient_phone TEXT,
              actes TEXT,
              cim10 TEXT,
              pharmacie TEXT,
              labo TEXT,
              radio TEXT,
              hospitalisation_record_id INTEGER,
              prestation_id TEXT
            )
          ''');
        } catch (_) {
          // ignore
        }

        try {
          final List<Map<String, Object?>> referentielInfo =
              await db.rawQuery("PRAGMA table_info('referentiel_entries')");
          final bool hasCenterDisplayName = referentielInfo.any((row) =>
              (row['name'] as String?)?.toLowerCase() == 'center_display_name');
          final bool hasAuthToken = referentielInfo.any(
              (row) => (row['name'] as String?)?.toLowerCase() == 'auth_token');
          if (!hasCenterDisplayName) {
            await db.execute(
                "ALTER TABLE referentiel_entries ADD COLUMN center_display_name TEXT");
          }
          if (!hasAuthToken) {
            await db.execute(
                "ALTER TABLE referentiel_entries ADD COLUMN auth_token TEXT");
          }
        } catch (_) {
          // ignore
        }

        try {
          final List<Map<String, Object?>> prestationInfo =
              await db.rawQuery("PRAGMA table_info('prestations')");
          final bool hasCenterDisplayName = prestationInfo.any((row) =>
              (row['name'] as String?)?.toLowerCase() == 'center_display_name');
          final bool hasAuthToken = prestationInfo.any(
              (row) => (row['name'] as String?)?.toLowerCase() == 'auth_token');
          final bool hasHospitalisationRecordId = prestationInfo.any((row) =>
              (row['name'] as String?)?.toLowerCase() ==
              'hospitalisation_record_id');
          final bool hasPrestationId = prestationInfo.any((row) =>
              (row['name'] as String?)?.toLowerCase() == 'prestation_id');
          if (!hasCenterDisplayName) {
            await db.execute(
                "ALTER TABLE prestations ADD COLUMN center_display_name TEXT");
          }
          if (!hasAuthToken) {
            await db
                .execute("ALTER TABLE prestations ADD COLUMN auth_token TEXT");
          }
          if (!hasHospitalisationRecordId) {
            await db.execute(
                "ALTER TABLE prestations ADD COLUMN hospitalisation_record_id INTEGER");
          }
          if (!hasPrestationId) {
            await db.execute(
                "ALTER TABLE prestations ADD COLUMN prestation_id TEXT");
          }
        } catch (_) {
          // ignore
        }

        try {
          final List<Map<String, Object?>> info =
              await db.rawQuery("PRAGMA table_info('hospitalisation_records')");
          final bool hasPrestationId = info.any((row) =>
              (row['name'] as String?)?.toLowerCase() == 'prestation_id');
          final bool hasCenterDisplayName = info.any((row) =>
              (row['name'] as String?)?.toLowerCase() == 'center_display_name');
          final bool hasAuthToken = info.any(
              (row) => (row['name'] as String?)?.toLowerCase() == 'auth_token');
          if (!hasPrestationId) {
            await db.execute(
                "ALTER TABLE hospitalisation_records ADD COLUMN prestation_id TEXT");
          }
          if (!hasCenterDisplayName) {
            await db.execute(
                "ALTER TABLE hospitalisation_records ADD COLUMN center_display_name TEXT");
          }
          if (!hasAuthToken) {
            await db.execute(
                "ALTER TABLE hospitalisation_records ADD COLUMN auth_token TEXT");
          }
        } catch (_) {
          // ignore
        }
      },
    );

    _database = database;
    return database;
  }
}
