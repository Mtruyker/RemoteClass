// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'device.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Device _$DeviceFromJson(Map<String, dynamic> json) => Device(
  id: json['id'] as String,
  name: json['name'] as String,
  ipAddress: json['ipAddress'] as String,
  port: (json['port'] as num).toInt(),
  role:
      $enumDecodeNullable(_$DeviceRoleEnumMap, json['role']) ??
      DeviceRole.student,
  lastSeen: DateTime.parse(json['lastSeen'] as String),
  isOnline: json['isOnline'] as bool? ?? true,
  isLocked: json['isLocked'] as bool? ?? false,
  restrictedApps: (json['restrictedApps'] as List<dynamic>?)
      ?.map((e) => e as String)
      .toList(),
);

Map<String, dynamic> _$DeviceToJson(Device instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'ipAddress': instance.ipAddress,
  'port': instance.port,
  'role': _$DeviceRoleEnumMap[instance.role]!,
  'lastSeen': instance.lastSeen.toIso8601String(),
  'isOnline': instance.isOnline,
  'isLocked': instance.isLocked,
  'restrictedApps': instance.restrictedApps,
};

const _$DeviceRoleEnumMap = {
  DeviceRole.teacher: 'teacher',
  DeviceRole.student: 'student',
};
