class AppointmentModel {
  final String id;
  final String professionalId;
  final String professionalName;
  final String specialty;
  final String consultationType;
  final String date;
  final String timeSlot;
  final int tokenRatePerMin;
  final String status;

  const AppointmentModel({
    required this.id,
    required this.professionalId,
    required this.professionalName,
    required this.specialty,
    required this.consultationType,
    required this.date,
    required this.timeSlot,
    required this.tokenRatePerMin,
    this.status = 'Confirmed',
  });

  factory AppointmentModel.fromJson(Map json) {
    return AppointmentModel(
      id: (json['id'] ?? '').toString(),
      professionalId: (json['professional_id'] ?? '').toString(),
      professionalName: (json['professional_name'] ?? '').toString(),
      specialty: (json['specialty'] ?? '').toString(),
      consultationType: (json['consultation_type'] ?? 'Video').toString(),
      date: (json['date'] ?? '').toString(),
      timeSlot: (json['time_slot'] ?? '').toString(),
      tokenRatePerMin: int.tryParse((json['token_rate_per_min'] ?? 10).toString()) ?? 10,
      status: (json['status'] ?? 'Confirmed').toString(),
    );
  }

  Map toJson() {
    return {
      'id': id,
      'professional_id': professionalId,
      'professional_name': professionalName,
      'specialty': specialty,
      'consultation_type': consultationType,
      'date': date,
      'time_slot': timeSlot,
      'token_rate_per_min': tokenRatePerMin,
      'status': status,
    };
  }
}