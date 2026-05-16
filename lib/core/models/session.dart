import 'package:equatable/equatable.dart';

class Session extends Equatable {
  final String sessionId;
  final String teacherId;
  final String? teacherName;
  final DateTime startedAt;
  final bool isDemonstrationActive;

  const Session({
    required this.sessionId,
    required this.teacherId,
    this.teacherName,
    required this.startedAt,
    this.isDemonstrationActive = false,
  });

  Session copyWith({
    String? sessionId,
    String? teacherId,
    String? teacherName,
    DateTime? startedAt,
    bool? isDemonstrationActive,
  }) {
    return Session(
      sessionId: sessionId ?? this.sessionId,
      teacherId: teacherId ?? this.teacherId,
      teacherName: teacherName ?? this.teacherName,
      startedAt: startedAt ?? this.startedAt,
      isDemonstrationActive:
          isDemonstrationActive ?? this.isDemonstrationActive,
    );
  }

  @override
  List<Object?> get props => [
    sessionId,
    teacherId,
    teacherName,
    startedAt,
    isDemonstrationActive,
  ];
}
