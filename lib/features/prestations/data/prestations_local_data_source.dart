import 'package:interface_stage/core/services/database_provider.dart';
import 'package:sqflite/sqflite.dart';

import 'prestation_model.dart';

class PrestationsLocalDataSource {
  Future<int> savePrestation({
    required PrestationModel prestation,
  }) async {
    final Database db = await DatabaseProvider.openAppDatabase();

    final List<Map<String, Object?>> existing = await db.query(
      'prestations',
      where: 'hospitalisation_record_id = ?',
      whereArgs: <Object?>[prestation.hospitalisationRecordId],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      final int id = (existing.first['id'] as int?) ?? 0;
      await db.update(
        'prestations',
        prestation.toDb(),
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      return id;
    }

    return await db.insert(
      'prestations',
      prestation.toDb(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<PrestationModel>> fetchPrestations() async {
    final Database db = await DatabaseProvider.openAppDatabase();
    final List<Map<String, Object?>> rows = await db.query(
      'prestations',
      orderBy: 'created_at DESC',
    );
    return rows.map(PrestationModel.fromDb).toList();
  }
}
