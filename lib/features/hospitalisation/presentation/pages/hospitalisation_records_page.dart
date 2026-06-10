import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:interface_stage/core/services/database_provider.dart';

class HospitalisationRecordsPage extends StatefulWidget {
  const HospitalisationRecordsPage({super.key});

  @override
  State<HospitalisationRecordsPage> createState() =>
      _HospitalisationRecordsPageState();
}

class _HospitalisationRecordsPageState
    extends State<HospitalisationRecordsPage> {
  late Future<List<HospitalisationRecord>> _recordsFuture;

  @override
  void initState() {
    super.initState();
    _recordsFuture = _fetchRecords();
  }

  Future<Database> _openHospitalisationDatabase() async {
    return DatabaseProvider.openAppDatabase();
  }

  Future<List<HospitalisationRecord>> _fetchRecords() async {
    final Database db = await _openHospitalisationDatabase();
    final List<Map<String, Object?>> rows = await db.query(
      'hospitalisation_records',
      orderBy: 'created_at DESC',
    );
    return rows.map(HospitalisationRecord.fromDb).toList();
  }

  Future<void> _refresh() async {
    setState(() {
      _recordsFuture = _fetchRecords();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Enregistrements hospitalisation'),
      ),
      body: FutureBuilder<List<HospitalisationRecord>>(
        future: _recordsFuture,
        builder: (BuildContext context,
            AsyncSnapshot<List<HospitalisationRecord>> snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                    'Erreur de lecture des enregistrements : ${snapshot.error}'),
              ),
            );
          }
          final List<HospitalisationRecord> records =
              snapshot.data ?? <HospitalisationRecord>[];
          if (records.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(Icons.history, size: 48, color: Colors.grey),
                    SizedBox(height: 16),
                    Text('Aucun enregistrement trouvé.',
                        textAlign: TextAlign.center),
                  ],
                ),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: records.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (BuildContext context, int index) {
                final HospitalisationRecord record = records[index];
                return ListTile(
                  title: Text(record.patientName.isEmpty
                      ? 'Patient inconnu'
                      : record.patientName),
                  subtitle: Text(record.summary),
                  isThreeLine: true,
                  trailing: Text(record.createdAtFormatted),
                  onTap: () => _showRecordDetail(record),
                );
              },
            ),
          );
        },
      ),
    );
  }

  void _showRecordDetail(HospitalisationRecord record) {
    showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Détails de l’enregistrement'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildDetailRow('Patient', record.patientName),
                _buildDetailRow('Date de naissance', record.patientBirthDate),
                _buildDetailRow('Genre', record.patientGender),
                _buildDetailRow('Pays', record.patientCountry),
                _buildDetailRow('Adresse', record.patientAddress),
                _buildDetailRow('Téléphone', record.patientPhone),
                _buildDetailRow('Date début', record.dateDebut),
                _buildDetailRow('Date fin', record.dateFin),
                _buildDetailRow('Médecin', record.medecin),
                _buildDetailRow('Anesthésiste', record.anesthesiste),
                _buildDetailRow('Affections', record.affections.join(', ')),
                _buildDetailRow('Actes', record.actes.join(', ')),
                _buildDetailRow('Médicaments', record.medicaments.join(', ')),
                _buildDetailRow('Analyses', record.analyses.join(', ')),
                _buildDetailRow('Imageries', record.imageries.join(', ')),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Fermer'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: RichText(
        text: TextSpan(
          style: const TextStyle(color: Colors.black87, fontSize: 13),
          children: [
            TextSpan(
                text: '$label : ',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            TextSpan(text: value.isEmpty ? '-' : value),
          ],
        ),
      ),
    );
  }
}

class HospitalisationRecord {
  HospitalisationRecord({
    required this.id,
    required this.createdAt,
    required this.patientCardId,
    required this.patientFirstName,
    required this.patientLastName,
    required this.patientBirthDate,
    required this.patientGender,
    required this.patientCountry,
    required this.patientAddress,
    required this.patientPhone,
    required this.dateDebut,
    required this.dateFin,
    required this.medecin,
    required this.anesthesiste,
    required this.affections,
    required this.actes,
    required this.medicaments,
    required this.analyses,
    required this.imageries,
    this.prestationId,
  });

  final int id;
  final String createdAt;
  final String patientCardId;
  final String patientFirstName;
  final String patientLastName;
  final String patientBirthDate;
  final String patientGender;
  final String patientCountry;
  final String patientAddress;
  final String patientPhone;
  final String dateDebut;
  final String dateFin;
  final String medecin;
  final String anesthesiste;
  final List<String> affections;
  final List<String> actes;
  final List<String> medicaments;
  final List<String> analyses;
  final List<String> imageries;
  final String? prestationId;

  String get patientName {
    final String name = '$patientFirstName $patientLastName'.trim();
    return name.isEmpty ? patientCardId : name;
  }

  String get createdAtFormatted {
    if (createdAt.isEmpty) return '';
    return createdAt.replaceFirst('T', ' ').split('.').first;
  }

  String get summary {
    final List<String> parts = <String>[];
    if (medecin.isNotEmpty) parts.add('Dr $medecin');
    if (actes.isNotEmpty) parts.add('Actes ${actes.length}');
    if (medicaments.isNotEmpty) parts.add('Meds ${medicaments.length}');
    if (analyses.isNotEmpty) parts.add('Labs ${analyses.length}');
    if (imageries.isNotEmpty) parts.add('Images ${imageries.length}');
    return parts.isEmpty ? 'Aucune information de détail' : parts.join(' · ');
  }

  factory HospitalisationRecord.fromDb(Map<String, Object?> row) {
    String decodeList(String? jsonValue) {
      if (jsonValue == null || jsonValue.isEmpty) return '[]';
      return jsonValue;
    }

    return HospitalisationRecord(
      id: row['id'] as int? ?? 0,
      createdAt: row['created_at']?.toString() ?? '',
      patientCardId: row['patient_card_id']?.toString() ?? '',
      patientFirstName: row['patient_first_name']?.toString() ?? '',
      patientLastName: row['patient_last_name']?.toString() ?? '',
      patientBirthDate: row['patient_birth_date']?.toString() ?? '',
      patientGender: row['patient_gender']?.toString() ?? '',
      patientCountry: row['patient_country']?.toString() ?? '',
      patientAddress: row['patient_address']?.toString() ?? '',
      patientPhone: row['patient_phone']?.toString() ?? '',
      dateDebut: row['date_debut']?.toString() ?? '',
      dateFin: row['date_fin']?.toString() ?? '',
      medecin: row['medecin']?.toString() ?? '',
      anesthesiste: row['anesthesiste']?.toString() ?? '',
      affections: List<String>.from(
          jsonDecode(decodeList(row['affections']?.toString()))
              as List<dynamic>),
      actes: List<String>.from(
          jsonDecode(decodeList(row['actes']?.toString())) as List<dynamic>),
      medicaments: List<String>.from(
          jsonDecode(decodeList(row['medicaments']?.toString()))
              as List<dynamic>),
      analyses: List<String>.from(
          jsonDecode(decodeList(row['analyses']?.toString())) as List<dynamic>),
      imageries: List<String>.from(
          jsonDecode(decodeList(row['imageries']?.toString()))
              as List<dynamic>),
      prestationId: row['prestation_id']?.toString(),
    );
  }
}
