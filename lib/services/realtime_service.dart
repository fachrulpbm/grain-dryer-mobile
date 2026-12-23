import 'dart:convert';
import 'package:pusher_channels_flutter/pusher_channels_flutter.dart';

class RealtimeService {
  static final RealtimeService _instance = RealtimeService._internal();
  factory RealtimeService() => _instance;

  RealtimeService._internal();

  final PusherChannelsFlutter _pusher = PusherChannelsFlutter.getInstance();

  Future<void> connect({
    required String appKey,
    required String host,
    required int port,
    required String authEndpoint, // Laravel /broadcasting/auth
    required String token,
  }) async {
    await _pusher.init(
      apiKey: appKey,
      cluster: "mt1", // tetap isi meski Reverb self-host
      useTLS: false,
      host: host,
      port: port,
      authEndpoint: authEndpoint,
      authParams: {"Authorization": "Bearer $token"},
      onConnectionStateChange: (state) =>
          print("Pusher state: ${state.currentState}"),
      onError: (msg, code, e) =>
          print("Pusher error: $msg code: $code exception: $e"),
      onEvent: (event) {
        print("Event: ${event.eventName} data: ${event.data}");
      },
    );

    await _pusher.connect();
  }

  Future<void> subscribeDryerChannel(int dryerId,
      void Function(Map<String, dynamic>) onData) async {
    await _pusher.subscribe(
      channelName: "private-dryer.$dryerId",
      onEvent: (event) {
        if (event.eventName == "dashboard.updated") {
          final decoded = jsonDecode(event.data);
          onData(decoded);
        }
      },
    );
  }

  Future<void> disconnect() async {
    await _pusher.disconnect();
  }
}
