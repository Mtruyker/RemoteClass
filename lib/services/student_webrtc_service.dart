import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' hide MessageType;
import '../core/models/message.dart';

typedef SignalingCallback = void Function(RemoteMessage message);
typedef WebRTCStatusCallback = void Function(String message);

class StudentWebRTCService {
  final String studentId;
  final String teacherId;
  final SignalingCallback onSignalingMessage;
  final WebRTCStatusCallback? onStatus;

  RTCPeerConnection? _peerConnection;
  MediaStream? _localStream;
  final List<RTCIceCandidate> _pendingRemoteCandidates = [];

  StudentWebRTCService({
    required this.studentId,
    required this.teacherId,
    required this.onSignalingMessage,
    this.onStatus,
  });

  Future<void> startScreenSharing() async {
    if (_peerConnection != null) return;

    onStatus?.call('WebRTC: поиск экрана для трансляции...');
    final sources = await desktopCapturer.getSources(
      types: [SourceType.Screen],
    );
    if (sources.isEmpty) {
      onStatus?.call('WebRTC: экраны для трансляции не найдены');
      return;
    }
    final source = sources.first;

    final Map<String, dynamic> mediaConstraints = {
      'audio': false,
      'video': {
        'deviceId': {'exact': source.id},
        'mandatory': {'frameRate': 30, 'maxWidth': 1280, 'maxHeight': 720},
      },
    };

    try {
      onStatus?.call('WebRTC: захват экрана "${source.name}"...');
      _localStream = await navigator.mediaDevices.getDisplayMedia(
        mediaConstraints,
      );

      _peerConnection = await createPeerConnection({
        'iceServers': [
          {
            'urls': ['stun:stun.l.google.com:19302'],
          },
        ],
      });

      _peerConnection!.onIceCandidate = (RTCIceCandidate candidate) {
        onSignalingMessage(
          _createMessage('ice', {
            'candidate': candidate.candidate,
            'sdpMid': candidate.sdpMid,
            'sdpMLineIndex': candidate.sdpMLineIndex,
          }),
        );
      };

      _peerConnection!.onConnectionState = (RTCPeerConnectionState state) {
        debugPrint('WebRTC connection state: $state');
        onStatus?.call('WebRTC: соединение $state');
      };

      _localStream!.getTracks().forEach((track) {
        _peerConnection!.addTrack(track, _localStream!);
      });

      final offer = await _peerConnection!.createOffer();
      await _peerConnection!.setLocalDescription(offer);

      onSignalingMessage(
        _createMessage('offer', {'sdp': offer.sdp, 'type': offer.type}),
      );
      onStatus?.call('WebRTC: offer отправлен Master');
    } catch (e) {
      debugPrint('Error starting screen sharing: $e');
      onStatus?.call('WebRTC: ошибка запуска трансляции: $e');
      await stopScreenSharing();
    }
  }

  Future<void> stopScreenSharing() async {
    _localStream?.getTracks().forEach((track) => track.stop());
    await _localStream?.dispose();
    _localStream = null;

    await _peerConnection?.close();
    _peerConnection = null;
    _pendingRemoteCandidates.clear();
  }

  Future<void> handleSignalingMessage(Map<String, dynamic> payload) async {
    if (_peerConnection == null) return;

    final type = payload['type'];
    if (type == 'answer') {
      final sdp = payload['sdp'];
      await _peerConnection!.setRemoteDescription(
        RTCSessionDescription(sdp, type),
      );
      await _flushPendingRemoteCandidates();
    } else if (type == 'ice') {
      await _addRemoteCandidate(payload);
    }
  }

  Future<void> _addRemoteCandidate(Map<String, dynamic> payload) async {
    final candidate = payload['candidate'];
    final sdpMid = payload['sdpMid'];
    final sdpMLineIndex = payload['sdpMLineIndex'];
    if (candidate == null || sdpMid == null || sdpMLineIndex == null) return;

    final iceCandidate = RTCIceCandidate(candidate, sdpMid, sdpMLineIndex);
    final remoteDescription = await _peerConnection?.getRemoteDescription();
    if (remoteDescription == null) {
      _pendingRemoteCandidates.add(iceCandidate);
      return;
    }

    await _peerConnection!.addCandidate(iceCandidate);
  }

  Future<void> _flushPendingRemoteCandidates() async {
    final peerConnection = _peerConnection;
    if (peerConnection == null || _pendingRemoteCandidates.isEmpty) return;

    final candidates = List<RTCIceCandidate>.of(_pendingRemoteCandidates);
    _pendingRemoteCandidates.clear();
    for (final candidate in candidates) {
      await peerConnection.addCandidate(candidate);
    }
  }

  RemoteMessage _createMessage(String type, Map<String, dynamic> data) {
    return RemoteMessage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      type: MessageType.webrtcSignaling,
      senderId: studentId,
      targetId: teacherId,
      payload: {'type': type, ...data},
      timestamp: DateTime.now(),
    );
  }

  Future<void> dispose() async {
    await stopScreenSharing();
  }
}
