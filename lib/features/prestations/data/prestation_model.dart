class PrestationModel {
  PrestationModel({
    required this.id,
    required this.createdAt,
    this.centerDisplayName,
    this.authToken,
    this.patientCardId,
    this.patientFirstName,
    this.patientLastName,
    this.patientBirthDate,
    this.patientGender,
    this.patientCountry,
    this.patientAddress,
    this.patientPhone,
    this.actes,
    this.cim10,
    this.pharmacie,
    this.labo,
    this.radio,
    this.hospitalisationRecordId,
    this.prestationId,
  });

  final int id;
  final String createdAt;
  final String? centerDisplayName;
  final String? authToken;
  final String? patientCardId;
  final String? patientFirstName;
  final String? patientLastName;
  final String? patientBirthDate;
  final String? patientGender;
  final String? patientCountry;
  final String? patientAddress;
  final String? patientPhone;
  final List<String>? actes;
  final List<String>? cim10;
  final List<String>? pharmacie;
  final List<String>? labo;
  final List<String>? radio;
  final int? hospitalisationRecordId;
  final String? prestationId;

  factory PrestationModel.fromDb(Map<String, Object?> row) {
    return PrestationModel(
      id: (row['id'] as int?) ?? 0,
      createdAt: (row['created_at'] ?? '').toString(),
      centerDisplayName: row['center_display_name']?.toString(),
      authToken: row['auth_token']?.toString(),
      patientCardId: row['patient_card_id']?.toString(),
      patientFirstName: row['patient_first_name']?.toString(),
      patientLastName: row['patient_last_name']?.toString(),
      patientBirthDate: row['patient_birth_date']?.toString(),
      patientGender: row['patient_gender']?.toString(),
      patientCountry: row['patient_country']?.toString(),
      patientAddress: row['patient_address']?.toString(),
      patientPhone: row['patient_phone']?.toString(),
      actes: _decodeStringList(row['actes']),
      cim10: _decodeStringList(row['cim10']),
      pharmacie: _decodeStringList(row['pharmacie']),
      labo: _decodeStringList(row['labo']),
      radio: _decodeStringList(row['radio']),
      hospitalisationRecordId: (row['hospitalisation_record_id'] as int?),
      prestationId: row['prestation_id']?.toString(),
    );
  }

  Map<String, Object?> toDb() {
    return <String, Object?>{
      'created_at': createdAt,
      'center_display_name': centerDisplayName,
      'auth_token': authToken,
      'patient_card_id': patientCardId,
      'patient_first_name': patientFirstName,
      'patient_last_name': patientLastName,
      'patient_birth_date': patientBirthDate,
      'patient_gender': patientGender,
      'patient_country': patientCountry,
      'patient_address': patientAddress,
      'patient_phone': patientPhone,
      'actes': _encodeStringList(actes),
      'cim10': _encodeStringList(cim10),
      'pharmacie': _encodeStringList(pharmacie),
      'labo': _encodeStringList(labo),
      'radio': _encodeStringList(radio),
      'hospitalisation_record_id': hospitalisationRecordId,
      'prestation_id': prestationId,
    };
  }

  static List<String> _decodeStringList(Object? value) {
    if (value is String && value.isNotEmpty) {
      return (value
          .substring(1, value.length - 1)
          .split(',')
          .map((String e) => e.trim())
          .toList());
    }
    return <String>[];
  }

  static String? _encodeStringList(List<String>? values) {
    if (values == null) return null;
    return values.toString();
  }
}
