import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import '../../core/theme/app_theme.dart';
import '../../core/api/api_client.dart';
import '../chats/chat_detail_screen.dart';
import '../../widgets/app_network_image.dart';

class UserProfileScreen extends StatefulWidget {
  final String userId;

  const UserProfileScreen({super.key, required this.userId});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  bool _isLoading = true;
  bool _isActionLoading = false;
  Map<String, dynamic>? _user;
  String _friendshipStatus = 'NONE'; // 'NONE', 'PENDING', 'ACCEPTED'

  @override
  void initState() {
    super.initState();
    _fetchUserProfile();
  }

  Future<void> _fetchUserProfile() async {
    setState(() => _isLoading = true);
    try {
      final res = await ApiClient.dio.get('/users/${widget.userId}');
      if (mounted) {
        setState(() {
          _user = res.data;
          _friendshipStatus = _user?['friendshipStatus'] ?? 'NONE';
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('[User Profile Fetch Error]: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<String> _extractAllPhotos() {
    if (_user == null) return [];
    final List<String> photos = [];

    String? p1 = _user!['photoUrl1'] ??
        _user!['profile']?['photoUrl1'] ??
        _user!['photoUrl'];
    if (p1 != null && p1.toString().isNotEmpty) {
      photos.add(ApiClient.formatUrl(p1.toString()));
    }

    String? p2 = _user!['photoUrl2'] ?? _user!['profile']?['photoUrl2'];
    if (p2 != null && p2.toString().isNotEmpty && p2 != p1) {
      photos.add(ApiClient.formatUrl(p2.toString()));
    }

    return photos;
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
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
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
                                        imageUrl: images[i],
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

  // --- PUAN VERME DİYALOĞU ---
  // POST /ratings -> Body: { targetUserId, score }
  Future<void> _showRatingDialog() async {
    int selectedScore = 5;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          title: const Text('Kullanıcıyı Puanla', style: TextStyle(color: Colors.white)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Bu kullanıcıyla olan deneyiminizi 1-5 arası puanlayın:',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (index) {
                  final starVal = index + 1;
                  return IconButton(
                    icon: Icon(
                      starVal <= selectedScore ? Icons.star_rounded : Icons.star_border_rounded,
                      color: Colors.amber,
                      size: 32,
                    ),
                    onPressed: () => setDialogState(() => selectedScore = starVal),
                  );
                }),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Vazgeç', style: TextStyle(color: Colors.white60)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
              onPressed: () async {
                Navigator.pop(ctx);
                try {
                  final res = await ApiClient.dio.post('/ratings', data: {
                    'targetUserId': widget.userId,
                    'score': selectedScore,
                  });

                  final successMsg = res.data?['message'] ?? 'Puanınız kaydedildi!';
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(successMsg), backgroundColor: AppColors.primary),
                    );
                  }
                  _fetchUserProfile();
                } on DioException catch (e) {
                  final errorMsg = e.response?.data?['message'] ?? 'Puan verilemedi.';
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(errorMsg.toString()),
                        backgroundColor: AppColors.error,
                      ),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Bir hata oluştu.'), backgroundColor: AppColors.error),
                    );
                  }
                }
              },
              child: const Text('Gönder', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  // --- ŞİKAYET ET DİYALOĞU ---
  // POST /moderation/report -> Body: { reportedId, reason }
  Future<void> _showReportDialog() async {
    final reasonCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text('Kullanıcıyı Şikayet Et', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Şikayet gerekçenizi kısaca belirtin:',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              maxLines: 3,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Uygunsuz profil, rahatsız edici davranış vb...',
                hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.4)),
                filled: true,
                fillColor: const Color(0xFF0F172A),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İptal', style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orangeAccent),
            onPressed: () async {
              final reason = reasonCtrl.text.trim();
              if (reason.isEmpty) return;
              Navigator.pop(ctx);
              try {
                final res = await ApiClient.dio.post('/moderation/report', data: {
                  'reportedId': widget.userId,
                  'reason': reason,
                });
                final msg = res.data?['message'] ?? 'Şikayetiniz incelenmek üzere iletildi.';
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(msg)),
                  );
                }
              } on DioException catch (e) {
                final err = e.response?.data?['message'] ?? 'Şikayet iletilemedi.';
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(err.toString()), backgroundColor: AppColors.error),
                  );
                }
              } catch (_) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Bir hata oluştu.'), backgroundColor: AppColors.error),
                  );
                }
              }
            },
            child: const Text('Şikayet Et', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  // --- ENGELLEME ONAY DİYALOĞU ---
  // POST /moderation/block/:targetUserId
  Future<void> _confirmBlockUser() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text('Kullanıcıyı Engelle', style: TextStyle(color: Colors.white)),
        content: const Text(
          'Bu kullanıcıyı engellediğinizde birbirinizi yakındaki kişilerde, etkinliklerde ve sohbetlerde göremezsiniz.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç', style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Engelle', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        final res = await ApiClient.dio.post('/moderation/block/${widget.userId}');
        if (mounted) {
          final msg = res.data?['message'] ?? 'Kullanıcı engellendi.';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(msg), backgroundColor: AppColors.error),
          );
          Navigator.pop(context); // Engellendiği için profilden çık
        }
      } on DioException catch (e) {
        final err = e.response?.data?['message'] ?? 'Kullanıcı engellenemedi.';
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(err.toString()), backgroundColor: AppColors.error),
          );
        }
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Bir hata oluştu.'), backgroundColor: AppColors.error),
          );
        }
      }
    }
  }

  Future<void> _handleFriendAction() async {
    setState(() => _isActionLoading = true);

    try {
      if (_friendshipStatus == 'NONE') {
        await ApiClient.dio.post('/friends/request', data: {
          'targetUserId': widget.userId,
        });

        setState(() => _friendshipStatus = 'PENDING');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Arkadaşlık isteği gönderildi.'),
              backgroundColor: AppColors.primary,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } else if (_friendshipStatus == 'PENDING') {
        final confirm = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: const Color(0xFF1E293B),
            title: const Text('İsteği Geri Çek', style: TextStyle(color: Colors.white)),
            content: const Text(
              'Gönderdiğiniz arkadaşlık isteğini iptal etmek istiyor musunuz?',
              style: TextStyle(color: Colors.white70),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Vazgeç', style: TextStyle(color: Colors.white60)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.orangeAccent),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('İptal Et', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );

        if (confirm == true) {
          await ApiClient.dio.delete('/friends/requests/${widget.userId}');
          setState(() => _friendshipStatus = 'NONE');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Arkadaşlık isteği iptal edildi.'),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        }
      } else if (_friendshipStatus == 'ACCEPTED') {
        final confirm = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: const Color(0xFF1E293B),
            title: const Text('Arkadaşlıktan Çıkar', style: TextStyle(color: Colors.white)),
            content: const Text(
              'Bu kişiyi arkadaş listenizden çıkarmak istediğinize emin misiniz?',
              style: TextStyle(color: Colors.white70),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Vazgeç', style: TextStyle(color: Colors.white60)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Çıkar', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );

        if (confirm == true) {
          await ApiClient.dio.delete('/friends/${widget.userId}');
          setState(() => _friendshipStatus = 'NONE');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Arkadaşlıktan çıkarıldı.'),
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        }
      }
    } on DioException catch (e) {
      debugPrint('[Friend Action Error]: ${e.response?.statusCode} - ${e.response?.data}');
      final msg = e.response?.data?['message'] ?? 'İşlem gerçekleştirilemedi.';
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg.toString()), backgroundColor: AppColors.error),
        );
      }
    } catch (e) {
      debugPrint('[Friend Action General Error]: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bir hata oluştu.'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isActionLoading = false);
    }
  }

  Widget _buildFriendButton() {
    Color buttonColor;
    IconData buttonIcon;
    String buttonText;

    if (_friendshipStatus == 'ACCEPTED') {
      buttonColor = AppColors.error;
      buttonIcon = Icons.person_remove_rounded;
      buttonText = 'Arkadaştan Çıkar';
    } else if (_friendshipStatus == 'PENDING') {
      buttonColor = Colors.orangeAccent;
      buttonIcon = Icons.close_rounded;
      buttonText = 'İsteği İptal Et';
    } else {
      buttonColor = AppColors.primary;
      buttonIcon = Icons.person_add_rounded;
      buttonText = 'Arkadaş Ekle';
    }

    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: BorderSide(color: buttonColor),
      ),
      icon: _isActionLoading
          ? SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(color: buttonColor, strokeWidth: 2),
            )
          : Icon(buttonIcon, color: buttonColor, size: 18),
      label: Text(
        buttonText,
        style: TextStyle(fontWeight: FontWeight.bold, color: buttonColor),
      ),
      onPressed: _isActionLoading ? null : _handleFriendAction,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: AppColors.primary)),
      );
    }

    if (_user == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Kullanıcı bulunamadı.')),
      );
    }

    final fullName = _user?['fullName'] ?? _user?['username'] ?? 'Kullanıcı';
    final username = _user?['username'] ?? '';
    final age = _user?['age']?.toString() ?? '';
    final bio = _user?['bio'] ?? _user?['profile']?['bio'] ?? '';
    final rating = (_user?['rating'] ?? 10.0).toString();
    final distanceText = _user?['distanceText'] ?? '';
    final isPro = _user?['tier'] == 'PRO';
    final availablePhotos = _extractAllPhotos();
    final photo1 = availablePhotos.isNotEmpty ? availablePhotos.first : null;
    final photo2 = availablePhotos.length > 1 ? availablePhotos[1] : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(fullName, style: const TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            color: const Color(0xFF1E293B),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            onSelected: (val) {
              if (val == 'rate') _showRatingDialog();
              if (val == 'report') _showReportDialog();
              if (val == 'block') _confirmBlockUser();
            },
            itemBuilder: (ctx) => [
              const PopupMenuItem(
                value: 'rate',
                child: Row(
                  children: [
                    Icon(Icons.star_outline_rounded, color: Colors.amber, size: 20),
                    SizedBox(width: 10),
                    Text('Puan Ver', style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'report',
                child: Row(
                  children: [
                    Icon(Icons.flag_outlined, color: Colors.orangeAccent, size: 20),
                    SizedBox(width: 10),
                    Text('Şikayet Et', style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'block',
                child: Row(
                  children: [
                    Icon(Icons.block_rounded, color: AppColors.error, size: 20),
                    SizedBox(width: 10),
                    Text('Engelle', style: TextStyle(color: AppColors.error)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          children: [
            Center(
              child: Column(
                children: [
                  GestureDetector(
                    onTap: availablePhotos.isNotEmpty
                        ? () => _openImageGallery(availablePhotos, 0, fullName)
                        : null,
                    child: Stack(
                      alignment: Alignment.bottomRight,
                      children: [
                        (photo1 != null && photo1.isNotEmpty)
                            ? AppNetworkImage(
                                imageUrl: photo1,
                                width: 112,
                                height: 112,
                                borderRadius: 56,
                              )
                            : CircleAvatar(
                                radius: 56,
                                backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                                child: Text(
                                  fullName.isNotEmpty ? fullName[0].toUpperCase() : '?',
                                  style: const TextStyle(
                                    fontSize: 38,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                        if (photo2 != null && photo2.isNotEmpty)
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isDark ? const Color(0xFF0F172A) : Colors.white,
                                  width: 2.5,
                                ),
                              ),
                              child: AppNetworkImage(
                                imageUrl: photo2,
                                width: 36,
                                height: 36,
                                borderRadius: 18,
                              ),
                            ),
                          )
                        else if (availablePhotos.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.primary,
                            ),
                            child: const Icon(Icons.zoom_in_rounded, size: 14, color: Colors.white),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          fullName,
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (age.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Text(
                          ', $age',
                          style: TextStyle(fontSize: 18, color: isDark ? Colors.grey.shade400 : Colors.grey.shade600),
                        ),
                      ],
                      if (isPro) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(colors: [Colors.amber, Colors.orangeAccent]),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'PRO',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (username.isNotEmpty)
                    Text(
                      '@$username',
                      style: TextStyle(fontSize: 13, color: isDark ? Colors.grey.shade500 : Colors.grey.shade600),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.amber.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.star_rounded, color: Colors.amber, size: 18),
                            const SizedBox(width: 4),
                            Text(
                              rating,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.amber),
                            ),
                          ],
                        ),
                      ),
                      if (distanceText.isNotEmpty) ...[
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.location_on_outlined, color: AppColors.primary, size: 15),
                              const SizedBox(width: 3),
                              Text(
                                distanceText,
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: AppColors.primary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Hakkında',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                bio.isNotEmpty ? bio : 'Henüz bir biyografi eklenmemiş.',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.4,
                  color: bio.isNotEmpty ? (isDark ? Colors.white70 : Colors.black87) : Colors.grey,
                ),
              ),
            ),
            const SizedBox(height: 32),

            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.chat_bubble_outline_rounded, color: Colors.white),
                    label: const Text('Mesaj Gönder', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ChatDetailScreen(
                            title: fullName,
                            recipientId: widget.userId,
                            targetUserId: widget.userId,
                            isGroup: false,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildFriendButton(),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
