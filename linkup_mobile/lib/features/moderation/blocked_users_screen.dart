import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../widgets/app_network_image.dart';

class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  List<dynamic> _blockedList = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadBlockedUsers();
  }

  Future<void> _loadBlockedUsers() async {
    setState(() => _isLoading = true);
    try {
      final res = await ApiClient.dio.get('/moderation/blocks');
      if (mounted) {
        setState(() {
          _blockedList = res.data ?? [];
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _unblockUser(String targetUserId, String name) async {
    try {
      await ApiClient.dio.delete('/moderation/block/$targetUserId');
      if (mounted) {
        setState(() {
          _blockedList.removeWhere((item) => item['blockedId'] == targetUserId);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$name adlı kullanıcının engeli kaldırıldı.'),
            backgroundColor: AppColors.primary,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Engel kaldırılırken hata oluştu.'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Engellenen Kullanıcılar', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _blockedList.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.shield_outlined, size: 64, color: Colors.grey.shade400),
                      const SizedBox(height: 12),
                      const Text(
                        'Engellediğiniz kimse bulunmuyor.',
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 15),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  itemCount: _blockedList.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final item = _blockedList[index];
                    final name = item['fullName'] ?? item['username'] ?? 'Kullanıcı';
                    final rawPhotoUrl = item['photoUrl'];
                    final photoUrl = (rawPhotoUrl != null && rawPhotoUrl.toString().isNotEmpty)
                        ? ApiClient.formatUrl(rawPhotoUrl.toString())
                        : null;

                    return ListTile(
                      leading: photoUrl != null
                          ? AppNetworkImage(
                              imageUrl: photoUrl,
                              width: 44,
                              height: 44,
                              borderRadius: 22,
                            )
                          : CircleAvatar(
                              radius: 22,
                              backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                              child: Text(
                                name.isNotEmpty ? name[0].toUpperCase() : '?',
                                style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary),
                              ),
                            ),
                      title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                      subtitle: Text('@${item['username'] ?? ''}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                      trailing: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppColors.border),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () => _unblockUser(item['blockedId'], name),
                        child: const Text('Engeli Kaldır', style: TextStyle(fontSize: 12, color: Colors.white)),
                      ),
                    );
                  },
                ),
    );
  }
}
