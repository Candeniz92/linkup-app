import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/theme/app_theme.dart';
import '../../core/api/api_client.dart';

class EditProfileScreen extends StatefulWidget {
  final Map<String, dynamic> initialProfile;

  const EditProfileScreen({super.key, required this.initialProfile});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late TextEditingController _fullNameCtrl;
  late TextEditingController _bioCtrl;
  String? _photoUrl1;
  String? _photoUrl2;
  String? _selectedGender;
  bool _isSaving = false;
  bool _isUploading1 = false;
  bool _isUploading2 = false;

  final List<String> _genders = ['MALE', 'FEMALE', 'OTHER'];
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _fullNameCtrl = TextEditingController(text: widget.initialProfile['fullName'] ?? '');
    _bioCtrl = TextEditingController(text: widget.initialProfile['bio'] ?? '');
    _photoUrl1 = widget.initialProfile['photoUrl1'];
    _photoUrl2 = widget.initialProfile['photoUrl2'];
    final currentG = widget.initialProfile['gender'];
    if (_genders.contains(currentG)) {
      _selectedGender = currentG;
    }
  }

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  String _genderLabel(String? g) {
    switch (g) {
      case 'MALE':
        return 'Erkek';
      case 'FEMALE':
        return 'Kadın';
      case 'OTHER':
        return 'Belirtmek İstemiyorum';
      default:
        return 'Seçilmedi';
    }
  }

  Future<void> _pickAndUploadPhoto(int slot) async {
    final picked = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked == null) return;

    setState(() {
      if (slot == 1) _isUploading1 = true;
      if (slot == 2) _isUploading2 = true;
    });

    try {
      final bytes = await picked.readAsBytes();
      final formData = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: picked.name.isNotEmpty ? picked.name : 'upload.jpg'),
      });

      final res = await ApiClient.dio.post('/media/upload?type=profiles', data: formData);
      final url = res.data?['originalUrl'];

      if (url != null && mounted) {
        setState(() {
          if (slot == 1) _photoUrl1 = url;
          if (slot == 2) _photoUrl2 = url;
        });
      }
    } catch (e) {
      debugPrint('[Upload Error]: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Fotoğraf yüklenemedi. Lütfen tekrar deneyin.'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          if (slot == 1) _isUploading1 = false;
          if (slot == 2) _isUploading2 = false;
        });
      }
    }
  }

  Future<void> _saveProfile() async {
    setState(() => _isSaving = true);

    final payload = <String, dynamic>{
      'fullName': _fullNameCtrl.text.trim(),
      'bio': _bioCtrl.text.trim(),
      'photoUrl1': _photoUrl1,
      'photoUrl2': _photoUrl2,
      if (_selectedGender != null) 'gender': _selectedGender,
    };

    try {
      final res = await ApiClient.dio.patch('/users/me', data: payload);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profil başarıyla güncellendi.'),
            backgroundColor: AppColors.success,
          ),
        );
        Navigator.pop(context, res.data);
      }
    } on DioException catch (e) {
      if (mounted) {
        final data = e.response?.data;
        final msg = data is Map ? (data['message'] ?? data['error']) : 'Güncelleme başarısız oldu.';
        final errorText = msg is List ? msg.join('\n') : msg.toString();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errorText), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _buildPhotoSlot({
    required int slot,
    required String? photoUrl,
    required bool isUploading,
    required String label,
  }) {
    final hasPhoto = photoUrl != null && photoUrl.isNotEmpty;

    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 13, color: Colors.grey, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: isUploading ? null : () => _pickAndUploadPhoto(slot),
            child: Container(
              height: 170,
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: hasPhoto ? AppColors.primary : Colors.white12,
                  width: hasPhoto ? 2 : 1,
                ),
                image: hasPhoto
                    ? DecorationImage(
                        image: NetworkImage(ApiClient.formatUrl(photoUrl)),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (!hasPhoto && !isUploading)
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_a_photo_outlined, size: 36, color: Colors.white.withValues(alpha: 0.7)),
                        const SizedBox(height: 8),
                        Text(
                          'Fotoğraf Seç',
                          style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.6)),
                        ),
                      ],
                    ),
                  if (isUploading)
                    Container(
                      color: Colors.black45,
                      child: const Center(
                        child: CircularProgressIndicator(color: AppColors.primary),
                      ),
                    ),
                  if (hasPhoto && !isUploading)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            if (slot == 1) _photoUrl1 = null;
                            if (slot == 2) _photoUrl2 = null;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.black54,
                          ),
                          child: const Icon(Icons.close, size: 16, color: Colors.white),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profili Düzenle', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _saveProfile,
            child: _isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                  )
                : const Text('Kaydet', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _buildPhotoSlot(
                  slot: 1,
                  photoUrl: _photoUrl1,
                  isUploading: _isUploading1,
                  label: 'Ana Fotoğraf',
                ),
                const SizedBox(width: 14),
                _buildPhotoSlot(
                  slot: 2,
                  photoUrl: _photoUrl2,
                  isUploading: _isUploading2,
                  label: 'İkinci Fotoğraf',
                ),
              ],
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _fullNameCtrl,
              decoration: const InputDecoration(
                labelText: 'Ad Soyad',
                prefixIcon: Icon(Icons.badge_outlined),
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _selectedGender,
              decoration: const InputDecoration(
                labelText: 'Cinsiyet',
                prefixIcon: Icon(Icons.transgender_rounded),
              ),
              items: _genders.map((g) {
                return DropdownMenuItem(
                  value: g,
                  child: Text(_genderLabel(g)),
                );
              }).toList(),
              onChanged: (val) {
                setState(() => _selectedGender = val);
              },
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _bioCtrl,
              maxLines: 4,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: 'Hakkımda / Biyografi',
                alignLabelWithHint: true,
                hintText: 'Kendinden, hobilerinden ve neler yapmayı sevdiğinden bahset...',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
