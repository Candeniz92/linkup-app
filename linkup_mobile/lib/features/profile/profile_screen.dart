import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/api/api_client.dart';
import 'edit_profile_screen.dart';
import '../moderation/blocked_users_screen.dart';
import '../../widgets/app_network_image.dart';

class ProfileScreen extends StatefulWidget {
  final VoidCallback? onLogout;

  const ProfileScreen({super.key, this.onLogout});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isLoading = true;
  Map<String, dynamic>? _profile;
  bool _hideDistance = false;
  bool _hideOnlineStatus = false;

  @override
  void initState() {
    super.initState();
    _fetchProfile();
  }

  Future<void> _fetchProfile() async {
    setState(() => _isLoading = true);
    try {
      final res = await ApiClient.dio.get('/users/me');
      if (mounted) {
        final data = (res.data is Map && res.data['user'] != null)
            ? res.data['user']
            : res.data;
        setState(() {
          _profile = data;
          final settings = data['settings'] ?? {};
          _hideDistance = settings['hideDistance'] ?? false;
          _hideOnlineStatus = settings['hideOnlineStatus'] ?? false;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('[Profile Fetch Error]: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _updatePrivacySetting(String key, bool value) async {
    final isPro = _profile?['tier'] == 'PRO';
    if (!isPro) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gizlilik ayarları PRO üyelere özeldir.'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    try {
      await ApiClient.dio.patch('/settings/privacy', data: {key: value});
      setState(() {
        if (key == 'hideDistance') _hideDistance = value;
        if (key == 'hideOnlineStatus') _hideOnlineStatus = value;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ayar güncellenemedi.'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Future<void> _handleDeleteAccount() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text('Hesabı Kalıcı Olarak Sil', style: TextStyle(color: Colors.white)),
        content: const Text(
          'Bu işlem geri alınamaz. Profiliniz, mesajlarınız, etkinlikleriniz ve puanlarınız tamamen silinecektir.\n\nEmin misiniz?',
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
            child: const Text('Evet, Sil', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await ApiClient.dio.delete('/settings/account');
      await ApiClient.clearToken();
      if (mounted && widget.onLogout != null) {
        widget.onLogout!();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Hesap silinemedi. Lütfen tekrar deneyin.'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Future<void> _handleLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text('Çıkış Yap', style: TextStyle(color: Colors.white)),
        content: const Text('Hesabınızdan çıkmak istediğinize emin misiniz?', style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('İptal', style: TextStyle(color: Colors.white60))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Çıkış Yap', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await ApiClient.clearToken();
      if (widget.onLogout != null) {
        widget.onLogout!();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: AppColors.primary)),
      );
    }

    final fullName = _profile?['fullName'] ?? 'Kullanıcı';
    final username = _profile?['username'] ?? '';
    final age = _profile?['age']?.toString() ?? '';
    final bio = _profile?['bio'] ?? '';
    final rawPhoto1 = _profile?['photoUrl1'];
    final rawPhoto2 = _profile?['photoUrl2'];
    final photoUrl1 = (rawPhoto1 != null && rawPhoto1.toString().isNotEmpty)
        ? ApiClient.formatUrl(rawPhoto1.toString())
        : null;
    final photoUrl2 = (rawPhoto2 != null && rawPhoto2.toString().isNotEmpty)
        ? ApiClient.formatUrl(rawPhoto2.toString())
        : null;
    final isPro = _profile?['tier'] == 'PRO';
    final rating = (_profile?['rating'] ?? 10.0).toString();
    final stats = _profile?['stats'] ?? {};
    final eventsAttended = stats['eventsAttended'] ?? 0;
    final eventsHosted = stats['eventsHosted'] ?? 0;
    final friendsCount = stats['friendsCount'] ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profilim', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: () async {
              if (_profile != null) {
                final updated = await Navigator.push<Map<String, dynamic>>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => EditProfileScreen(initialProfile: _profile!),
                  ),
                );
                if (updated != null) {
                  setState(() => _profile = updated);
                } else {
                  _fetchProfile();
                }
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: AppColors.error),
            onPressed: _handleLogout,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchProfile,
        color: AppColors.primary,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 140),
          children: [
            Center(
              child: Column(
                children: [
                  Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      photoUrl1 != null
                          ? AppNetworkImage(
                              imageUrl: photoUrl1,
                              width: 104,
                              height: 104,
                              borderRadius: 52,
                            )
                          : CircleAvatar(
                              radius: 52,
                              backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                              child: Text(
                                fullName.isNotEmpty ? fullName[0].toUpperCase() : '?',
                                style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold, color: AppColors.primary),
                              ),
                            ),
                      if (photoUrl2 != null)
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: const Color(0xFF0F172A), width: 2),
                            ),
                            child: AppNetworkImage(
                              imageUrl: photoUrl2,
                              width: 36,
                              height: 36,
                              borderRadius: 18,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            fullName,
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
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
                  ),
                  if (username.isNotEmpty)
                    Text(
                      '@$username',
                      style: TextStyle(fontSize: 13, color: isDark ? Colors.grey.shade500 : Colors.grey.shade600),
                    ),
                  const SizedBox(height: 8),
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
                ],
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                _buildStatCard('Katıldığı', '$eventsAttended', isDark),
                const SizedBox(width: 10),
                _buildStatCard('Düzenlediği', '$eventsHosted', isDark),
                const SizedBox(width: 10),
                _buildStatCard('Arkadaş', '$friendsCount', isDark),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              'Hakkımda',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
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
                bio.isNotEmpty ? bio : 'Henüz bir biyografi eklenmedi. Profilinizi düzenleyerek kendinizden bahsedebilirsiniz.',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.4,
                  color: bio.isNotEmpty ? (isDark ? Colors.white70 : Colors.black87) : Colors.grey,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Gizlilik & Güvenlik',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
            ),
            const SizedBox(height: 8),
            Material(
              color: isDark ? AppColors.darkCard : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('Mesafemi Gizle'),
                    subtitle: Text(isPro ? 'Diğer kullanıcılar mesafeni göremez' : 'Yalnızca PRO üyeler için'),
                    secondary: Icon(isPro ? Icons.location_off_outlined : Icons.lock_outline, color: AppColors.primary),
                    value: _hideDistance,
                    onChanged: (val) => _updatePrivacySetting('hideDistance', val),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    title: const Text('Çevrim İçi Durumunu Gizle'),
                    subtitle: Text(isPro ? 'Son görülme ve anlık durum gizlenir' : 'Yalnızca PRO üyeler için'),
                    secondary: Icon(isPro ? Icons.visibility_off_outlined : Icons.lock_outline, color: AppColors.primary),
                    value: _hideOnlineStatus,
                    onChanged: (val) => _updatePrivacySetting('hideOnlineStatus', val),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.block_flipped, color: Colors.orangeAccent),
                    title: const Text('Engellenen Kullanıcılar'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const BlockedUsersScreen()),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: const BorderSide(color: AppColors.error),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.delete_forever_rounded),
              label: const Text('Hesabımı Kalıcı Olarak Sil', style: TextStyle(fontWeight: FontWeight.bold)),
              onPressed: _handleDeleteAccount,
            ),
            const SizedBox(height: 50),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(String label, String value, bool isDark) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.primary),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
