import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import '../../core/theme/app_theme.dart';
import '../../core/api/api_client.dart';

class ModerationSheet {
  static void showOptions(BuildContext context, {
    required String targetUserId,
    required String targetUserName,
    VoidCallback? onBlocked,
  }) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      backgroundColor: Colors.white,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.flag_rounded, color: AppColors.error),
                  title: Text(
                    '$targetUserName adlı kullanıcıyı şikayet et',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600, 
                      fontSize: 15,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _showReportDialog(context, targetUserId, targetUserName);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.block_rounded, color: AppColors.error),
                  title: Text(
                    '$targetUserName adlı kullanıcıyı engelle',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600, 
                      fontSize: 15,
                      color: AppColors.error,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _confirmBlock(context, targetUserId, targetUserName, onBlocked);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static void _confirmBlock(BuildContext context, String targetUserId, String targetUserName, VoidCallback? onBlocked) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Kullanıcıyı Engelle', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: AppColors.textPrimary)),
        content: Text(
          '$targetUserName adlı kullanıcıyı engellemek istediğinize emin misiniz? Birbirinizi keşfet veya etkinlik listelerinde göremeyeceksiniz.',
          style: const TextStyle(fontSize: 14, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Vazgeç', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.w600)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await ApiClient.dio.post('/moderation/block/$targetUserId');
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Kullanıcı engellendi.'),
                      backgroundColor: AppColors.primary,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                  if (onBlocked != null) {
                    onBlocked();
                  } else {
                    Navigator.pop(context);
                  }
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Engelleme işlemi başarısız.'), backgroundColor: AppColors.error),
                  );
                }
              }
            },
            child: const Text('Engelle', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  static void _showReportDialog(BuildContext context, String targetUserId, String targetUserName) {
    final TextEditingController reasonCtrl = TextEditingController();
    String? selectedCategory;
    final categories = [
      'Taciz / Rahatsız Edici Davranış',
      'Sahte Profil / Başkası Gibi Davranma',
      'Spam veya Dolandırıcılık',
      'Uygunsuz Fotoğraf / İçerik',
      'Etkinlik Güvenliğini Tehdit Eden Durum',
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Text('$targetUserName adlı kişiyi bildir', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.textPrimary)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Lütfen bir neden seçin:', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                  const SizedBox(height: 8),
                  ...categories.map((cat) => RadioListTile<String>(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    activeColor: AppColors.primary,
                    title: Text(cat, style: const TextStyle(fontSize: 13, color: AppColors.textPrimary, fontWeight: FontWeight.w500)),
                    value: cat,
                    groupValue: selectedCategory,
                    onChanged: (val) => setState(() => selectedCategory = val),
                  )),
                  const SizedBox(height: 10),
                  TextField(
                    controller: reasonCtrl,
                    maxLines: 2,
                    style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                    decoration: InputDecoration(
                      hintText: 'Ek ayrıntı belirtebilirsiniz (isteğe bağlı)...',
                      hintStyle: const TextStyle(color: Colors.grey, fontSize: 12),
                      filled: true,
                      fillColor: AppColors.surfaceMuted,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                      contentPadding: const EdgeInsets.all(10),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('İptal', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.w600)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: selectedCategory == null
                    ? null
                    : () async {
                        final fullReason = reasonCtrl.text.trim().isEmpty
                            ? selectedCategory!
                            : '$selectedCategory: ${reasonCtrl.text.trim()}';
                        Navigator.pop(ctx);
                        try {
                          await ApiClient.dio.post('/moderation/report', data: {
                            'reportedId': targetUserId,
                            'reason': fullReason,
                          });
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Şikayetiniz alındı, moderasyon ekibimiz inceleyecek.'),
                                backgroundColor: AppColors.success,
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Şikayet gönderilemedi.'), backgroundColor: AppColors.error),
                            );
                          }
                        }
                      },
                child: const Text('Şikayet Et', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ],
          );
        },
      ),
    );
  }
}
