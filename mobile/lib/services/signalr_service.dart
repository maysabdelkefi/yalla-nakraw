import 'package:signalr_netcore/signalr_client.dart';
import 'api.dart';

class SignalRService {
  static HubConnection? _hub;

  static HubConnection get hub => _hub!;

  static Future<void> connect() async {
    if (_hub != null && _hub!.state == HubConnectionState.Connected) return;

    final url = '${Api.baseUrl}/hubs/studyroom';

    _hub = HubConnectionBuilder()
        .withUrl(
          url,
          options: HttpConnectionOptions(
            accessTokenFactory: () async => Api.token ?? '',
          ),
        )
        .withAutomaticReconnect()
        .build();

    await _hub!.start();
  }

  static Future<void> joinRoom(int roomId) async {
    await connect();
    await _hub?.invoke('JoinRoom', args: [roomId]);
  }

  static Future<void> leaveRoom(int roomId) async {
    if (_hub?.state == HubConnectionState.Connected) {
      await _hub?.invoke('LeaveRoom', args: [roomId]);
    }
  }

  static Future<void> sendMessage(int roomId, String text) async {
    if (_hub?.state == HubConnectionState.Connected) {
      await _hub?.invoke('SendMessage', args: [roomId, text]);
    }
  }

  static void disconnect() {
    _hub?.stop();
    _hub = null;
  }
}