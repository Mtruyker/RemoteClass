// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'message.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

RemoteMessage _$RemoteMessageFromJson(Map<String, dynamic> json) =>
    RemoteMessage(
      id: json['id'] as String,
      type: $enumDecode(_$MessageTypeEnumMap, json['type']),
      senderId: json['senderId'] as String,
      targetId: json['targetId'] as String?,
      payload: json['payload'] as Map<String, dynamic>,
      timestamp: DateTime.parse(json['timestamp'] as String),
    );

Map<String, dynamic> _$RemoteMessageToJson(RemoteMessage instance) =>
    <String, dynamic>{
      'id': instance.id,
      'type': _$MessageTypeEnumMap[instance.type]!,
      'senderId': instance.senderId,
      'targetId': instance.targetId,
      'payload': instance.payload,
      'timestamp': instance.timestamp.toIso8601String(),
    };

const _$MessageTypeEnumMap = {
  MessageType.handshake: 'handshake',
  MessageType.heartbeat: 'heartbeat',
  MessageType.screenFrame: 'screenFrame',
  MessageType.mouseEvent: 'mouseEvent',
  MessageType.keyboardEvent: 'keyboardEvent',
  MessageType.lockScreen: 'lockScreen',
  MessageType.unlockScreen: 'unlockScreen',
  MessageType.textMessage: 'textMessage',
  MessageType.fileTransfer: 'fileTransfer',
  MessageType.startDemonstration: 'startDemonstration',
  MessageType.stopDemonstration: 'stopDemonstration',
  MessageType.requestHelp: 'requestHelp',
  MessageType.restrictApps: 'restrictApps',
  MessageType.streamSettings: 'streamSettings',
  MessageType.commandResult: 'commandResult',
  MessageType.webrtcSignaling: 'webrtcSignaling',
  MessageType.shortcut: 'shortcut',
  MessageType.runProgram: 'runProgram',
};
