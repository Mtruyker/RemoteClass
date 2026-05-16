import 'package:equatable/equatable.dart';

class DeviceGroup extends Equatable {
  final String id;
  final String name;
  final List<String> deviceIds;
  final bool isExpanded;

  const DeviceGroup({
    required this.id,
    required this.name,
    this.deviceIds = const [],
    this.isExpanded = true,
  });

  DeviceGroup copyWith({
    String? id,
    String? name,
    List<String>? deviceIds,
    bool? isExpanded,
  }) {
    return DeviceGroup(
      id: id ?? this.id,
      name: name ?? this.name,
      deviceIds: deviceIds ?? this.deviceIds,
      isExpanded: isExpanded ?? this.isExpanded,
    );
  }

  @override
  List<Object?> get props => [id, name, deviceIds, isExpanded];
}