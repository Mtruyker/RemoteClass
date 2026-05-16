import 'dart:async';
import 'package:flutter_webrtc/flutter_webrtc.dart' hide MessageType;
import '../core/models/message.dart';

typedef SignalingCallback = void Function(RemoteMessage message);

class TeacherWebRTCService {
  final String teacherId;
  final SignalingCallback onSignalingMessage;

  final Map<String, RTCPeerConnection> _peerConnections = {};
  final Map<String, RTCVideoRenderer> _renderers = {};
  final Map<String, List<RTCIceCandidate>> _pendingRemoteCandidates = {};

  TeacherWebRTCService({
    required this.teacherId,
    required this.onSignalingMessage,
  });

  Future<RTCVideoRenderer> getOrCreateRenderer(String deviceId) async {
    if (!_renderers.containsKey(deviceId)) {
      final renderer = RTCVideoRenderer();
      await renderer.initialize();
      _renderers[deviceId] = renderer;
    }
    return _renderers[deviceId]!;
  }

  Future<void> handleSignalingMessage(
    String deviceId,
    Map<String, dynamic> payload,
  ) async {
    final type = payload['type'];

    if (type == 'offer') {
      final sdp = payload['sdp'];
      await _peerConnections.remove(deviceId)?.close();

      final peerConnection = await createPeerConnection({
        'iceServers': [
          {
            'urls': ['stun:stun.l.google.com:19302'],
          },
        ],
      });

      _peerConnections[deviceId] = peerConnection;

      final renderer = await getOrCreateRenderer(deviceId);

      void attachStream(MediaStream stream) {
        renderer.srcObject = stream;
      }

      peerConnection.onAddStream = attachStream;
      peerConnection.onTrack = (RTCTrackEvent event) {
        if (event.streams.isNotEmpty) {
          attachStream(event.streams.first);
        }
      };

      peerConnection.onIceCandidate = (RTCIceCandidate candidate) {
        onSignalingMessage(
          _createMessage(deviceId, 'ice', {
            'candidate': candidate.candidate,
            'sdpMid': candidate.sdpMid,
            'sdpMLineIndex': candidate.sdpMLineIndex,
          }),
        );
      };

      await peerConnection.setRemoteDescription(
        RTCSessionDescription(sdp, type),
      );
      await _flushPendingRemoteCandidates(deviceId);

      final answer = await peerConnection.createAnswer();
      await peerConnection.setLocalDescription(answer);

      onSignalingMessage(
        _createMessage(deviceId, 'answer', {
          'sdp': answer.sdp,
          'type': answer.type,
        }),
      );
    } else if (type == 'ice') {
      await _addRemoteCandidate(deviceId, payload);
    }
  }

  Future<void> _addRemoteCandidate(
    String deviceId,
    Map<String, dynamic> payload,
  ) async {
    final candidate = payload['candidate'];
    final sdpMid = payload['sdpMid'];
    final sdpMLineIndex = payload['sdpMLineIndex'];
    if (candidate == null || sdpMid == null || sdpMLineIndex == null) return;

    final iceCandidate = RTCIceCandidate(candidate, sdpMid, sdpMLineIndex);
    final peerConnection = _peerConnections[deviceId];
    final remoteDescription = await peerConnection?.getRemoteDescription();
    if (peerConnection == null || remoteDescription == null) {
      _pendingRemoteCandidates
          .putIfAbsent(deviceId, () => [])
          .add(iceCandidate);
      return;
    }

    await peerConnection.addCandidate(iceCandidate);
  }

  Future<void> _flushPendingRemoteCandidates(String deviceId) async {
    final peerConnection = _peerConnections[deviceId];
    final candidates = _pendingRemoteCandidates.remove(deviceId);
    if (peerConnection == null || candidates == null) return;

    for (final candidate in candidates) {
      await peerConnection.addCandidate(candidate);
    }
  }

  RemoteMessage _createMessage(
    String targetId,
    String type,
    Map<String, dynamic> data,
  ) {
    return RemoteMessage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      type: MessageType.webrtcSignaling,
      senderId: teacherId,
      targetId: targetId,
      payload: {'type': type, ...data},
      timestamp: DateTime.now(),
    );
  }

  Future<void> removeDevice(String deviceId) async {
    final pc = _peerConnections.remove(deviceId);
    await pc?.close();
    _pendingRemoteCandidates.remove(deviceId);

    final renderer = _renderers.remove(deviceId);
    renderer?.srcObject = null;
    await renderer?.dispose();
  }

  Future<void> dispose() async {
    for (final pc in _peerConnections.values) {
      await pc.close();
    }
    _peerConnections.clear();
    _pendingRemoteCandidates.clear();

    for (final renderer in _renderers.values) {
      renderer.srcObject = null;
      await renderer.dispose();
    }
    _renderers.clear();
  }
}
