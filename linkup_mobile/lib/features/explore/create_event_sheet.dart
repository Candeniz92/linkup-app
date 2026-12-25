import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/theme/app_theme.dart';
import '../../core/api/api_client.dart';
import 'package:dio/dio.dart';
import 'location_picker_screen.dart';

class CreateEventSheet extends StatefulWidget {
  final VoidCallback onCreated;

  const CreateEventSheet({super.key, required this.onCreated});

  @override
  State<CreateEventSheet> createState() => _CreateEventSheetState();
}

class _CreateEventSheetState extends State<CreateEventSheet> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  String _selectedCategory = 'COFFEE';
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _selectedTime = const TimeOfDay(hour: 18, minute: 0);
  int _maxGuests = 4;
  bool _isLoading = false;
  String? _errorMessage;

  LatLng _pickedLocation = const LatLng(38.4350, 27.1400); // Varsayılan konum
  bool _isCustomLocationPicked = false;

  final List<Map<String, String>> _categories = [
    {'label': 'Kahve', 'val': 'COFFEE'},
    {'label': 'Spor', 'val': 'SPORTS'},
    {'label': 'Oyun', 'val': 'GAMING'},
    {'label': 'Yürüyüş', 'val': 'WALKING'},
    {'label': 'Yemek', 'val': 'FOOD'},
    {'label': 'Sinema', 'val': 'CINEMA'},
    {'label': 'Eğlence', 'val': 'ENTERTAINMENT'},
    {'label': 'Diğer', 'val': 'OTHER'},
  ];

  @override
  void initState() {
    super.initState();
    _loadCurrentGps();
  }

  Future<void> _loadCurrentGps() async {
    try {
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium,
        timeLimit: const Duration(seconds: 4),
      );
      if (mounted) {
        setState(() {
          _pickedLocation = LatLng(pos.latitude, pos.longitude);
        });
      }
    } catch (_) {}
  }

  Future<void> _openLocationPicker() async {
    final result = await Navigator.push<LatLng>(
      context,
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(initialLocation: _pickedLocation),
      ),
    );

    if (result != null) {
      setState(() {
        _pickedLocation = result;
        _isCustomLocationPicked = true;
      });
    }
  }

  Future<void> _submit() async {
    if (_titleCtrl.text.trim().length < 5) {
      setState(() => _errorMessage = 'Başlık en az 5 karakter olmalıdır.');
      return;
    }
    if (_descCtrl.text.trim().length < 10) {
      setState(() => _errorMessage = 'Açıklama en az 10 karakter olmalıdır.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final eventDateTime = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );

    try {
      await ApiClient.dio.post('/events', data: {
        'title': _titleCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'category': _selectedCategory,
        'eventDate': eventDateTime.toUtc().toIso8601String(),
        'maxGuests': _maxGuests,
        'latitude': _pickedLocation.latitude,
        'longitude': _pickedLocation.longitude,
      });

      widget.onCreated();
      if (mounted) Navigator.pop(context);
    } on DioException catch (e) {
      final msg = e.response?.data?['error']?['message'] ?? e.response?.data?['message'] ?? 'Etkinlik oluşturulamadı.';
      setState(() {
        _errorMessage = msg is List ? msg.join('\n') : msg.toString();
      });
    } catch (e) {
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Yeni Etkinlik Oluştur', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
              ],
            ),
            const Divider(),
            if (_errorMessage != null)
              Container(
                padding: const EdgeInsets.all(10),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: AppColors.error.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(_errorMessage!, style: const TextStyle(color: AppColors.error, fontSize: 12)),
              ),
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(labelText: 'Etkinlik Başlığı', hintText: 'Örn: Alsancak Sahilde Paten'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Açıklama', hintText: 'Planınızdan kısaca bahsedin...'),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              value: _selectedCategory,
              decoration: const InputDecoration(labelText: 'Kategori'),
              items: _categories.map((c) => DropdownMenuItem(value: c['val'], child: Text(c['label']!))).toList(),
              onChanged: (val) => setState(() => _selectedCategory = val!),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today, size: 16),
                    label: Text('${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}'),
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _selectedDate,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 60)),
                      );
                      if (picked != null) setState(() => _selectedDate = picked);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.access_time, size: 16),
                    label: Text(_selectedTime.format(context)),
                    onPressed: () async {
                      final picked = await showTimePicker(context: context, initialTime: _selectedTime);
                      if (picked != null) setState(() => _selectedTime = picked);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Haritadan Konum Seçme Butonu
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
                side: BorderSide(color: _isCustomLocationPicked ? AppColors.primary : Colors.grey.shade400),
                backgroundColor: _isCustomLocationPicked ? AppColors.primary.withOpacity(0.06) : Colors.transparent,
              ),
              icon: Icon(Icons.map_outlined, color: _isCustomLocationPicked ? AppColors.primary : Colors.white),
              label: Text(
                _isCustomLocationPicked ? 'Konum Seçildi (Haritada Değiştir)' : 'Etkinlik Konumunu Haritadan Seç',
                style: TextStyle(
                  color: _isCustomLocationPicked ? AppColors.primary : Colors.white,
                  fontWeight: _isCustomLocationPicked ? FontWeight.bold : FontWeight.normal,
                ),
              ),
              onPressed: _openLocationPicker,
            ),
            const SizedBox(height: 14),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Maksimum Katılımcı:'),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: _maxGuests > 2 ? () => setState(() => _maxGuests--) : null,
                    ),
                    Text('$_maxGuests Kişi', style: const TextStyle(fontWeight: FontWeight.bold)),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed: _maxGuests < 30 ? () => setState(() => _maxGuests++) : null,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _isLoading ? null : _submit,
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('Etkinliği Yayınla', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
