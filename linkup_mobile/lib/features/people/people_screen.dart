import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/api/api_client.dart';
import 'user_profile_screen.dart';
import '../friends/friend_requests_screen.dart';
import '../../widgets/app_network_image.dart';

class PeopleScreen extends StatefulWidget {
  const PeopleScreen({super.key});

  @override
  State<PeopleScreen> createState() => _PeopleScreenState();
}

class _PeopleScreenState extends State<PeopleScreen> {
  List<dynamic> users = [];
  int pendingRequestsCount = 0;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchNearbyUsers();
    _fetchPendingRequestsCount();
  }

  Future<void> _loadData() async {
    await _fetchNearbyUsers();
    await _fetchPendingRequestsCount();
  }

  Future<void> _fetchNearbyUsers() async {
    setState(() => isLoading = true);
    try {
      final res = await ApiClient.dio.get('/users/nearby', queryParameters: {
        'lat': 38.4350,
        'lng': 27.1400,
      });
      if (mounted) {
        setState(() => users = res.data is List ? res.data : []);
      }
    } catch (e) {
      debugPrint('Kullanıcı çekme hatası: $e');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _fetchPendingRequestsCount() async {
    try {
      final res = await ApiClient.dio.get('/friends/requests');
      if (mounted && res.data is List) {
        setState(() => pendingRequestsCount = (res.data as List).length);
      }
    } catch (e) {
      debugPrint('İstek sayısı çekme hatası: $e');
    }
  }

  String? _resolveUserPhoto(Map<String, dynamic> user) {
    final raw = user['photoUrl1'] ??
        user['photoUrl'] ??
        user['profile']?['photoUrl1'] ??
        user['profile']?['photoUrl'];
    if (raw == null || raw.toString().isEmpty) return null;
    return ApiClient.formatUrl(raw.toString());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Yakındaki İnsanlar', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: Badge(
              isLabelVisible: pendingRequestsCount > 0,
              label: Text('$pendingRequestsCount'),
              child: const Icon(Icons.group_add_outlined),
            ),
            tooltip: 'Arkadaşlık İstekleri',
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const FriendRequestsScreen()),
              );
              _fetchPendingRequestsCount();
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Yenile',
            onPressed: _loadData,
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : users.isEmpty
              ? RefreshIndicator(
                  onRefresh: _loadData,
                  child: ListView(
                    children: const [
                      SizedBox(height: 120),
                      Center(child: Text('Çevrende henüz aktif kullanıcı bulunamadı.')),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadData,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    cacheExtent: 600,
                    itemCount: users.length,
                    separatorBuilder: (_, __) => const Divider(height: 24),
                    itemBuilder: (context, index) {
                      final user = users[index] as Map<String, dynamic>;
                      final photoUrl = _resolveUserPhoto(user);
                      final fullName = user['fullName'] ?? 'Kullanıcı';
                      final username = user['username'] ?? '';
                      final age = user['age']?.toString() ?? '';
                      final distanceText = user['distanceText'] ?? '';
                      final rating = (user['rating'] ?? 10.0).toString();

                      return InkWell(
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => UserProfileScreen(userId: user['id']),
                            ),
                          );
                          _fetchPendingRequestsCount();
                        },
                        child: Row(
                          children: [
                            (photoUrl != null && photoUrl.isNotEmpty)
                                ? AppNetworkImage(
                                    imageUrl: photoUrl,
                                    width: 56,
                                    height: 56,
                                    borderRadius: 28,
                                  )
                                : CircleAvatar(
                                    radius: 28,
                                    backgroundColor: AppColors.primary.withValues(alpha: 0.2),
                                    child: Text(
                                      fullName.isNotEmpty ? fullName[0].toUpperCase() : 'U',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 18,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        fullName,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                      ),
                                      if (age.isNotEmpty) ...[
                                        const SizedBox(width: 4),
                                        Text(', $age', style: const TextStyle(color: Colors.grey, fontSize: 14)),
                                      ],
                                    ],
                                  ),
                                  if (username.isNotEmpty)
                                    Text(
                                      '@$username',
                                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                                    ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      const Icon(Icons.location_on_outlined, size: 14, color: AppColors.primary),
                                      const SizedBox(width: 2),
                                      Text(distanceText, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.amber.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.star_rounded, color: Colors.amber, size: 16),
                                  const SizedBox(width: 2),
                                  Text(
                                    rating,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.amber),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
