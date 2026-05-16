import 'package:equatable/equatable.dart';
import 'package:json_annotation/json_annotation.dart';

part 'device.g.dart';

@JsonSerializable()
class Device extends Equatable {
  final String id;
  final String name;
  final String ipAddress;
  final int port;
  final DeviceRole role;
  final DateTime lastSeen;
  final bool isOnline;
  final bool isLocked;
  final List<String>? restrictedApps;

  const Device({
    required this.id,
    required this.name,
    required this.ipAddress,
    required this.port,
    this.role = DeviceRole.student,
    required this.lastSeen,
    this.isOnline = true,
    this.isLocked = false,
    this.restrictedApps,
  });

  factory Device.fromJson(Map<String, dynamic> json) => _$DeviceFromJson(json);

  Map<String, dynamic> toJson() => _$DeviceToJson(this);

  Device copyWith({
    String? id,
    String? name,
    String? ipAddress,
    int? port,
    DeviceRole? role,
    DateTime? lastSeen,
    bool? isOnline,
    bool? isLocked,
    List<String>? restrictedApps,
  }) {
    return Device(
      id: id ?? this.id,
      name: name ?? this.name,
      ipAddress: ipAddress ?? this.ipAddress,
      port: port ?? this.port,
      role: role ?? this.role,
      lastSeen: lastSeen ?? this.lastSeen,
      isOnline: isOnline ?? this.isOnline,
      isLocked: isLocked ?? this.isLocked,
      restrictedApps: restrictedApps ?? this.restrictedApps,
    );
  }

  @override
  List<Object?> get props => [
    id,
    name,
    ipAddress,
    port,
    role,
    lastSeen,
    isOnline,
    isLocked,
    restrictedApps,
  ];
}

enum DeviceRole { teacher, student }
