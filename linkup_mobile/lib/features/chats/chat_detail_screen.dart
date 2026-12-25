import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/theme/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/socket/socket_service.dart';

class ChatDetailScreen extends StatefulWidget {
  final String title;
  final String? conversationId;
  final String? targetUserId;
  final String? recipientId;
  final bool isGroup;

  const ChatDetailScreen({
    super.key,
    required this.title,
    this.conversationId,
    this.targetUserId,
    this.recipientId,
    this.isGroup = false,
  });

  @override
  State<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends State<ChatDetailScreen> {
  final TextEditingController _msgCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final ImagePicker _picker = ImagePicker();

  String? _activeConvId;
  List<dynamic> _messages = [];
  bool _isLoading = true;
  bool _isSending = false;
  String? _myUserId;
  String _onlineStatusText = '';
  bool _isUserOnline = false;

  bool get _isDeletedUser => widget.title == 'Silinmiş Hesap' || (widget.targetUserId == null && widget.recipientId == null && !widget.isGroup);

  @override
  void initState() {
    super.initState();
    SocketService.init();
    _myUserId = ApiClient.currentUserId;
    _activeConvId = widget.conversationId;
    _initChat();
    _fetchUserStatus();
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    if (_activeConvId != null) {
      SocketService.leaveRoom(_activeConvId!);
    }
    SocketService.socket?.off('new_message');
    SocketService.socket?.off('newMessage');
    SocketService.socket?.off('event_deleted');
    SocketService.socket?.off('user_status_changed');
    super.dispose();
  }

  Future<void> _fetchUserStatus() async {
    if (widget.isGroup) {
      if (mounted) {
        setState(() {
          _onlineStatusText = 'Etkinlik Grubu';
          _isUserOnline = false;
        });
      }
      return;
    }

    if (_isDeletedUser) {
      if (mounted) {
        setState(() {
          _onlineStatusText = 'Hesap silindi';
          _isUserOnline = false;
        });
      }
      return;
    }

    final targetId = widget.targetUserId ?? widget.recipientId;
    if (targetId == null || targetId.isEmpty) {
      if (mounted) setState(() => _onlineStatusText = '');
      return;
    }

    try {
      final res = await ApiClient.dio.get('/users/$targetId');
      final data = res.data;

      final userObj = (data is Map && data['user'] is Map)
          ? data['user']
          : (data is Map ? data : {});
      final settings = (userObj['settings'] is Map)
          ? userObj['settings']
          : ((data is Map && data['settings'] is Map) ? data['settings'] : {});

      final dynamic rawHide = settings['hideOnlineStatus'] ??
          userObj['hideOnlineStatus'] ??
          (data is Map ? data['hideOnlineStatus'] : null);

      final bool isHidden = rawHide == true || rawHide == 'true' || rawHide == 1;
      final bool isOnline = userObj['isOnline'] == true || data['isOnline'] == true;

      if (mounted) {
        setState(() {
          if (isHidden) {
            _onlineStatusText = '';
            _isUserOnline = false;
          } else {
            _isUserOnline = isOnline;
            _onlineStatusText = isOnline ? 'Çevrimiçi' : 'Çevrimdışı';
          }
        });
      }
    } catch (e) {
      debugPrint('[Fetch User Status Error]: $e');
      if (mounted) {
        setState(() {
          _onlineStatusText = 'Hesap silindi';
          _isUserOnline = false;
        });
      }
    }
  }

  Future<void> _initChat() async {
    final target = widget.targetUserId ?? widget.recipientId;

    if (_activeConvId == null && target != null) {
      try {
        final convsRes = await ApiClient.dio.get('/chat/conversations');
        final List<dynamic> allConvs = convsRes.data ?? [];

        for (var c in allConvs) {
          if (c['isGroup'] == false || c['isGroup'] == null) {
            final participants = (c['participants'] as List<dynamic>?) ?? [];
            final hasUser = participants.any((p) => (p['userId'] ?? p['user']?['id']) == target);
            if (hasUser) {
              _activeConvId = c['id'];
              break;
            }
          }
        }

        if (_activeConvId == null) {
          final res = await ApiClient.dio.post('/chat/conversations/direct', data: {
            'targetUserId': target,
          });
          _activeConvId = res.data?['id'];
        }
      } catch (e) {
        debugPrint('[Chat Error] Direct conversation fetch error: $e');
      }
    }

    if (_activeConvId != null) {
      await _fetchMessages();
      _listenSocket();
    } else {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchMessages() async {
    try {
      final res = await ApiClient.dio.get('/chat/conversations/$_activeConvId/messages');
      if (mounted) {
        setState(() {
          _messages = res.data ?? [];
          _isLoading = false;
        });
        _scrollToBottom();
      }
    } catch (e) {
      debugPrint('[Fetch Messages Error]: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _listenSocket() {
    if (_activeConvId == null) return;
    SocketService.joinRoom(_activeConvId!);
    SocketService.markRead(_activeConvId!);

    void handleIncomingMessage(dynamic data) {
      if (data != null && mounted) {
        final newId = data['id'];
        final exists = _messages.any((m) => m['id'] == newId);
        if (!exists) {
          setState(() {
            _messages.add(data);
          });
          _scrollToBottom();
        }
      }
    }

    void handleEventDeleted(dynamic data) {
      if (!mounted) return;
      final deletedConvId = data?['conversationId'];
      if (deletedConvId == _activeConvId) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            backgroundColor: const Color(0xFF1E293B),
            title: const Text('Etkinlik İptal Edildi', style: TextStyle(color: Colors.white)),
            content: Text(
              data?['message'] ?? 'Bu etkinlik organizatör tarafından iptal edildi ve silindi.',
              style: const TextStyle(color: Colors.white70),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  if (mounted) Navigator.of(context).pop();
                },
                child: const Text('Tamam', style: TextStyle(color: AppColors.primary)),
              ),
            ],
          ),
        );
      }
    }

    void handleStatusChanged(dynamic data) {
      final target = widget.targetUserId ?? widget.recipientId;
      if (data != null && data['userId'] == target && mounted) {
        final bool isOnline = data['isOnline'] == true;
        setState(() {
          _isUserOnline = isOnline;
          _onlineStatusText = isOnline ? 'Çevrimiçi' : 'Çevrimdışı';
        });
      }
    }

    SocketService.socket?.off('new_message');
    SocketService.socket?.off('newMessage');
    SocketService.socket?.off('event_deleted');
    SocketService.socket?.off('user_status_changed');

    SocketService.socket?.on('new_message', handleIncomingMessage);
    SocketService.socket?.on('newMessage', handleIncomingMessage);
    SocketService.socket?.on('event_deleted', handleEventDeleted);
    SocketService.socket?.on('user_status_changed', handleStatusChanged);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent + 70,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _formatMessageTime(dynamic dateVal) {
    if (dateVal == null) return '';
    try {
      final dt = DateTime.parse(dateVal.toString()).toLocal();
      final h = dt.hour.toString().padLeft(2, '0');
      final m = dt.minute.toString().padLeft(2, '0');
      return '$h:$m';
    } catch (_) {
      return '';
    }
  }

  Future<void> _sendMessage({String? content, String? mediaUrl}) async {
    if (_isDeletedUser) return;
    if ((content == null || content.trim().isEmpty) && mediaUrl == null) return;

    final target = widget.targetUserId ?? widget.recipientId;
    final textToSend = content?.trim();
    _msgCtrl.clear();
    setState(() => _isSending = true);

    try {
      if (_activeConvId == null && target != null) {
        final res = await ApiClient.dio.post('/chat/conversations/direct', data: {
          'targetUserId': target,
        });
        _activeConvId = res.data?['id'];
        _listenSocket();
      }

      if (_activeConvId == null) {
        throw Exception('Sohbet odası başlatılamadı.');
      }

      final payload = {
        if (textToSend != null && textToSend.isNotEmpty) 'content': textToSend,
        if (mediaUrl != null) 'mediaUrl': mediaUrl,
      };

      final res = await ApiClient.dio.post(
        '/chat/conversations/$_activeConvId/messages',
        data: payload,
      );

      if (mounted && res.data != null) {
        final newId = res.data['id'];
        final exists = _messages.any((m) => m['id'] == newId);

        if (!exists) {
          setState(() {
            _messages.add(res.data);
          });
          _scrollToBottom();
        }
      }
    } on DioException catch (e) {
      debugPrint('[Message Send DioException]: ${e.response?.statusCode} -> ${e.response?.data}');
      if (textToSend != null && textToSend.isNotEmpty) {
        _msgCtrl.text = textToSend;
      }
      if (mounted) {
        final serverMsg = e.response?.data?['message'] ??
            e.response?.data?['error']?['message'] ??
            'Mesaj iletilemedi.';
        final displayMsg = serverMsg is List ? serverMsg.join('\n') : serverMsg.toString();

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              displayMsg,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
            ),
            backgroundColor: e.response?.statusCode == 403
                ? Colors.amber.shade900
                : AppColors.error,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      debugPrint('[Message Send Error]: $e');
      if (textToSend != null && textToSend.isNotEmpty) {
        _msgCtrl.text = textToSend;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _pickAndSendImage() async {
    if (_isDeletedUser) return;
    final picked = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked == null) return;

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fotoğraf yükleniyor...'), duration: Duration(seconds: 1)),
      );
    }

    try {
      final bytes = await picked.readAsBytes();
      final base64String = base64Encode(bytes);

      final res = await ApiClient.dio.post(
        '/media/upload',
        queryParameters: {'type': 'chats'},
        data: {
          'base64Data': base64String,
          'fileName': picked.name.isNotEmpty ? picked.name : 'image.jpg',
        },
      );

      final url = res.data?['originalUrl'];
      if (url != null) {
        await _sendMessage(mediaUrl: url);
      } else {
        throw Exception('Görsel URL alınamadı');
      }
    } catch (e) {
      debugPrint('[Chat Media Upload Error]: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Fotoğraf yüklenemedi. Lütfen tekrar deneyin.'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            if (_onlineStatusText.isNotEmpty)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!widget.isGroup && !_isDeletedUser) ...[
                    Container(
                      width: 7,
                      height: 7,
                      margin: const EdgeInsets.only(right: 5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _isUserOnline ? Colors.greenAccent : Colors.grey.shade400,
                      ),
                    ),
                  ],
                  Text(
                    _onlineStatusText,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: _isDeletedUser
                          ? Colors.grey.shade400
                          : (widget.isGroup
                              ? Colors.white60
                              : (_isUserOnline ? Colors.greenAccent : Colors.white60)),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty
                    ? Center(
                        child: Text(
                          _isDeletedUser
                              ? 'Bu hesap kapatılmış.'
                              : 'Henüz mesaj yok.\nİlk mesajı sen gönder!',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        itemCount: _messages.length,
                        itemBuilder: (ctx, idx) {
                          final msg = _messages[idx];
                          final senderId = msg['senderId'] ?? msg['sender']?['id'];
                          final bool isMe = senderId == _myUserId;
                          final hasMedia = msg['mediaUrl'] != null && msg['mediaUrl'].toString().isNotEmpty;
                          final senderName = msg['sender']?['fullName'] ?? (_isDeletedUser ? 'Silinmiş Hesap' : 'Üye');
                          final timeStr = _formatMessageTime(msg['createdAt']);

                          return Align(
                            alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              constraints: BoxConstraints(
                                maxWidth: MediaQuery.of(context).size.width * 0.76,
                              ),
                              decoration: BoxDecoration(
                                color: isMe ? AppColors.primary : const Color(0xFF273549),
                                borderRadius: BorderRadius.only(
                                  topLeft: const Radius.circular(16),
                                  topRight: const Radius.circular(16),
                                  bottomLeft: Radius.circular(isMe ? 16 : 4),
                                  bottomRight: Radius.circular(isMe ? 4 : 16),
                                ),
                                border: Border.all(
                                  color: isMe ? Colors.transparent : Colors.white.withValues(alpha: 0.1),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                                children: [
                                  if (!isMe && widget.isGroup) ...[
                                    Text(
                                      senderName,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.secondary,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                  ],
                                  if (hasMedia) ...[
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Image.network(
                                        ApiClient.formatUrl(msg['mediaUrl']),
                                        fit: BoxFit.cover,
                                        loadingBuilder: (c, w, p) => p == null
                                            ? w
                                            : const Padding(
                                                padding: EdgeInsets.all(20),
                                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                              ),
                                        errorBuilder: (_, __, ___) => const Icon(Icons.broken_image, color: Colors.white54),
                                      ),
                                    ),
                                    if (msg['content'] != null && msg['content'].toString().isNotEmpty)
                                      const SizedBox(height: 6),
                                  ],
                                  if (msg['content'] != null && msg['content'].toString().isNotEmpty)
                                    Text(
                                      msg['content'],
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        color: Colors.white,
                                        height: 1.3,
                                      ),
                                    ),
                                  const SizedBox(height: 3),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        timeStr,
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: Colors.white.withValues(alpha: 0.65),
                                        ),
                                      ),
                                      if (isMe) ...[
                                        const SizedBox(width: 4),
                                        Icon(
                                          Icons.done_all_rounded,
                                          size: 13,
                                          color: Colors.white.withValues(alpha: 0.8),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
          SafeArea(
            child: _isDeletedUser
                ? Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: const BoxDecoration(
                      color: Color(0xFF1E293B),
                      border: Border(top: BorderSide(color: Colors.white10)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.info_outline_rounded, size: 16, color: Colors.grey.shade400),
                        const SizedBox(width: 8),
                        Text(
                          'Bu hesap silindiği için artık mesaj gönderilemez.',
                          style: TextStyle(
                            color: Colors.grey.shade400,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  )
                : Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: const BoxDecoration(
                      color: Color(0xFF1E293B),
                      border: Border(top: BorderSide(color: Colors.white10)),
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.photo_camera_back_outlined, color: AppColors.primary),
                          onPressed: _pickAndSendImage,
                        ),
                        Expanded(
                          child: TextField(
                            controller: _msgCtrl,
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              hintText: 'Mesaj yazın...',
                              hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.4)),
                              filled: true,
                              fillColor: const Color(0xFF0F172A),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide.none,
                              ),
                            ),
                            onSubmitted: (val) => _sendMessage(content: val),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            shape: const CircleBorder(),
                          ),
                          icon: _isSending
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                              : const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                          onPressed: _isSending ? null : () => _sendMessage(content: _msgCtrl.text),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
