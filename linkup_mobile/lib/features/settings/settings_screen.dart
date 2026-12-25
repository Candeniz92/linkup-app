import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/api/api_client.dart';
import '../moderation/blocked_users_screen.dart';

class SettingsScreen extends StatelessWidget {
  final VoidCallback onLogout;

  const SettingsScreen({super.key, required this.onLogout});

  Future<void> _handleDeleteAccount(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text('Hesabı Kalıcı Olarak Sil', style: TextStyle(color: Colors.white)),
        content: const Text(
          'Bu işlem geri alınamaz. Profiliniz, mesajlarınız ve tüm etkinlik verileriniz tamamen silinecektir.\n\nEmin misiniz?',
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
      onLogout();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Hesap silinemedi. Lütfen tekrar deneyin.'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ayarlar', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
      ),
      body: ListView(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'GİZLİLİK VE GÜVENLİK',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textSecondary, letterSpacing: 0.5),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.block_rounded, color: AppColors.textPrimary),
            title: const Text('Engellenen Kullanıcılar', style: TextStyle(fontWeight: FontWeight.w500)),
            trailing: const Icon(Icons.chevron_right, size: 20, color: Colors.grey),
            onTap: () {
              Navigator.push(context, MaterialPageRoute(builder: (_) => const BlockedUsersScreen()));
            },
          ),
          const Divider(height: 1),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: Text(
              'HESAP İŞLEMLERİ',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textSecondary, letterSpacing: 0.5),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.logout_rounded, color: AppColors.textPrimary),
            title: const Text('Çıkış Yap', style: TextStyle(fontWeight: FontWeight.w500)),
            onTap: onLogout,
          ),
          ListTile(
            leading: const Icon(Icons.delete_forever_rounded, color: AppColors.error),
            title: const Text('Hesabımı Sil', style: TextStyle(fontWeight: FontWeight.w500, color: AppColors.error)),
            onTap: () => _handleDeleteAccount(context),
          ),
        ],
      ),
    );
  }
}
