import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import 'package:interface_stage/app/injection.dart';
import 'package:interface_stage/core/constants/colors_constants.dart';
import 'package:interface_stage/core/services/database_provider.dart';
import 'package:interface_stage/core/session/user_session.dart';
import 'package:interface_stage/features/prestations/data/prestation_model.dart';
import 'package:interface_stage/features/referentiel/domain/entities/referentiel_entry.dart';
import 'hospitalisation_dialog.dart';

class HospitalisationPage extends StatefulWidget {
  const HospitalisationPage({super.key});

  @override
  State<HospitalisationPage> createState() => _HospitalisationPageState();
}

class _HospitalisationPageState extends State<HospitalisationPage> {
  static const String _kSyncTransactionEndpoint =
      'https://your.api.endpoint/hospitalisation';

  String status = 'Appuyez sur READ CARD pour lire la carte';
  bool isLoading = false;
  bool _isReferentielLoading = true;
  String? _referentielError;
  Map<String, dynamic>? cardData;
  List<String> affections = <String>[];
  List<Map<String, dynamic>> actes = <Map<String, dynamic>>[];
  List<String> medicaments = <String>[];
  List<String> analyses = <String>[];
  List<String> imageries = <String>[];
  DateTime? dateDebut;
  DateTime? dateFin;
  final TextEditingController adresseCtrl = TextEditingController();
  final TextEditingController telephoneCtrl = TextEditingController();
  final TextEditingController medecinCtrl = TextEditingController();
  final TextEditingController anesthesisteCtrl = TextEditingController();
  List<ReferentielEntry> _referentielItems = <ReferentielEntry>[];
  int statusStep = 0;

  @override
  void initState() {
    super.initState();
    _loadReferentiel();
  }

  @override
  void dispose() {
    adresseCtrl.dispose();
    telephoneCtrl.dispose();
    medecinCtrl.dispose();
    anesthesisteCtrl.dispose();
    super.dispose();
  }

  Future<Database> _openHospitalisationDatabase() async {
    return DatabaseProvider.openAppDatabase();
  }

  Future<void> _loadReferentiel() async {
    if (!mounted) return;
    setState(() {
      _isReferentielLoading = true;
      _referentielError = null;
    });

    try {
      final List<ReferentielEntry> cim10 =
          await AppInjection.fetchCim10Referentiel();
      final List<ReferentielEntry> actesData =
          await AppInjection.fetchProductsByCategory('ACTE');
      final List<ReferentielEntry> medicamentsData =
          await AppInjection.fetchProductsByCategory('PHARMACIE');
      final List<ReferentielEntry> laboData =
          await AppInjection.fetchProductsByCategory('LABO');
      final List<ReferentielEntry> radioData =
          await AppInjection.fetchProductsByCategory('RADIO');

      final List<ReferentielEntry> items = <ReferentielEntry>[];
      items.addAll(cim10);
      items.addAll(actesData);
      items.addAll(medicamentsData);
      items.addAll(laboData);
      items.addAll(radioData);

      if (!mounted) return;
      setState(() {
        _referentielItems = items;
        _isReferentielLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isReferentielLoading = false;
        _referentielError = 'Chargement du référentiel impossible: $error';
      });
    }
  }

  List<ReferentielEntry> _referentielItemsForType(String type) {
    final String? structureType = UserSession.structureType.value;
    return _referentielItems
        .where((item) {
          final String category = item.category.toLowerCase();
          if (type == 'affection') {
            return category.contains('cim');
          }
          if (type == 'acte') {
            return category.contains('acte');
          }
          if (type == 'medicament') {
            return category.contains('pharm') || category.contains('med');
          }
          if (type == 'labo') {
            return category.contains('labo');
          }
          if (type == 'radio') {
            return category.contains('radio');
          }
          return true;
        })
        .where((item) => item.matchesStructure(structureType))
        .toList();
  }

  Future<void> _readCard() async {
    setState(() {
      isLoading = true;
      status = 'Lecture de la carte en cours...';
    });

    try {
      final String response = await AppInjection.readCard();
      final Map<String, dynamic> data = _parseMRZResponse(response);
      if (!mounted) return;
      setState(() {
        cardData = data;
        status = 'Carte lue avec succès';
        _autoSelectReferentielDefaults();
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        status = 'Erreur de lecture : $error';
      });
    } finally {
      if (!mounted) return;
      setState(() {
        isLoading = false;
      });
    }
  }

  void _autoSelectReferentielDefaults() {
    try {
      // Actes: stored as Map entries with a 'label'
      if (actes.isEmpty) {
        final List<ReferentielEntry> items = _referentielItemsForType('acte');
        if (items.isNotEmpty) {
          actes.add(<String, dynamic>{'label': items.first.displayValue});
        }
      }

      // Pharmacie / médicaments: stored as list of strings
      if (medicaments.isEmpty) {
        final List<ReferentielEntry> items =
            _referentielItemsForType('medicament');
        if (items.isNotEmpty) medicaments.add(items.first.displayValue);
      }

      // Labo / analyses
      if (analyses.isEmpty) {
        final List<ReferentielEntry> items = _referentielItemsForType('labo');
        if (items.isNotEmpty) analyses.add(items.first.displayValue);
      }

      // Radio / imageries
      if (imageries.isEmpty) {
        final List<ReferentielEntry> items = _referentielItemsForType('radio');
        if (items.isNotEmpty) imageries.add(items.first.displayValue);
      }
    } catch (_) {
      // ignore any issues during auto-selection
    }
  }

  Future<void> _disconnect() async {
    try {
      await AppInjection.disconnectCardReader();
      if (!mounted) return;
      setState(() {
        status = 'Lecteur déconnecté';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        status = 'Erreur de déconnexion : $error';
      });
    }
  }

  Map<String, dynamic> _parseMRZResponse(String response) {
    final List<String> lines = response
        .split(RegExp(r'\r?\n'))
        .map((String item) => item.trim())
        .where((String item) => item.isNotEmpty)
        .toList();
    String mrzLine = '';
    String faceImageUri = '';
    String faceBase64 = '';

    for (final String line in lines) {
      if (line.startsWith('MRZ:')) {
        mrzLine = line.substring(4).trim();
      } else if (line.startsWith('FACE:')) {
        faceImageUri = line.substring(5).trim();
      } else if (line.startsWith('FACE_BASE64:')) {
        faceBase64 = line.substring(12).trim();
      }
    }

    if (mrzLine.isEmpty) {
      throw Exception('Aucune donnée MRZ trouvée');
    }

    final Map<String, dynamic> parsedData = _parseMRZ(mrzLine);
    if (faceImageUri.isNotEmpty && faceImageUri != 'null') {
      parsedData['faceImagePath'] = faceImageUri;
    } else if (faceBase64.isNotEmpty) {
      parsedData['faceImageBase64'] = faceBase64;
    }
    return parsedData;
  }

  Map<String, dynamic> _parseMRZ(String mrz) {
    final Map<String, dynamic> parsedData = {
      'mrz': mrz,
      'countryCode': null,
      'cardId': null,
      'gender': null,
      'deliveryDate': null,
      'uniqueId': null,
      'lastName': null,
      'firstName': null,
      'date_naissance': null,
    };

    try {
      String rev = mrz.split('').reversed.join();
      rev = rev.replaceAll(RegExp(r'^<+'), '');
      final int firstNameIdx = rev.indexOf('<<');
      if (firstNameIdx < 0) return parsedData;
      final String firstName = rev.substring(0, firstNameIdx);
      rev = rev.replaceFirst(firstName, '');
      rev = rev.replaceFirst(RegExp(r'^<<+'), '');

      final int lastNameIdx = _findFirstDigitIndex(rev);
      if (lastNameIdx < 0) return parsedData;
      final String lastName = rev.substring(0, lastNameIdx);
      rev = rev.replaceFirst(lastName, '');
      if (rev.length > 1) rev = rev.substring(1);
      int nextPos = rev.indexOf('<');
      if (nextPos < 0) nextPos = rev.indexOf('N');
      if (nextPos < 0) nextPos = rev.length;
      final String uniqueId = rev.substring(0, nextPos);
      rev = rev.replaceFirst(uniqueId, '');
      if (rev.length > 1) rev = rev.substring(1);
      int ccDateIdx = rev.indexOf('<');
      if (ccDateIdx < 0) ccDateIdx = rev.length;
      String cc_date = rev.substring(0, ccDateIdx);

      parsedData['firstName'] =
          firstName.split('').reversed.join().replaceAll('<', ' ');
      parsedData['lastName'] = lastName.split('').reversed.join();
      parsedData['uniqueId'] =
          uniqueId.split('').reversed.join().replaceAll('<', '');
      rev = rev.replaceFirst(cc_date, '');

      if (cc_date.contains('NEB')) {
        cc_date = cc_date.replaceAll('NEB', '');
        parsedData['countryCode'] = 'BEN';
      } else if (cc_date.contains('EB')) {
        cc_date = cc_date.replaceAll('EB', '');
        parsedData['countryCode'] = 'BEN';
      }

      cc_date = cc_date.split('').reversed.join();
      if (cc_date.length >= 6) {
        parsedData['date_naissance'] = cc_date.substring(0, 6);
      }

      if (cc_date.contains('M')) {
        parsedData['gender'] = 'M';
      } else if (cc_date.contains('F')) {
        parsedData['gender'] = 'F';
      }

      rev = rev.replaceAll(RegExp(r'^<+'), '');
      final int cardNumIdx = rev.indexOf('<');
      if (cardNumIdx > 1) {
        final String cardNumber = rev.substring(1, cardNumIdx);
        parsedData['cardId'] = cardNumber
            .split('')
            .reversed
            .join()
            .replaceAll(RegExp(r'[A-Za-z]+'), '');
      }

      final String? dateStr = parsedData['date_naissance'] as String?;
      if (dateStr != null && dateStr.length >= 6) {
        final int yearSuffix = int.tryParse(dateStr.substring(0, 2)) ?? 0;
        final int year =
            yearSuffix < 50 ? 2000 + yearSuffix : 1900 + yearSuffix;
        final String month = dateStr.substring(2, 4);
        final String day = dateStr.substring(4, 6);
        parsedData['date_naissance'] = '$day-$month-$year';
      }
    } catch (_) {
      // ignore parsing issues
    }

    return parsedData;
  }

  int _findFirstDigitIndex(String str) {
    for (int i = 0; i < str.length; i++) {
      final int code = str.codeUnitAt(i);
      if (code >= 48 && code <= 57) return i;
    }
    return -1;
  }

  int get _dureeHospitalisation {
    if (dateDebut == null || dateFin == null) return 0;
    return dateFin!.difference(dateDebut!).inDays;
  }

  String _formatDate(DateTime? d) {
    if (d == null) return '';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  Future<void> _pickDate(bool isDebut) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      builder: (BuildContext ctx, Widget? child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(primary: kGreen),
        ),
        child: child!,
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        if (isDebut) {
          dateDebut = picked;
        } else {
          dateFin = picked;
        }
      });
    }
  }

  void _calculer() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Calcul en cours...'),
        backgroundColor: kGreen,
      ),
    );
  }

  Future<void> _saveHospitalisationRecord() async {
    final Database db = await _openHospitalisationDatabase();
    final String prestationId = 'HOSP-${DateTime.now().millisecondsSinceEpoch}';

    final Map<String, Object?> record = <String, Object?>{
      'created_at': DateTime.now().toIso8601String(),
      'center_display_name': UserSession.displayName.value,
      'auth_token': UserSession.authToken.value,
      'patient_card_id': cardData?['cardId']?.toString(),
      'patient_first_name': cardData?['firstName']?.toString(),
      'patient_last_name': cardData?['lastName']?.toString(),
      'patient_birth_date': cardData?['date_naissance']?.toString(),
      'patient_gender': cardData?['gender']?.toString(),
      'patient_country': cardData?['countryCode']?.toString(),
      'patient_address': adresseCtrl.text.trim(),
      'patient_phone': telephoneCtrl.text.trim(),
      'date_debut': dateDebut != null ? dateDebut!.toIso8601String() : null,
      'date_fin': dateFin != null ? dateFin!.toIso8601String() : null,
      'medecin': medecinCtrl.text.trim(),
      'anesthesiste': anesthesisteCtrl.text.trim(),
      'affections': jsonEncode(affections),
      'actes': jsonEncode(actes
          .map((Map<String, dynamic> item) => item['label']?.toString() ?? '')
          .toList()),
      'medicaments': jsonEncode(medicaments),
      'analyses': jsonEncode(analyses),
      'imageries': jsonEncode(imageries),
      'prestation_id': prestationId,
    };

    final int hospitalisationId =
        await db.insert('hospitalisation_records', record);
    await _savePrestationRecord(db, hospitalisationId, prestationId);
  }

  Future<void> _savePrestationRecord(
      Database db, int hospitalisationId, String prestationId) async {
    final PrestationModel prestation = PrestationModel(
      id: 0,
      createdAt: DateTime.now().toIso8601String(),
      centerDisplayName: UserSession.displayName.value,
      authToken: UserSession.authToken.value,
      patientCardId: cardData?['cardId']?.toString(),
      patientFirstName: cardData?['firstName']?.toString(),
      patientLastName: cardData?['lastName']?.toString(),
      patientBirthDate: cardData?['date_naissance']?.toString(),
      patientGender: cardData?['gender']?.toString(),
      patientCountry: cardData?['countryCode']?.toString(),
      patientAddress: adresseCtrl.text.trim(),
      patientPhone: telephoneCtrl.text.trim(),
      actes: actes
          .map((Map<String, dynamic> item) => item['label']?.toString() ?? '')
          .toList(),
      cim10: affections,
      pharmacie: medicaments,
      labo: analyses,
      radio: imageries,
      hospitalisationRecordId: hospitalisationId,
      prestationId: prestationId,
    );

    await db.insert('prestations', prestation.toDb());
  }

  Future<void> _addSelectedReferentielItem(String type, String value) async {
    if (value.trim().isEmpty) return;
    setState(() {
      switch (type) {
        case 'affection':
          if (!affections.contains(value)) affections.add(value);
          break;
        case 'acte':
          if (!actes
              .any((Map<String, dynamic> acte) => acte['label'] == value)) {
            actes.add(<String, dynamic>{'label': value});
          }
          break;
        case 'medicament':
          if (!medicaments.contains(value)) medicaments.add(value);
          break;
        case 'labo':
          if (!analyses.contains(value)) analyses.add(value);
          break;
        case 'radio':
          if (!imageries.contains(value)) imageries.add(value);
          break;
      }
    });
  }

  Future<void> _addItem(String type) async {
    if (_isReferentielLoading) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Chargement du référentiel en cours...'),
        ),
      );
      return;
    }

    try {
      final String? selectedValue = await _showReferentielDialog(type);
      if (selectedValue != null && mounted) {
        await _addSelectedReferentielItem(type, selectedValue);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<String?> _showReferentielDialog(String type) {
    final TextEditingController searchCtrl = TextEditingController();
    return showDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext dialogContext) => ReferentielSelectionDialog(
        type: type,
        searchController: searchCtrl,
        isReferentielLoading: _isReferentielLoading,
        referentielError: _referentielError,
        referentielItems: _referentielItems,
        onLoadReferentiel: _loadReferentiel,
        onItemTypeLabel: _itemTypeLabel,
      ),
    ).whenComplete(() => searchCtrl.dispose()).then((String? result) {
      // If the dialog requested a reload, perform it here (after dialog closed)
      if (result == '__reload__') {
        _loadReferentiel();
        return null;
      }
      return result;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: _buildAppBar(),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildPatientCard(),
                  const SizedBox(height: 12),
                  _buildHospitalisationCard(),
                  const SizedBox(height: 8),
                  _buildDureeCard(),
                  const SizedBox(height: 8),
                  _buildSectionRow('Affection', '+ Choisir une affection',
                      () => _addItem('affection')),
                  if (affections.isEmpty)
                    _buildEmptyLabel('Aucune affection choisie.'),
                  ...affections.map((String affection) {
                    return _buildChip(
                      affection,
                      () => setState(() => affections.remove(affection)),
                      key: ValueKey('affection-$affection'),
                    );
                  }),
                  const SizedBox(height: 8),
                  _buildSectionRow('Acte et consultation', '+ Ajouter un acte',
                      () => _addItem('acte')),
                  ...actes.map((Map<String, dynamic> acte) {
                    final String itemLabel = acte['label']?.toString() ?? '';
                    return _buildChip(
                      itemLabel,
                      () => setState(() => actes.remove(acte)),
                      key: ValueKey('acte-$itemLabel'),
                    );
                  }),
                  const SizedBox(height: 8),
                  _buildSectionRow('Pharmacie', '+ Ajouter un médicament',
                      () => _addItem('medicament')),
                  ...medicaments.map((String medicament) {
                    return _buildChip(
                      medicament,
                      () => setState(() => medicaments.remove(medicament)),
                      key: ValueKey('medicament-$medicament'),
                    );
                  }),
                  const SizedBox(height: 8),
                  _buildSectionRow(
                      'Labo', '+ Ajouter une analyse', () => _addItem('labo')),
                  ...analyses.map((String analyse) {
                    return _buildChip(
                      analyse,
                      () => setState(() => analyses.remove(analyse)),
                      key: ValueKey('labo-$analyse'),
                    );
                  }),
                  const SizedBox(height: 8),
                  _buildSectionRow('Radio', '+ Ajouter une imagerie',
                      () => _addItem('radio')),
                  ...imageries.map((String imagerie) {
                    return _buildChip(
                      imagerie,
                      () => setState(() => imageries.remove(imagerie)),
                      key: ValueKey('radio-$imagerie'),
                    );
                  }),
                  const SizedBox(height: 80),
                ],
              ),
            ),
          ),
          _buildCalculerButton(),
        ],
      ),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    const List<String> steps = ['Brouillon', 'Pré-validée', 'Validée'];
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      titleSpacing: 0,
      title: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List<Widget>.generate(steps.length * 2 - 1, (int i) {
          if (i.isOdd) {
            return const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Icon(Icons.chevron_right, size: 16, color: Colors.grey),
            );
          }
          final int idx = i ~/ 2;
          final bool isActive = idx == statusStep;
          return GestureDetector(
            onTap: () => setState(() => statusStep = idx),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
              decoration: BoxDecoration(
                color: isActive ? kGreen : Colors.white,
                border:
                    Border.all(color: isActive ? kGreen : Colors.grey.shade300),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                steps[idx],
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                  color: isActive ? Colors.white : Colors.grey,
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildPatientCard() {
    if (cardData == null) {
      return _buildEmptyPatientCard();
    }
    return _buildCardDataDisplay();
  }

  Widget _buildEmptyPatientCard() {
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kGreenLight,
        border: Border.all(color: kGreenBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 100,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              border: Border.all(color: kGreenBorder, width: 2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(Icons.person, size: 40, color: Colors.grey.shade500),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: const [
                    Text('Patient',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16)),
                    Icon(Icons.people, color: kGreen, size: 22),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    border: Border.all(color: Colors.blue.shade200),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.credit_card,
                          color: Colors.blue.shade400, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isLoading
                              ? status
                              : 'Appuyez sur READ CARD pour lire la carte',
                          style: TextStyle(
                              fontSize: 12, color: Colors.blue.shade700),
                        ),
                      ),
                      if (isLoading)
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: isLoading ? null : _readCard,
                        icon: isLoading
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.white)),
                              )
                            : const Icon(Icons.nfc, size: 16),
                        label: Text(isLoading ? 'Lecture...' : 'READ CARD',
                            style: const TextStyle(fontSize: 12)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: kGreen,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: Colors.grey,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(6)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: _disconnect,
                      icon: const Icon(Icons.usb_off, size: 16),
                      label: const Text('USB', style: TextStyle(fontSize: 12)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardDataDisplay() {
    final String firstName = cardData?['firstName']?.toString() ?? 'N/A';
    final String lastName = cardData?['lastName']?.toString() ?? 'N/A';
    final String cardId = cardData?['cardId']?.toString() ?? 'N/A';
    final String birthDate = cardData?['date_naissance']?.toString() ?? 'N/A';
    final String gender = cardData?['gender']?.toString() ?? 'N/A';
    final String country = cardData?['countryCode']?.toString() ?? 'N/A';
    final String? faceImageUri = cardData?['faceImagePath'] as String?;
    final String? faceImageBase64 = cardData?['faceImageBase64'] as String?;

    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.teal.shade50,
        border: Border.all(color: Colors.teal, width: 2),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.teal,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: const [
                Text('Affiliation',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14)),
                Icon(Icons.person, color: Colors.white, size: 20),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildPhotoWidget(faceImageUri, faceImageBase64),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildInfoRow('PATIENT ID', cardId),
                    const SizedBox(height: 8),
                    _buildInfoRow('DATE DE NAISSANCE', birthDate),
                    const SizedBox(height: 8),
                    _buildInfoRow('GENRE', gender),
                    const SizedBox(height: 8),
                    _buildInfoRow('PAYS', country),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildSectionHeader('INFORMATIONS'),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: Colors.teal.shade300),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildDetailRow('Prénom', firstName),
                const Divider(height: 12),
                _buildDetailRow('Nom', lastName),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _buildInputField('ADRESSE', adresseCtrl)),
              const SizedBox(width: 8),
              Expanded(
                  child: _buildInputField('TÉLÉPHONE', telephoneCtrl,
                      keyboardType: TextInputType.phone)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              ElevatedButton.icon(
                onPressed: isLoading ? null : _readCard,
                icon: isLoading
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(Colors.white)),
                      )
                    : const Icon(Icons.nfc, size: 16),
                label: Text(isLoading ? 'Lecture...' : 'READ CARD',
                    style: const TextStyle(fontSize: 12)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.grey,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6)),
                ),
              ),
              ElevatedButton.icon(
                onPressed: _disconnect,
                icon: const Icon(Icons.usb_off, size: 16),
                label: const Text('DISCONNECT', style: TextStyle(fontSize: 12)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6)),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => setState(() => cardData = null),
                icon: const Icon(Icons.clear, size: 16),
                label: const Text('CLEAR', style: TextStyle(fontSize: 12)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        title,
        style: const TextStyle(
            fontSize: 13, fontWeight: FontWeight.bold, color: Colors.teal),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
        Text(value,
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.black)),
      ],
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Row(
      children: [
        Text('$label: ',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        Text(value,
            style: const TextStyle(fontSize: 13, color: Colors.black87)),
      ],
    );
  }

  Widget _buildPhotoWidget(String? faceImageUri, String? faceImageBase64) {
    if (faceImageBase64 != null && faceImageBase64.isNotEmpty) {
      try {
        final bytes = base64Decode(faceImageBase64);
        return Container(
          width: 80,
          height: 100,
          decoration: BoxDecoration(
            color: Colors.grey.shade300,
            border: Border.all(color: kGreenBorder, width: 2),
            borderRadius: BorderRadius.circular(8),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Image.memory(
              bytes,
              fit: BoxFit.cover,
              errorBuilder:
                  (BuildContext context, Object error, StackTrace? stackTrace) {
                return const Icon(Icons.image_not_supported,
                    color: Colors.red, size: 40);
              },
            ),
          ),
        );
      } catch (_) {
        // ignore and fallback to URI display
      }
    }

    return Container(
      width: 80,
      height: 100,
      decoration: BoxDecoration(
        color: Colors.grey.shade300,
        border: Border.all(color: kGreenBorder, width: 2),
        borderRadius: BorderRadius.circular(8),
      ),
      child: faceImageUri != null &&
              faceImageUri.isNotEmpty &&
              faceImageUri != 'null'
          ? FutureBuilder<bool>(
              future: _checkFileExists(faceImageUri),
              builder: (BuildContext context, AsyncSnapshot<bool> snapshot) {
                if (snapshot.connectionState == ConnectionState.done &&
                    snapshot.data == true) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Image.file(
                      File(faceImageUri),
                      fit: BoxFit.cover,
                      errorBuilder: (BuildContext context, Object error,
                          StackTrace? stackTrace) {
                        return const Icon(Icons.image_not_supported,
                            color: Colors.red, size: 40);
                      },
                    ),
                  );
                }
                if (snapshot.connectionState == ConnectionState.done) {
                  return Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: const [
                      Icon(Icons.file_present, color: Colors.red, size: 30),
                      SizedBox(height: 4),
                      Text('Fichier introuvable',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 8, color: Colors.red)),
                    ],
                  );
                }
                return const Center(
                    child: CircularProgressIndicator(strokeWidth: 2));
              },
            )
          : const Icon(Icons.image, color: Colors.grey, size: 40),
    );
  }

  Future<bool> _checkFileExists(String filePath) async {
    try {
      final File file = File(filePath);
      return await file.exists();
    } catch (_) {
      return false;
    }
  }

  Widget _buildHospitalisationCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: kGreenBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildFieldLabel("DATE DÉBUT D'HOSPITALISATION"),
                    const SizedBox(height: 4),
                    _buildDatePicker(dateDebut, () => _pickDate(true)),
                    const SizedBox(height: 8),
                    _buildFieldLabel("DATE FIN D'HOSPITALISATION"),
                    const SizedBox(height: 4),
                    _buildDatePicker(dateFin, () => _pickDate(false)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildFieldLabel('MÉDECIN'),
                    const SizedBox(height: 4),
                    _buildTextInput(medecinCtrl),
                    const SizedBox(height: 8),
                    _buildFieldLabel('ANESTHÉSISTE'),
                    const SizedBox(height: 4),
                    _buildTextInput(anesthesisteCtrl),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDatePicker(DateTime? date, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade400),
          borderRadius: BorderRadius.circular(6),
          color: Colors.white,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                date != null ? _formatDate(date) : 'jj/mm/aaaa',
                style: TextStyle(
                  fontSize: 13,
                  color: date != null ? Colors.black87 : Colors.grey.shade500,
                ),
              ),
            ),
            Icon(Icons.calendar_today, size: 16, color: Colors.grey.shade600),
          ],
        ),
      ),
    );
  }

  Widget _buildTextInput(TextEditingController ctrl) {
    return TextField(
      controller: ctrl,
      style: const TextStyle(fontSize: 13),
      decoration: InputDecoration(
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: BorderSide(color: Colors.grey.shade400)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: BorderSide(color: Colors.grey.shade400)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: kGreen)),
      ),
    );
  }

  Widget _buildInputField(
    String label,
    TextEditingController ctrl, {
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel(label),
        const SizedBox(height: 2),
        TextField(
          controller: ctrl,
          keyboardType: keyboardType,
          style: const TextStyle(fontSize: 12),
          decoration: InputDecoration(
            isDense: true,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: BorderSide(color: Colors.grey.shade400)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: BorderSide(color: Colors.grey.shade400)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: const BorderSide(color: kGreen)),
          ),
        ),
      ],
    );
  }

  Widget _buildFieldLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
          fontSize: 10, fontWeight: FontWeight.w600, color: Colors.black54),
    );
  }

  Widget _buildDureeCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border(left: BorderSide(color: kGreen, width: 4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Durée d\'hospitalisation (jours)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          const SizedBox(height: 4),
          Text('${_dureeHospitalisation} Jour(s)',
              style: const TextStyle(fontSize: 13, color: Colors.black87)),
        ],
      ),
    );
  }

  Widget _buildSectionRow(String title, String btnLabel, VoidCallback onTap) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 2),
      decoration: const BoxDecoration(
          border: Border(left: BorderSide(color: kGreen, width: 4))),
      child: Padding(
        padding: const EdgeInsets.only(left: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(title,
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            ElevatedButton(
              onPressed: onTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: kGreen,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6)),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(btnLabel, style: const TextStyle(fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 12, top: 4, bottom: 4),
      child: Text(text,
          style: const TextStyle(fontSize: 13, color: Colors.black54)),
    );
  }

  Widget _buildChip(String label, VoidCallback onDelete, {Key? key}) {
    return Container(
      key: key,
      margin: const EdgeInsets.only(left: 12, top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: kGreenLight,
        border: Border.all(color: kGreenBorder),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: const TextStyle(fontSize: 13)),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: onDelete,
            child: const Icon(Icons.close, size: 14, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildCalculerButton() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(12),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: _calculer,
          style: ElevatedButton.styleFrom(
            backgroundColor: kGreen,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          child: const Text('Calculer',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        ),
      ),
    );
  }

  Widget _buildBottomNav() {
    return Container(
      height: 56,
      decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Colors.grey.shade200))),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          IconButton(
              onPressed: () => Navigator.maybePop(context),
              icon: const Icon(Icons.arrow_back, color: Colors.black54)),
          IconButton(
              onPressed: () {},
              icon: const Icon(Icons.home, color: Colors.black54)),
          IconButton(
              onPressed: () {},
              icon: const Icon(Icons.description, color: Colors.black54)),
        ],
      ),
    );
  }

  String _itemTypeLabel(String type) {
    switch (type) {
      case 'affection':
        return 'une affection CIM 10';
      case 'acte':
        return 'un acte';
      case 'medicament':
        return 'un médicament';
      case 'labo':
        return 'une analyse';
      case 'radio':
        return 'une imagerie';
      default:
        return type;
    }
  }
}
