import 'package:interface_stage/core/session/user_session.dart';

import '../../domain/entities/referentiel_entry.dart';
import '../../domain/repositories/referentiel_repository.dart';
import '../datasources/referentiel_local_data_source.dart';
import '../datasources/referentiel_remote_data_source.dart';
import '../models/referentiel_model.dart';

class ReferentielRepositoryImpl implements ReferentielRepository {
  ReferentielRepositoryImpl(
    this._remoteDataSource,
    this._localDataSource,
  );

  final ReferentielRemoteDataSource _remoteDataSource;
  final ReferentielLocalDataSource _localDataSource;

  @override
  Future<List<ReferentielEntry>> fetchItems(
    String model, {
    bool filterByStructure = true,
  }) async {
    final String? token = UserSession.authToken.value;
    List<ReferentielEntry> items;

    if (token == null || token.trim().isEmpty) {
      items = await _localDataSource.fetchItems(model);
      if (items.isEmpty) {
        throw Exception(
          'Aucun token disponible. Veuillez scanner le QR code avant de charger le referentiel.',
        );
      }
    } else {
      try {
        final List<ReferentielModel> remoteItems =
            await _remoteDataSource.fetchItems(
          token: token,
          model: model,
        );
        await _localDataSource.saveItems(
          model: model,
          items: remoteItems,
          centerDisplayName: UserSession.displayName.value,
          authToken: token,
        );
        items = remoteItems;
      } catch (_) {
        items = await _localDataSource.fetchItems(model);
        if (items.isEmpty) {
          rethrow;
        }
      }
    }

    return _filterAndSortItems(
      items,
      filterByStructure: filterByStructure,
    );
  }

  @override
  Future<List<ReferentielEntry>> fetchCim10() {
    return fetchItems('Cim_10', filterByStructure: false);
  }

  @override
  Future<List<ReferentielEntry>> fetchProductsByCategory(
      String category) async {
    final String normalizedCategory = normalizeCategory(category);
    final List<ReferentielEntry> products = await fetchItems('Product');
    return products
        .where(
          (ReferentielEntry item) =>
              normalizeCategory(item.category) == normalizedCategory,
        )
        .toList();
  }

  List<ReferentielEntry> _filterAndSortItems(
    List<ReferentielEntry> items, {
    required bool filterByStructure,
  }) {
    final String? structureType = UserSession.structureType.value;
    return items
        .where(
          (ReferentielEntry item) =>
              item.isActive &&
              (!filterByStructure || item.matchesStructure(structureType)),
        )
        .toList()
      ..sort(
        (ReferentielEntry a, ReferentielEntry b) => a.displayLabel
            .toLowerCase()
            .compareTo(b.displayLabel.toLowerCase()),
      );
  }

  static String normalizeCategory(String category) {
    return category.trim().toUpperCase().replaceAll(' ', '');
  }
}
