import 'package:flutter/material.dart';
import 'package:interface_stage/features/prestations/data/prestation_model.dart';
import 'package:interface_stage/features/prestations/data/prestations_local_data_source.dart';

class PrestationsPage extends StatefulWidget {
  const PrestationsPage({super.key});

  @override
  State<PrestationsPage> createState() => _PrestationsPageState();
}

class _PrestationsPageState extends State<PrestationsPage> {
  late Future<List<PrestationModel>> _prestationsFuture;
  final PrestationsLocalDataSource _dataSource = PrestationsLocalDataSource();

  @override
  void initState() {
    super.initState();
    _prestationsFuture = _loadPrestations();
  }

  Future<List<PrestationModel>> _loadPrestations() async {
    return _dataSource.fetchPrestations();
  }

  Future<void> _refresh() async {
    setState(() {
      _prestationsFuture = _loadPrestations();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Prestations enregistrées')),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<List<PrestationModel>>(
          future: _prestationsFuture,
          builder: (BuildContext context,
              AsyncSnapshot<List<PrestationModel>> snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Erreur de chargement des prestations : ${snapshot.error}',
                  ),
                ),
              );
            }
            final List<PrestationModel> prestations =
                snapshot.data ?? <PrestationModel>[];
            if (prestations.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 80),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: Text(
                      'Aucune prestation enregistrée. Effectuez d\'abord une extraction et sélectionnez des actes, cim_10, radio, pharmacie ou labo.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: prestations.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (BuildContext context, int index) {
                final PrestationModel item = prestations[index];
                return Card(
                  child: ListTile(
                    title: Text(item.patientLastName?.isNotEmpty == true
                        ? '${item.patientFirstName ?? ''} ${item.patientLastName ?? ''}'
                            .trim()
                        : 'Patient inconnu'),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (item.centerDisplayName?.isNotEmpty == true)
                          Text('Centre : ${item.centerDisplayName}'),
                        if (item.createdAt.isNotEmpty)
                          Text('Créé le : ${item.createdAt}'),
                        Text(
                            'Actes : ${item.actes?.length ?? 0}, CIM10 : ${item.cim10?.length ?? 0}, radio : ${item.radio?.length ?? 0}, pharmacie : ${item.pharmacie?.length ?? 0}, labo : ${item.labo?.length ?? 0}'),
                      ],
                    ),
                    isThreeLine: true,
                    onTap: () => _showDetails(item),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  void _showDetails(PrestationModel prestation) {
    showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Détails de la prestation'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (prestation.centerDisplayName?.isNotEmpty == true)
                Text('Centre : ${prestation.centerDisplayName}'),
              if (prestation.patientCardId?.isNotEmpty == true)
                Text('Carte patient : ${prestation.patientCardId}'),
              if (prestation.patientFirstName?.isNotEmpty == true ||
                  prestation.patientLastName?.isNotEmpty == true)
                Text(
                    'Patient : ${prestation.patientFirstName ?? ''} ${prestation.patientLastName ?? ''}'
                        .trim()),
              if (prestation.patientPhone?.isNotEmpty == true)
                Text('Téléphone : ${prestation.patientPhone}'),
              const SizedBox(height: 12),
              Text('Actes : ${prestation.actes?.join(', ') ?? ''}'),
              Text('CIM10 : ${prestation.cim10?.join(', ') ?? ''}'),
              Text('Pharmacie : ${prestation.pharmacie?.join(', ') ?? ''}'),
              Text('Labo : ${prestation.labo?.join(', ') ?? ''}'),
              Text('Radio : ${prestation.radio?.join(', ') ?? ''}'),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }
}
