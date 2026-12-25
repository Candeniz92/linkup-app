import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/theme/app_theme.dart';
import '../../core/api/api_client.dart';
import '../chats/chat_detail_screen.dart';
import '../../widgets/app_network_image.dart';

class EventDetailScreen extends StatefulWidget {
  final Map<String, dynamic> event;
  final VoidCallback onRefresh;

  const EventDetailScreen({
    super.key,
    required this.event,
    required this.onRefresh,
  });

  @override
  State<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends State<EventDetailScreen> {
  List<dynamic> _participants = [];
  bool _isLoadingParticipants = true;
  bool _isJoining = false;
  bool _isDeleting = false;
  String? _currentUserId;

  @override
  void initState() {
    super.initState();
    _currentUserId = ApiClient.currentUserId;
    _fetchParticipants();
  }

  String _formatDate(dynamic dateVal) {
    if (dateVal == null) return 'Tarih Belirtilmedi';
    try {
      final dt = DateTime.parse(dateVal.toString()).toLocal();
      final months = [
        'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran',
        'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'
      ];
      final day = dt.day;
      final month = months[dt.month - 1];
      final year = dt.year;
      final hour = dt.hour.toString().padLeft(2, '0');
      final minute = dt.minute.toString().padLeft(2, '0');
      return '$day $month $year, $hour:$minute';
    } catch (_) {
      return dateVal.toString();
    }
  }

  String? _extractPhoto(dynamic userObj, {int slot = 1}) {
    if (userObj == null) return null;

    final key1 = slot == 1 ? 'photoUrl1' : 'photoUrl2';
    final keyFallback = slot == 1 ? 'photoUrl' : null;

    if (userObj[key1] != null && userObj[key1].toString().isNotEmpty) {
      return userObj[key1].toString();
    }
    if (userObj['profile'] is Map && userObj['profile'][key1] != null) {
      return userObj['profile'][key1].toString();
    }
    if (userObj['user'] is Map) {
      if (userObj['user'][key1] != null) return userObj['user'][key1].toString();
      if (userObj['user']['profile'] is Map && userObj['user']['profile'][key1] != null) {
        return userObj['user']['profile'][key1].toString();
      }
    }
    if (keyFallback != null && userObj[keyFallback] != null) {
      return userObj[keyFallback].toString();
    }
    return null;
  }

  List<String> _extractAllPhotos(dynamic userObj) {
    final List<String> list = [];
    final p1 = _extractPhoto(userObj, slot: 1);
    final p2 = _extractPhoto(userObj, slot: 2);
    if (p1 != null && p1.isNotEmpty) list.add(p1);
    if (p2 != null && p2.isNotEmpty && p2 != p1) list.add(p2);
    return list;
  }

  Future<void> _fetchParticipants() async {
    try {
      final res = await ApiClient.dio.get('/events/${widget.event['id']}/participants');
      if (mounted) {
        setState(() {
          _participants = res.data ?? [];
          _isLoadingParticipants = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingParticipants = false);
    }
  }

  void _goToChat(String? conversationId) {
    if (conversationId != null && conversationId.isNotEmpty) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatDetailScreen(
            title: widget.event['title'] ?? 'Etkinlik Grubu',
            conversationId: conversationId,
            isGroup: true,
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sohbet odası henüz aktif değil.'), backgroundColor: AppColors.error),
      );
    }
  }

  Future<void> _joinEvent() async {
    final bool alreadyJoined = widget.event['isHost'] == true || widget.event['isJoined'] == true;
    if (alreadyJoined) {
      _goToChat(widget.event['conversationId']);
      return;
    }

    setState(() => _isJoining = true);

    double lat = 38.4350;
    double lng = 27.1400;

    try {
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium,
        timeLimit: const Duration(seconds: 4),
      );
      lat = pos.latitude;
      lng = pos.longitude;
    } catch (_) {}

    try {
      final res = await ApiClient.dio.post('/events/${widget.event['id']}/join', data: {
        'lat': lat,
        'lng': lng,
      });

      final conversationId = res.data?['conversationId'] ?? widget.event['conversationId'];

      if (mounted) {
        widget.onRefresh();

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Etkinliğe başarıyla katıldınız! Grup sohbetine aktarılıyorsunuz...'),
            backgroundColor: AppColors.success,
          ),
        );

        if (conversationId != null) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => ChatDetailScreen(
                title: widget.event['title'] ?? 'Etkinlik Grubu',
                conversationId: conversationId.toString(),
                isGroup: true,
              ),
            ),
          );
        } else {
          Navigator.pop(context);
        }
      }
    } on DioException catch (e) {
      final msg = e.response?.data?['message'] ?? 'Katılım sağlanamadı.';
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg.toString()), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isJoining = false);
    }
  }

  Future<void> _confirmDeleteEvent() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Etkinliği Sil'),
        content: const Text('Bu etkinliği silmek istediğinize emin misiniz? Bağlı grup sohbeti ve tüm katılımcı kayıtları da silinecektir.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Evet, Sil', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isDeleting = true);
    try {
      await ApiClient.dio.delete('/events/${widget.event['id']}');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Etkinlik başarıyla silindi.'),
            backgroundColor: AppColors.success,
          ),
        );
        widget.onRefresh();
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Etkinlik silinemedi.'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  Future<void> _confirmRemoveParticipant(String targetUserId, String participantName) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Katılımcıyı Çıkar'),
        content: Text('$participantName adlı kullanıcıyı etkinlikten ve grup sohbetinden çıkarmak istediğinize emin misiniz?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Çıkar', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await ApiClient.dio.delete('/events/${widget.event['id']}/participants/$targetUserId');
      if (mounted) {
        setState(() {
          _participants.removeWhere((p) => p['userId'] == targetUserId);
          if (widget.event['currentGuests'] != null && widget.event['currentGuests'] > 1) {
            widget.event['currentGuests'] = widget.event['currentGuests'] - 1;
          }
        });
        widget.onRefresh();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$participantName etkinlikten çıkarıldı.'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } on DioException catch (e) {
      final msg = e.response?.data?['message'] ?? 'Katılımcı çıkarılamadı.';
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg.toString()), backgroundColor: AppColors.error),
        );
      }
    }
  }

  void _openImageGallery(List<String> images, int initialIndex, String userName) {
    if (images.isEmpty) return;

    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.85),
      builder: (_) {
        int currentIndex = initialIndex;
        final pageCtrl = PageController(initialPage: initialIndex);

        return StatefulBuilder(
          builder: (dialogCtx, setModalState) {
            return BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: Dialog(
                backgroundColor: Colors.transparent,
                insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480, maxHeight: 680),
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.5),
                          blurRadius: 28,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(18, 14, 12, 10),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      userName,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (images.length > 1) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        '${currentIndex + 1} / ${images.length}',
                                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(width: 8),
                                  IconButton(
                                    icon: const Icon(Icons.close_rounded, color: Colors.white, size: 22),
                                    onPressed: () => Navigator.pop(dialogCtx),
                                  ),
                                ],
                              ),
                              if (images.length > 1) ...[
                                const SizedBox(height: 8),
                                Row(
                                  children: List.generate(images.length, (idx) {
                                    final isActive = idx == currentIndex;
                                    return Expanded(
                                      child: Container(
                                        margin: EdgeInsets.only(right: idx == images.length - 1 ? 0 : 6),
                                        height: 3,
                                        decoration: BoxDecoration(
                                          color: isActive ? AppColors.primary : Colors.white.withValues(alpha: 0.25),
                                          borderRadius: BorderRadius.circular(2),
                                        ),
                                      ),
                                    );
                                  }),
                                ),
                              ],
                            ],
                          ),
                        ),
                        Expanded(
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              PageView.builder(
                                controller: pageCtrl,
                                itemCount: images.length,
                                onPageChanged: (page) {
                                  setModalState(() => currentIndex = page);
                                },
                                itemBuilder: (context, i) {
                                  return InteractiveViewer(
                                    minScale: 1.0,
                                    maxScale: 3.0,
                                    child: Center(
                                      child: AppNetworkImage(
                                        imageUrl: ApiClient.formatUrl(images[i]),
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  );
                                },
                              ),
                              if (images.length > 1 && currentIndex > 0)
                                Positioned(
                                  left: 8,
                                  child: GestureDetector(
                                    onTap: () {
                                      pageCtrl.previousPage(
                                        duration: const Duration(milliseconds: 250),
                                        curve: Curves.easeInOut,
                                      );
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: 0.45),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(Icons.chevron_left_rounded, color: Colors.white, size: 28),
                                    ),
                                  ),
                                ),
                              if (images.length > 1 && currentIndex < images.length - 1)
                                Positioned(
                                  right: 8,
                                  child: GestureDetector(
                                    onTap: () {
                                      pageCtrl.nextPage(
                                        duration: const Duration(milliseconds: 250),
                                        curve: Curves.easeInOut,
                                      );
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: 0.45),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 28),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showParticipantProfile(Map<String, dynamic> p) {
    final bool isSelf = p['userId'] == _currentUserId;
    final bool isHost = widget.event['isHost'] == true;
    final fullName = p['fullName'] ?? 'Kullanıcı';
    final availablePhotos = _extractAllPhotos(p);
    final photo1 = availablePhotos.isNotEmpty ? availablePhotos.first : null;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E293B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                GestureDetector(
                  onTap: availablePhotos.isNotEmpty ? () => _openImageGallery(availablePhotos, 0, fullName) : null,
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      photo1 != null
                          ? AppNetworkImage(
                              imageUrl: ApiClient.formatUrl(photo1),
                              width: 92,
                              height: 92,
                              borderRadius: 46,
                            )
                          : CircleAvatar(
                              radius: 46,
                              backgroundColor: AppColors.primary.withValues(alpha: 0.2),
                              child: Text(
                                fullName.isNotEmpty ? fullName.substring(0, 1) : 'U',
                                style: const TextStyle(color: AppColors.primary, fontSize: 32, fontWeight: FontWeight.bold),
                              ),
                            ),
                      if (availablePhotos.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.all(5),
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.primary,
                          ),
                          child: const Icon(Icons.zoom_in_rounded, size: 16, color: Colors.white),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  fullName,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                  textAlign: TextAlign.center,
                ),
                Text(
                  '@${p['username'] ?? 'user'}',
                  style: const TextStyle(color: Colors.grey, fontSize: 13),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.star_rounded, color: Colors.amber, size: 20),
                    const SizedBox(width: 4),
                    Text('${p['rating'] ?? 10.0}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.white)),
                  ],
                ),
                if ((p['bio'] as String?)?.isNotEmpty ?? false) ...[
                  const SizedBox(height: 14),
                  Text(
                    p['bio'],
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, color: Colors.white70),
                  ),
                ],
                const SizedBox(height: 24),
                if (!isSelf) ...[
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.chat_bubble_outline_rounded, color: Colors.white),
                      label: const Text('Özel Mesaj Gönder', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ChatDetailScreen(
                              title: fullName,
                              targetUserId: p['userId'],
                              isGroup: false,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (isHost) ...[
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.error.withValues(alpha: 0.15),
                          foregroundColor: AppColors.error,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: const BorderSide(color: AppColors.error),
                          ),
                          elevation: 0,
                        ),
                        icon: const Icon(Icons.person_remove_rounded, color: AppColors.error),
                        label: const Text('Etkinlikten Çıkar', style: TextStyle(fontWeight: FontWeight.bold)),
                        onPressed: () {
                          Navigator.pop(context);
                          _confirmRemoveParticipant(p['userId'], fullName);
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      side: const BorderSide(color: Colors.white24),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Kapat', style: TextStyle(color: Colors.white)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isHost = event['isHost'] == true;
    final bool isJoined = event['isJoined'] == true;
    final bool canJoin = event['canJoin'] == true;

    final hostPhotos = _extractAllPhotos(event['host']);
    final hostPhoto1 = hostPhotos.isNotEmpty ? hostPhotos.first : null;
    final hostName = event['host']?['fullName'] ?? 'Organizatör';

    String buttonText = 'Etkinliğe Katıl ve Sohbete Git';
    Color buttonColor = AppColors.primary;

    if (isHost) {
      buttonText = 'Grup Sohbetini Aç (Ev Sahibisiniz)';
      buttonColor = AppColors.secondary;
    } else if (isJoined) {
      buttonText = 'Grup Sohbetini Aç (Katıldınız)';
      buttonColor = AppColors.secondary;
    } else if (!canJoin) {
      buttonText = 'Mesafe Uzak (Pro Üyelik Gerekir)';
      buttonColor = Colors.grey;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Etkinlik Detayı'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Etkinlik bağlantısı kopyalandı!')),
              );
            },
          ),
          if (isHost)
            IconButton(
              tooltip: 'Etkinliği Sil',
              icon: const Icon(Icons.delete_outline, color: AppColors.error),
              onPressed: _isDeleting ? null : _confirmDeleteEvent,
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.secondary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    event['category'] ?? 'DİĞER',
                    style: const TextStyle(color: AppColors.secondary, fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
                if (isHost) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'SİZİN ETKİNLİĞİNİZ',
                      style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold, fontSize: 11),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Text(
              event['title'] ?? '',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 14),

            // Tarih ve Konum Bilgi Paneli
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.calendar_today_rounded, color: AppColors.primary, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _formatDate(event['eventDate']),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 18),
                  Row(
                    children: [
                      const Icon(Icons.location_on_rounded, color: AppColors.secondary, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          event['distanceText'] ?? 'Mesafe bilgisi mevcut',
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Ev Sahibi Kartı
            GestureDetector(
              onTap: () {
                final hostId = event['host']?['id'];
                if (hostId != null) {
                  _showParticipantProfile({
                    'userId': hostId,
                    'fullName': hostName,
                    'username': event['host']?['username'],
                    'rating': event['host']?['rating'],
                    'bio': event['host']?['bio'] ?? event['host']?['profile']?['bio'] ?? '',
                    'profile': event['host']?['profile'],
                    'photoUrl1': hostPhoto1,
                    'photoUrl2': hostPhotos.length > 1 ? hostPhotos[1] : null,
                  });
                }
              },
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkCard : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Stack(
                      alignment: Alignment.bottomRight,
                      children: [
                        hostPhoto1 != null
                            ? AppNetworkImage(
                                imageUrl: ApiClient.formatUrl(hostPhoto1),
                                width: 48,
                                height: 48,
                                borderRadius: 24,
                              )
                            : CircleAvatar(
                                radius: 24,
                                backgroundColor: AppColors.primary.withValues(alpha: 0.2),
                                child: Text(
                                  hostName.isNotEmpty ? hostName.substring(0, 1) : 'U',
                                  style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold),
                                ),
                              ),
                        if (hostPhotos.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.all(2),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.primary,
                            ),
                            child: const Icon(Icons.zoom_in, size: 10, color: Colors.white),
                          ),
                      ],
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  hostName,
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Text(
                                '(Organizatör)',
                                style: TextStyle(color: AppColors.primary, fontSize: 11, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                          Text(
                            '@${event['host']?['username'] ?? 'user'}',
                            style: const TextStyle(color: Colors.grey, fontSize: 12),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.star_rounded, size: 16, color: Colors.amber),
                          const SizedBox(width: 4),
                          Text('${event['host']?['rating'] ?? 10.0}', style: const TextStyle(fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            const Text('Açıklama', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(
              event['description'] ?? 'Açıklama belirtilmemiş.',
              style: TextStyle(height: 1.5, color: isDark ? Colors.grey[300] : Colors.grey[800]),
            ),
            const SizedBox(height: 24),

            // Katılımcı Bölümü
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Katılımcılar', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                Text('${event['currentGuests']} / ${event['maxGuests']} Kişi', style: const TextStyle(color: Colors.grey, fontSize: 13)),
              ],
            ),
            const SizedBox(height: 12),
            if (_isLoadingParticipants)
              const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
            else if (_participants.isEmpty)
              const Text('Henüz başka katılımcı yok.', style: TextStyle(color: Colors.grey, fontSize: 13))
            else
              SizedBox(
                height: 76,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _participants.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (ctx, idx) {
                    final p = _participants[idx];
                    final pPhotos = _extractAllPhotos(p);
                    final pPhoto = pPhotos.isNotEmpty ? pPhotos.first : null;
                    final pName = p['fullName']?.toString() ?? 'Üye';

                    return GestureDetector(
                      onTap: () => _showParticipantProfile(p),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          pPhoto != null
                              ? AppNetworkImage(
                                  imageUrl: ApiClient.formatUrl(pPhoto),
                                  width: 44,
                                  height: 44,
                                  borderRadius: 22,
                                )
                              : CircleAvatar(
                                  radius: 22,
                                  backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                                  child: Text(
                                    pName.isNotEmpty ? pName.substring(0, 1) : 'U',
                                    style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold),
                                  ),
                                ),
                          const SizedBox(height: 4),
                          SizedBox(
                            width: 60,
                            child: Text(
                              pName.split(' ').first,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),

            const SizedBox(height: 36),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: buttonColor,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: _isJoining ? null : _joinEvent,
                child: _isJoining
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : Text(
                        buttonText,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
