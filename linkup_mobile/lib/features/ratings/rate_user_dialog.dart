import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/api/api_client.dart';
import 'package:dio/dio.dart';

class RateUserDialog extends StatefulWidget {
  final String targetUserId;
  final String targetUserName;
  final String? eventId;

  const RateUserDialog({
    super.key,
    required this.targetUserId,
    required this.targetUserName,
    this.eventId,
  });

  @override
  State<RateUserDialog> createState() => _RateUserDialogState();
}

class _RateUserDialogState extends State<RateUserDialog> {
  int _score = 9;
  final TextEditingController _feedbackCtrl = TextEditingController();
  final Set<String> _selectedFlags = {};
  bool _isSubmitting = false;

  final List<String> _reasons = [
    'Buluşmaya gelmedi / Çok geç kaldı',
    'Profil bilgileriyle uyuşmuyor',
    'Rahatsız edici / Saygısız tutum',
    'Spam, reklam veya ticari teklif',
    'Güvensiz hissettiren davranışlar',
  ];

  Future<void> _submitRating() async {
    setState(() => _isSubmitting = true);

    final Map<String, dynamic> data = {
      'targetUserId': widget.targetUserId,
      'score': _score,
    };

    if (widget.eventId != null && widget.eventId!.isNotEmpty) {
      data['eventId'] = widget.eventId;
    }

    final feedbackText = _score <= 6
        ? '${_selectedFlags.join(", ")} | ${_feedbackCtrl.text.trim()}'.trim()
        : _feedbackCtrl.text.trim();

    if (feedbackText.isNotEmpty) {
      data['privateFeedback'] = feedbackText;
    }

    try {
      final res = await ApiClient.dio.post('/ratings', data: data);
      final msg = res.data?['message'] ?? 'Değerlendirmeniz kaydedildi.';

      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg, style: const TextStyle(fontWeight: FontWeight.w500)),
            backgroundColor: AppColors.primary,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } on DioException catch (e) {
      final msg = e.response?.data?['error']?['message'] ?? e.response?.data?['message'] ?? 'İşlem tamamlanamadı.';
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg is List ? msg.join('\n') : msg.toString()),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Color _getScoreBadgeColor() {
    if (_score >= 8) return AppColors.successBg;
    if (_score >= 5) return AppColors.warningBg;
    return AppColors.errorBg;
  }

  Color _getScoreTextColor() {
    if (_score >= 8) return AppColors.success;
    if (_score >= 5) return AppColors.warning;
    return AppColors.error;
  }

  @override
  Widget build(BuildContext context) {
    final isLowScore = _score <= 6;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        padding: const EdgeInsets.all(24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Üst Profil Bilgisi
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceMuted,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.border),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      widget.targetUserName.isNotEmpty ? widget.targetUserName[0].toUpperCase() : '?',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.targetUserName,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Deneyimini değerlendir',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // Puan Gösterge Kartı
              Container(
                padding: const EdgeInsets.symmetric(vertical: 18),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      decoration: BoxDecoration(
                        color: _getScoreBadgeColor(),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '$_score / 10',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                          color: _getScoreTextColor(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _score >= 8
                          ? 'Çok İyi ve Güvenilir'
                          : _score >= 5
                              ? 'Orta / Karışık Deneyim'
                              : 'Olumsuz Deneyim',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Minimal Slider
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: AppColors.primary,
                  inactiveTrackColor: AppColors.border,
                  thumbColor: AppColors.primary,
                  overlayColor: AppColors.primary.withOpacity(0.08),
                  trackHeight: 4,
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                ),
                child: Slider(
                  value: _score.toDouble(),
                  min: 1,
                  max: 10,
                  divisions: 9,
                  onChanged: (val) => setState(() => _score = val.toInt()),
                ),
              ),

              // Düşük Puan Moderasyon Kartı (Temiz, kurumsal uyarı stili)
              if (isLowScore) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFAFAFA),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.shield_outlined, size: 16, color: Colors.blueGrey.shade700),
                          const SizedBox(width: 8),
                          Text(
                            'Topluluk Geri Bildirimi',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Colors.blueGrey.shade900,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Bu bildirim gizli tutulur, karşı tarafa iletilmez.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.blueGrey.shade600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ..._reasons.map((reason) {
                        final isSelected = _selectedFlags.contains(reason);
                        return InkWell(
                          onTap: () {
                            setState(() {
                              if (isSelected) {
                                _selectedFlags.remove(reason);
                              } else {
                                _selectedFlags.add(reason);
                              }
                            });
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: Checkbox(
                                    value: isSelected,
                                    activeColor: AppColors.primary,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                                    side: const BorderSide(color: AppColors.border, width: 1.5),
                                    onChanged: (checked) {
                                      setState(() {
                                        if (checked == true) {
                                          _selectedFlags.add(reason);
                                        } else {
                                          _selectedFlags.remove(reason);
                                        }
                                      });
                                    },
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    reason,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: isSelected ? AppColors.textPrimary : AppColors.textSecondary,
                                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 16),

              // Yorum Giriş Alanı
              TextField(
                controller: _feedbackCtrl,
                maxLines: 3,
                style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
                decoration: InputDecoration(
                  hintText: isLowScore
                      ? 'Yaşadığın durumu kısaca açıklayabilirsin (opsiyonel)...'
                      : 'Deneyimin hakkında kısa bir not bırak...',
                ),
              ),

              const SizedBox(height: 24),

              // Aksiyon Butonları
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: const BorderSide(color: AppColors.border),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        'İptal',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: _isSubmitting ? null : _submitRating,
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Text('Değerlendirmeyi Kaydet'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
