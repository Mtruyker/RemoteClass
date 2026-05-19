part of 'student_cubit.dart';

class StudentState extends Equatable {
  final bool isScanning;
  final bool isConnecting;
  final bool isReconnecting;
  final bool isConnected;
  final Session? currentSession;
  final bool isDemonstrationActive;
  final bool isScreenLocked;
  final String? lastMessage;
  final int lastMessageSequence;
  final List<DiscoveryInfo> discoveredTeachers;
  final String? statusMessage;
  final String? lastRemoteInput;
  final String streamQuality;
  final int streamMaxWidth;
  final int streamJpegQuality;
  final int streamIntervalMs;
  final bool isAutostartSupported;
  final bool isAutostartEnabled;
  final String classKey;

  const StudentState({
    this.isScanning = false,
    this.isConnecting = false,
    this.isReconnecting = false,
    this.isConnected = false,
    this.currentSession,
    this.isDemonstrationActive = false,
    this.isScreenLocked = false,
    this.lastMessage,
    this.lastMessageSequence = 0,
    this.discoveredTeachers = const [],
    this.statusMessage,
    this.lastRemoteInput,
    this.streamQuality = 'Balanced',
    this.streamMaxWidth = 800,
    this.streamJpegQuality = 45,
    this.streamIntervalMs = 500,
    this.isAutostartSupported = false,
    this.isAutostartEnabled = false,
    this.classKey = '',
  });

  StudentState copyWith({
    bool? isScanning,
    bool? isConnecting,
    bool? isReconnecting,
    bool? isConnected,
    Session? currentSession,
    bool? isDemonstrationActive,
    bool? isScreenLocked,
    String? lastMessage,
    int? lastMessageSequence,
    List<DiscoveryInfo>? discoveredTeachers,
    String? statusMessage,
    String? lastRemoteInput,
    String? streamQuality,
    int? streamMaxWidth,
    int? streamJpegQuality,
    int? streamIntervalMs,
    bool? isAutostartSupported,
    bool? isAutostartEnabled,
    String? classKey,
  }) {
    return StudentState(
      isScanning: isScanning ?? this.isScanning,
      isConnecting: isConnecting ?? this.isConnecting,
      isReconnecting: isReconnecting ?? this.isReconnecting,
      isConnected: isConnected ?? this.isConnected,
      currentSession: currentSession ?? this.currentSession,
      isDemonstrationActive:
          isDemonstrationActive ?? this.isDemonstrationActive,
      isScreenLocked: isScreenLocked ?? this.isScreenLocked,
      lastMessage: lastMessage ?? this.lastMessage,
      lastMessageSequence: lastMessageSequence ?? this.lastMessageSequence,
      discoveredTeachers: discoveredTeachers ?? this.discoveredTeachers,
      statusMessage: statusMessage ?? this.statusMessage,
      lastRemoteInput: lastRemoteInput ?? this.lastRemoteInput,
      streamQuality: streamQuality ?? this.streamQuality,
      streamMaxWidth: streamMaxWidth ?? this.streamMaxWidth,
      streamJpegQuality: streamJpegQuality ?? this.streamJpegQuality,
      streamIntervalMs: streamIntervalMs ?? this.streamIntervalMs,
      isAutostartSupported: isAutostartSupported ?? this.isAutostartSupported,
      isAutostartEnabled: isAutostartEnabled ?? this.isAutostartEnabled,
      classKey: classKey ?? this.classKey,
    );
  }

  @override
  List<Object?> get props => [
    isScanning,
    isConnecting,
    isReconnecting,
    isConnected,
    currentSession,
    isDemonstrationActive,
    isScreenLocked,
    lastMessage,
    lastMessageSequence,
    discoveredTeachers,
    statusMessage,
    lastRemoteInput,
    streamQuality,
    streamMaxWidth,
    streamJpegQuality,
    streamIntervalMs,
    isAutostartSupported,
    isAutostartEnabled,
    classKey,
  ];
}
