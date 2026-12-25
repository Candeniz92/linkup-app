import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/api/api_client.dart';
import 'chat_detail_screen.dart';
import '../../widgets/app_network_image.dart';

class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key});

  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  bool isLoading = true;
  List<dynamic> groupConversations = [];
  List<dynamic> directConversations = [];
  String? currentUserId;

  @override
  void initState() {
    super.initState();
    currentUserId = ApiClient.currentUserId;
    _fetchConversations();
  }

  Future<void> _fetchConversations() async {
    setState(() => isLoading = true);
    try {
      final res = await ApiClient.dio.get('/chat/conversations');
      final List<dynamic> all = res.data ?? [];

      final groups = <dynamic>[];
      final directs = <dynamic>[];

      for (var c in all) {
        if (c['isGroup'] == true || c['event'] != null) {
          groups.add(c);
        } else {
          directs.add(c);
        }
      }

      if (mounted) {
        setState(() {
          groupConversations = groups;
          directConversations = directs;
          isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('[Fetch Conversations Error]: $e');
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _deleteConversation(String conversationId, String title) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Sohbeti Sil',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          '"$title" ile olan sohbeti silmek istediğinize emin misiniz?\nBu işlem geri alınamaz.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('İptal', style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await ApiClient.dio.delete('/chat/conversations/$conversationId');

      if (mounted) {
        setState(() {
          directConversations.removeWhere((c) => c['id'] == conversationId);
          groupConversations.removeWhere((c) => c['id'] == conversationId);
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sohbet silindi.'),
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      debugPrint('[Delete Conversation Error]: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sohbet silinemedi. Lütfen tekrar deneyin.'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  String? _resolveChatPhoto(dynamic conv, dynamic otherUser) {
    final directChatPhoto = conv['chatPhoto'];
    if (directChatPhoto != null && directChatPhoto.toString().isNotEmpty) {
      return ApiClient.formatUrl(directChatPhoto.toString());
    }

    if (otherUser != null) {
      final raw = otherUser['photoUrl1'] ??
          otherUser['photoUrl'] ??
          otherUser['profile']?['photoUrl1'] ??
          otherUser['profile']?['photoUrl'];
      if (raw != null && raw.toString().isNotEmpty) {
        return ApiClient.formatUrl(raw.toString());
      }
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sohbetler', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _fetchConversations,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchConversations,
        child: isLoading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Text(
                      'Katıldığım Etkinlik Odaları',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.grey),
                    ),
                  ),
                  if (groupConversations.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: Text('Henüz katıldığınız bir etkinlik odası yok.', style: TextStyle(color: Colors.grey, fontSize: 13)),
                    )
                  else
                    SizedBox(
                      height: 100,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        itemCount: groupConversations.length,
                        itemBuilder: (context, index) {
                          final item = groupConversations[index];
                          final title = item['event']?['title'] ?? 'Etkinlik Odası';
                          return InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ChatDetailScreen(
                                    title: title,
                                    conversationId: item['id'],
                                    isGroup: true,
                                  ),
                                ),
                              );
                              _fetchConversations();
                            },
                            child: _buildEventRoomChip(title, Icons.groups_rounded, AppColors.primary),
                          );
                        },
                      ),
                    ),
                  const Divider(height: 24),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Text(
                      'Özel Mesajlar',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.grey),
                    ),
                  ),
                  if (directConversations.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                      child: Center(
                        child: Text('Henüz bir özel mesajınız bulunmuyor.', style: TextStyle(color: Colors.grey)),
                      ),
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: directConversations.length,
                      separatorBuilder: (_, __) => const Divider(height: 1, indent: 70),
                      itemBuilder: (context, index) {
                        final conv = directConversations[index];
                        final participants = (conv['participants'] as List<dynamic>?) ?? [];

                        final bool backendDeleted = conv['isDeletedAccount'] == true;
                        dynamic otherUser = conv['otherUser'];

                        dynamic otherParticipant;
                        if (otherUser == null) {
                          try {
                            otherParticipant = participants.firstWhere(
                              (p) => (p['userId']?.toString() ?? p['user']?['id']?.toString()) != currentUserId,
                            );
                            otherUser = otherParticipant?['user'];
                          } catch (_) {
                            otherParticipant = null;
                            otherUser = null;
                          }
                        }

                        final bool isDeleted = backendDeleted || (otherUser == null && otherParticipant == null);

                        final String displayName = isDeleted
                            ? 'Silinmiş Hesap'
                            : (conv['chatTitle'] ??
                                otherUser?['fullName'] ??
                                otherUser?['username'] ??
                                'Kullanıcı');

                        final formattedPhotoUrl = isDeleted ? null : _resolveChatPhoto(conv, otherUser);

                        final lastMsg = (conv['messages'] as List<dynamic>?)?.isNotEmpty == true
                            ? conv['messages'][0]['content']
                            : 'Sohbet başlatıldı';

                        final targetId = otherUser?['id'] ?? otherParticipant?['userId'];

                        return Dismissible(
                          key: ValueKey('conv_${conv['id']}'),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            color: Colors.redAccent.shade700,
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  'SİL',
                                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                ),
                                SizedBox(width: 8),
                                Icon(Icons.delete_forever_rounded, color: Colors.white, size: 26),
                              ],
                            ),
                          ),
                          confirmDismiss: (direction) async {
                            await _deleteConversation(conv['id'], displayName);
                            return false;
                          },
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                            leading: isDeleted
                                ? CircleAvatar(
                                    radius: 24,
                                    backgroundColor: Colors.grey.shade800,
                                    child: const Icon(Icons.person_off_rounded, color: Colors.white54, size: 22),
                                  )
                                : (formattedPhotoUrl != null && formattedPhotoUrl.isNotEmpty)
                                    ? AppNetworkImage(
                                        imageUrl: formattedPhotoUrl,
                                        width: 48,
                                        height: 48,
                                        borderRadius: 24,
                                      )
                                    : CircleAvatar(
                                        radius: 24,
                                        backgroundColor: AppColors.secondary.withValues(alpha: 0.2),
                                        child: Text(
                                          displayName.isNotEmpty ? displayName[0].toUpperCase() : '?',
                                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                            title: Text(
                              displayName,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: isDeleted ? Colors.grey.shade400 : null,
                              ),
                            ),
                            subtitle: Text(
                              lastMsg,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: isDark ? Colors.grey.shade400 : Colors.grey.shade600),
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 22),
                              tooltip: 'Sohbeti Sil',
                              onPressed: () => _deleteConversation(conv['id'], displayName),
                            ),
                            onLongPress: () => _deleteConversation(conv['id'], displayName),
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ChatDetailScreen(
                                    title: displayName,
                                    conversationId: conv['id'],
                                    targetUserId: isDeleted ? null : targetId,
                                    recipientId: isDeleted ? null : targetId,
                                    isGroup: false,
                                  ),
                                ),
                              );
                              _fetchConversations();
                            },
                          ),
                        );
                      },
                    ),
                ],
              ),
      ),
    );
  }

  Widget _buildEventRoomChip(String title, IconData icon, Color color) {
    return Container(
      width: 110,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: color.withValues(alpha: 0.2),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
