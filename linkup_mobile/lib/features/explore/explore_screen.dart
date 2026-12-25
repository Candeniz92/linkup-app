import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:dio/dio.dart';
import '../../core/theme/app_theme.dart';
import '../../core/api/api_client.dart';
import 'create_event_sheet.dart';
import 'event_detail_screen.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  String selectedCategory = 'ALL';
  String sortBy = 'DISTANCE';
  String timeFilter = 'ALL';
  bool isMapView = false;
  Map<String, dynamic>? selectedMapEvent;

  List<dynamic> events = [];
  bool isLoading = true;

  final categories = [
    {'label': 'Tümü', 'value': 'ALL', 'icon': Icons.explore_outlined},
    {'label': 'Kahve', 'value': 'COFFEE', 'icon': Icons.coffee_outlined},
    {'label': 'Spor', 'value': 'SPORTS', 'icon': Icons.fitness_center_rounded},
    {'label': 'Oyun', 'value': 'GAMING', 'icon': Icons.sports_esports_outlined},
    {'label': 'Yürüyüş', 'value': 'WALKING', 'icon': Icons.directions_walk_rounded},
    {'label': 'Yemek', 'value': 'FOOD', 'icon': Icons.restaurant_outlined},
    {'label': 'Sinema', 'value': 'CINEMA', 'icon': Icons.movie_outlined},
    {'label': 'Eğlence', 'value': 'ENTERTAINMENT', 'icon': Icons.nightlife_outlined},
  ];

  final MapController _mapController = MapController();
  LatLng _currentLocation = const LatLng(38.4350, 27.1400);

  @override
  void initState() {
    super.initState();
    _determinePositionAndFetch();
  }

  Future<void> _determinePositionAndFetch() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (serviceEnabled) {
        LocationPermission permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }

        if (permission == LocationPermission.whileInUse || permission == LocationPermission.always) {
          Position position = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.medium,
            timeLimit: const Duration(seconds: 4),
          );
          if (mounted) {
            _currentLocation = LatLng(position.latitude, position.longitude);
            if (isMapView) {
              _mapController.move(_currentLocation, 14.0);
            }
          }
        }
      }
    } catch (e) {
      debugPrint('GPS konumu varsayılan olarak kaldı: $e');
    }

    if (mounted) {
      _fetchEvents();
    }
  }

  Future<void> _fetchEvents() async {
    setState(() => isLoading = true);
    try {
      final queryParams = <String, dynamic>{
        'lat': _currentLocation.latitude,
        'lng': _currentLocation.longitude,
        'sortBy': sortBy,
      };

      if (selectedCategory != 'ALL') {
        queryParams['category'] = selectedCategory;
      }

      if (timeFilter != 'ALL') {
        queryParams['timeFilter'] = timeFilter;
      }

      final res = await ApiClient.dio.get('/events/nearby', queryParameters: queryParams);
      if (mounted) {
        setState(() {
          events = res.data;
          if (selectedMapEvent != null) {
            selectedMapEvent = events.firstWhere(
              (e) => e['id'] == selectedMapEvent!['id'],
              orElse: () => null,
            );
          }
        });
      }
    } on DioException catch (e) {
      debugPrint('Etkinlik çekme Dio hatası: ${e.response?.statusCode} - ${e.response?.data}');
    } catch (e) {
      debugPrint('Etkinlik çekme genel hata: $e');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _openCreateEvent() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => CreateEventSheet(onCreated: _fetchEvents),
    );
  }

  void _showFilterSortSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Sırala & Filtrele', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text('SIRALAMA', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textSecondary, letterSpacing: 0.5)),
                                       const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('En Yakın', style: TextStyle(color: Colors.white)),
                          selected: sortBy == 'DISTANCE',
                          selectedColor: AppColors.primary,
                          onSelected: (_) => setSheetState(() => sortBy = 'DISTANCE'),
                        ),
                        ChoiceChip(
                          label: const Text('En Yaklaşan Tarih', style: TextStyle(color: Colors.white)),
                          selected: sortBy == 'DATE',
                          selectedColor: AppColors.primary,
                          onSelected: (_) => setSheetState(() => sortBy = 'DATE'),
                        ),
                        ChoiceChip(
                          label: const Text('En Popüler', style: TextStyle(color: Colors.white)),
                          selected: sortBy == 'POPULAR',
                          selectedColor: AppColors.primary,
                          onSelected: (_) => setSheetState(() => sortBy = 'POPULAR'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'ZAMAN ARALIĞI',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textSecondary,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('Tüm Zamanlar', style: TextStyle(color: Colors.white)),
                          selected: timeFilter == 'ALL',
                          selectedColor: AppColors.primary,
                          onSelected: (_) => setSheetState(() => timeFilter = 'ALL'),
                        ),
                        ChoiceChip(
                          label: const Text('Bugün', style: TextStyle(color: Colors.white)),
                          selected: timeFilter == 'TODAY',
                          selectedColor: AppColors.primary,
                          onSelected: (_) => setSheetState(() => timeFilter = 'TODAY'),
                        ),
                        ChoiceChip(
                          label: const Text('Bu Hafta', style: TextStyle(color: Colors.white)),
                          selected: timeFilter == 'THIS_WEEK',
                          selectedColor: AppColors.primary,
                          onSelected: (_) => setSheetState(() => timeFilter = 'THIS_WEEK'),
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _fetchEvents();
                        },
                        child: const Text('Filtreleri Uygula', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildChoiceChip(String label, bool isSelected, VoidCallback onTap) {
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      selectedColor: AppColors.primary.withValues(alpha: 0.15),
      labelStyle: TextStyle(
        color: isSelected ? AppColors.primary : AppColors.textPrimary,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        fontSize: 13,
      ),
      side: BorderSide(
        color: isSelected ? AppColors.primary : Colors.grey.shade300,
      ),
      onSelected: (_) => onTap(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Etkinlikleri Keşfet', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        actions: [
          IconButton(
            tooltip: 'Sırala ve Filtrele',
            icon: const Icon(Icons.tune_rounded),
            onPressed: _showFilterSortSheet,
          ),
          IconButton(
            tooltip: isMapView ? 'Liste Görünümü' : 'Harita Görünümü',
            icon: Icon(isMapView ? Icons.format_list_bulleted_rounded : Icons.map_rounded),
            onPressed: () {
              setState(() {
                isMapView = !isMapView;
                selectedMapEvent = null;
              });
            },
          ),
          IconButton(
            tooltip: 'Yenile',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _determinePositionAndFetch,
          ),
        ],
      ),
                  floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 82),
        child: FloatingActionButton(
          backgroundColor: AppColors.primary,
          onPressed: _openCreateEvent,
          tooltip: 'Etkinlik Oluştur',
          child: const Icon(Icons.add_rounded, color: Colors.white, size: 28), // Burada standart FloatingActionButton kullandık
        ),
      ),



      body: Column(
        children: [
          Container(
            height: 46,
            margin: const EdgeInsets.only(top: 8, bottom: 6),
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              scrollDirection: Axis.horizontal,
              itemCount: categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final cat = categories[index];
                final isSelected = selectedCategory == cat['value'];
                return ActionChip(
                  avatar: Icon(
                    cat['icon'] as IconData,
                    size: 16,
                    color: isSelected ? Colors.white : AppColors.primary,
                  ),
                  label: Text(cat['label'] as String),
                  backgroundColor: isSelected ? AppColors.primary : Colors.white,
                  side: BorderSide(
                    color: isSelected ? AppColors.primary : Colors.grey.shade300,
                  ),
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : AppColors.textPrimary,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    fontSize: 12,
                  ),
                  onPressed: () {
                    setState(() => selectedCategory = cat['value'] as String);
                    _fetchEvents();
                  },
                );
              },
            ),
          ),
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : isMapView
                    ? _buildMapView()
                    : _buildListView(),
          ),
        ],
      ),
    );
  }

  Widget _buildMapView() {
    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: _currentLocation,
            initialZoom: 13.5,
            onTap: (_, __) {
              if (selectedMapEvent != null) {
                setState(() => selectedMapEvent = null);
              }
            },
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.linkup.linkup_mobile',
            ),
            MarkerLayer(
              markers: [
                Marker(
                  point: _currentLocation,
                  width: 38,
                  height: 38,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2.5),
                        ),
                      ),
                    ),
                  ),
                ),
                ...events.map((e) {
                  final lat = (e['latitude'] as num?)?.toDouble() ?? _currentLocation.latitude;
                  final lng = (e['longitude'] as num?)?.toDouble() ?? _currentLocation.longitude;
                  final isSelected = selectedMapEvent?['id'] == e['id'];

                  return Marker(
                    point: LatLng(lat, lng),
                    width: isSelected ? 48 : 40,
                    height: isSelected ? 48 : 40,
                    child: GestureDetector(
                      onTap: () {
                        setState(() => selectedMapEvent = e);
                        _mapController.move(LatLng(lat, lng), 14.5);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        decoration: BoxDecoration(
                          color: isSelected ? AppColors.secondary : AppColors.primary,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.25),
                              blurRadius: 6,
                              offset: const Offset(0, 3),
                            ),
                          ],
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(Icons.local_activity_rounded, color: Colors.white, size: 20),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ],
        ),

        Positioned(
          right: 16,
          top: 16,
          child: FloatingActionButton.small(
            heroTag: 'myLocationBtn',
            backgroundColor: Colors.white,
            foregroundColor: AppColors.primary,
            elevation: 3,
            onPressed: () => _mapController.move(_currentLocation, 14.5),
            child: const Icon(Icons.my_location_rounded),
          ),
        ),

        if (selectedMapEvent != null)
          Positioned(
            left: 16,
            right: 16,
            bottom: 110, // FAB ile çakışmayı önlemek için yukarı kaydırıldı
            child: Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              elevation: 6,
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(14.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            selectedMapEvent!['category'] ?? 'DİĞER',
                            style: const TextStyle(color: AppColors.primary, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: () => setState(() => selectedMapEvent = null),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      selectedMapEvent!['title'],
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      selectedMapEvent!['description'] ?? '',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.location_on_outlined, size: 16, color: AppColors.primary),
                            const SizedBox(width: 4),
                            Text(selectedMapEvent!['distanceText'] ?? '', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          ),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => EventDetailScreen(
                                  event: selectedMapEvent!,
                                  onRefresh: _fetchEvents,
                                ),
                              ),
                            );
                          },
                          child: const Text('Detayları Gör', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildListView() {
    if (events.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.event_busy_rounded, size: 48, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            const Text('Bu kriterlere uygun etkinlik bulunamadı.', style: TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w500)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 120),
      itemCount: events.length,
      itemBuilder: (context, index) {
        final event = events[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          elevation: 1,
          color: Colors.white,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => EventDetailScreen(
                    event: event,
                    onRefresh: _fetchEvents,
                  ),
                ),
              );
            },
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.secondary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          event['category'] ?? 'DİĞER',
                          style: const TextStyle(color: AppColors.secondary, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ),
                      Row(
                        children: [
                          const Icon(Icons.star_rounded, size: 16, color: Colors.amber),
                          const SizedBox(width: 4),
                          Text('${event['host']['rating']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    event['title'],
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    event['description'],
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.location_on_outlined, size: 16, color: AppColors.primary),
                          const SizedBox(width: 4),
                          Text(event['distanceText'] ?? '', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                        ],
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: event['canJoin'] ? AppColors.primary : Colors.grey,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                        ),
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => EventDetailScreen(
                                event: event,
                                onRefresh: _fetchEvents,
                              ),
                            ),
                          );
                        },
                        child: Text(
                          event['canJoin'] ? 'İncele' : 'Pro Gerekir',
                          style: const TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
