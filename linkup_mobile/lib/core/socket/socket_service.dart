import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as socket_io;
import '../api/api_client.dart';

class SocketService {
  static socket_io.Socket? _socket;
  static bool get isConnected => _socket?.connected ?? false;

  static void init() {
    // Halihazırda bağlıysa tekrar başlatma
    if (_socket != null && _socket!.connected) return;

    // Token kontrolü: Hem currentToken hem accessToken kontrol ediliyor
    final token = ApiClient.currentToken ?? ApiClient.accessToken;
    if (token == null || token.isEmpty) {
      if (kDebugMode) {
        print('⚠️ [Socket.IO] Token bulunamadığı için bağlantı başlatılamadı.');
      }
      return;
    }

    String baseUrl = ApiClient.baseUrl.replaceAll('/api', '');
    if (baseUrl.endsWith('/')) {
      baseUrl = baseUrl.substring(0, baseUrl.length - 1);
    }

    if (kDebugMode) {
      print('⚡ [Socket.IO] Bağlanılıyor: $baseUrl');
    }

    _socket = socket_io.io(
      baseUrl,
      socket_io.OptionBuilder()
          .setTransports(['websocket', 'polling']) // websocket fallback polling
          .enableAutoConnect()
          .enableReconnection()
          .setAuth({'token': token})
          .setExtraHeaders({'Authorization': 'Bearer $token'})
          .build(),
    );

    _socket!.onConnect((_) {
      if (kDebugMode) {
        print('⚡ [Socket.IO] Bağlantı sağlandı! Socket ID: ${_socket!.id}');
      }
    });

    _socket!.onDisconnect((reason) {
      if (kDebugMode) {
        print('⚡ [Socket.IO] Bağlantı koptu. Sebep: $reason');
      }
    });

    _socket!.onConnectError((err) {
      if (kDebugMode) {
        print('❌ [Socket.IO] Bağlantı Hatası: $err');
      }
    });

    _socket!.onError((err) {
      if (kDebugMode) {
        print('❌ [Socket.IO] Genel Hata: $err');
      }
    });

    _socket!.connect();
  }

  static socket_io.Socket? get socket {
    if (_socket == null || !_socket!.connected) {
      init();
    }
    return _socket;
  }

  static void joinRoom(String conversationId) {
    if (_socket == null || !_socket!.connected) {
      init();
    }
    if (kDebugMode) {
      print('⚡ [Socket.IO] join_room gönderiliyor: $conversationId');
    }
    _socket?.emit('join_room', {'conversationId': conversationId});
  }

  static void leaveRoom(String conversationId) {
    _socket?.emit('leave_room', {'conversationId': conversationId});
  }

  static void markRead(String conversationId) {
    _socket?.emit('mark_read', {'conversationId': conversationId});
  }

  static void disconnect() {
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
  }
}
