import 'package:sqflite/sqflite.dart';
import 'package:interface_stage/core/services/database_provider.dart';

import '../models/referentiel_model.dart';

class ReferentielLocalDataSource {
  static const String _tableName = 'referentiel_entries';

  Database? _database;

  Future<List<ReferentielModel>> fetchItems(String model) async {
    final Database database = await _openDatabase();
    final List<Map<String, Object?>> rows = await database.query(
      _tableName,
      where: 'model = ?',
      whereArgs: <Object?>[model],
      orderBy: 'label COLLATE NOCASE ASC',
    );

    return rows.map(ReferentielModel.fromDb).toList();
  }

  Future<void> saveItems({
    required String model,
    required List<ReferentielModel> items,
    String? centerDisplayName,
    String? authToken,
  }) async {
    final Database database = await _openDatabase();
    await database.transaction((Transaction transaction) async {
      await transaction.delete(
        _tableName,
        where: 'model = ?',
        whereArgs: <Object?>[model],
      );

      for (final ReferentielModel item in items) {
        await transaction.insert(
          _tableName,
          item.toDb(
            model: model,
            centerDisplayName: centerDisplayName,
            authToken: authToken,
          ),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<Database> _openDatabase() async {
    if (_database != null) return _database!;
    _database = await DatabaseProvider.openAppDatabase();
    return _database!;
  }
}
