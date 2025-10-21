// lib/services/agora_service.dart
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:permission_handler/permission_handler.dart';

const String AGORA_APP_ID = '<YOUR_AGORA_APP_ID>';

class AgoraService {
  static RtcEngine? _engine;

  static Future<void> ensurePermissions() async {
    await [Permission.camera, Permission.microphone].request();
  }

  static Future<RtcEngine> initEngine() async {
    if (_engine != null) return _engine!;
    _engine = createAgoraRtcEngine();
    await _engine!.initialize(RtcEngineContext(appId: AGORA_APP_ID));
    await _engine!.enableVideo();
    return _engine!;
  }

  /// Join channel and register simple event handlers.
  /// onLocalUidAssigned will only be called if the SDK provides a non-null uid.
  static Future<void> joinChannel({
    required String token,
    required String channelId,
    required bool asBroadcaster,
    required void Function(int uid) onLocalUidAssigned,
    required void Function(int uid) onUserJoined,
    required void Function(int uid) onUserLeft,
  }) async {
    final engine = await initEngine();

    // register handlers, guarding for nullable uids
    engine.registerEventHandler(
      RtcEngineEventHandler(
        onJoinChannelSuccess: (connection, elapsed) {
          final int? maybeLocalUid = connection.localUid;
          if (maybeLocalUid != null) {
            onLocalUidAssigned(maybeLocalUid);
          }
        },
        onUserJoined: (connection, remoteUid, elapsed) {
          // remoteUid is non-nullable in many SDKs but guard just in case
          if (remoteUid != 0) {
            onUserJoined(remoteUid);
          }
        },
        onUserOffline: (connection, remoteUid, reason) {
          if (remoteUid != 0) {
            onUserLeft(remoteUid);
          }
        },
      ),
    );

    // set client role
    if (asBroadcaster) {
      await engine.setClientRole(role: ClientRoleType.clientRoleBroadcaster);
    } else {
      await engine.setClientRole(role: ClientRoleType.clientRoleAudience);
    }

    final options = const ChannelMediaOptions();
    await engine.joinChannel(
      token: token,
      channelId: channelId,
      uid: 0,
      options: options,
    );
  }

  static Future<void> leaveChannel() async {
    if (_engine == null) return;
    await _engine!.leaveChannel();
  }

  static Future<void> dispose() async {
    if (_engine == null) return;
    await _engine!.release();
    _engine = null;
  }

  static Future<void> muteLocalAudio(bool mute) async {
    await _engine?.muteLocalAudioStream(mute);
  }

  static Future<void> switchCamera() async => await _engine?.switchCamera();
}
