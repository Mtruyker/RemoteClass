import 'package:equatable/equatable.dart';
import 'package:json_annotation/json_annotation.dart';

part 'message.g.dart';

@JsonSerializable()
class RemoteMessage extends Equatable {
  final String id;
  final MessageType type;
  final String senderId;
  final String? targetId;
  final Map<String, dynamic> payload;
  final DateTime timestamp;

  const RemoteMessage({
    required this.id,
    required this.type,
    required this.senderId,
    this.targetId,
    required this.payload,
    required this.timestamp,
  });

  factory RemoteMessage.fromJson(Map<String, dynamic> json) =>
      _$RemoteMessageFromJson(json);

  Map<String, dynamic> toJson() => _$RemoteMessageToJson(this);

  @override
  List<Object?> get props => [id, type, senderId, targetId, payload, timestamp];
}

enum MessageType {
  handshake,
  heartbeat,
  screenFrame,
  mouseEvent,
  keyboardEvent,
  lockScreen,
  unlockScreen,
  textMessage,
  fileTransfer,
  startDemonstration,
  stopDemonstration,
  requestHelp,
  restrictApps,
  streamSettings,
  commandResult,
  webrtcSignaling,
  shortcut,
  runProgram,
  fileTransferData,
  powerControl,
}
