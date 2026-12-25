import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import '../../core/theme/app_theme.dart';
import '../../core/api/api_client.dart';
import '../people/user_profile_screen.dart';
import '../../widgets/app_network_image.dart';

class FriendRequestsScreen extends StatefulWidget {
  const FriendRequestsScreen({super.key});

  @override
  State<FriendRequestsScreen> createState() => _FriendRequestsScreenState();
}

class _FriendRequestsScreenState extends State<FriendRequestsScreen> {
  bool _isLoading = true;
  List<dynamic> _requests = [];

  @override
  void initState() {
    super.initState();
    _fetchRequests();
  }

  Future<void> _fetchRequests() async {
    setState(() => _isLoading = true);
    try {
      final res = await ApiClient.dio.get('/friends/requests');
      if (mounted) {
        setState(() {
          _requests = res.data is List ? res.data : [];
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _respond(String requestId, String action) async {
    try {
      await ApiClient.dio.post('/friends/requests/$requestId/respond', data: {
        'action': action,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(action == 'ACCEPT' ? 'Arkadaşlık isteği kabul edildi.' : 'İstek reddedildi.'),
            backgroundColor: action == 'ACCEPT' ? AppColors.success : Colors.grey.shade700,
          ),
        );
        _fetchRequests();
      }
    } on DioException catch (e) {
      final msg = e.response?.data?['message'] ?? 'İşlem başarısız.';
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg.toString()), backgroundColor: AppColors.error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Arkadaşlık İstekleri', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _requests.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.person_add_disabled_outlined, size: 64, color: Colors.grey.shade400),
                      const SizedBox(height: 12),
                      const Text(
                        'Bekleyen arkadaşlık isteği yok',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _fetchRequests,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _requests.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (ctx, idx) {
                      final item = _requests[idx];
                      final requestId = item['id'];
                      final requester = item['requester'] ?? {};
                      final profile = requester['profile'] ?? {};
                      final rawPhotoUrl = profile['photoUrl1'] ?? requester['photoUrl1'] ?? requester['photoUrl'];
                      final photoUrl = (rawPhotoUrl != null && rawPhotoUrl.toString().isNotEmpty)
                          ? ApiClient.formatUrl(rawPhotoUrl.toString())
                          : null;
                      final fullName = requester['fullName'] ?? 'Kullanıcı';
                      final username = requester['username'] ?? '';

                      return Card(
                        elevation: 1,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              GestureDetector(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => UserProfileScreen(userId: requester['id']),
                                    ),
                                  ).then((_) => _fetchRequests());
                                },
                                child: photoUrl != null
                                    ? AppNetworkImage(
                                        imageUrl: photoUrl,
                                        width: 52,
                                        height: 52,
                                        borderRadius: 26,
                                      )
                                    : CircleAvatar(
                                        radius: 26,
                                        backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                                        child: Text(
                                          fullName.isNotEmpty ? fullName[0].toUpperCase() : 'U',
                                          style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary),
                                        ),
                                      ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      fullName,
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                    ),
                                    if (username.isNotEmpty)
                                      Text(
                                        '@$username',
                                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                                      ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 30),
                                tooltip: 'Kabul Et',
                                onPressed: () => _respond(requestId, 'ACCEPT'),
                              ),
                              IconButton(
                                icon: const Icon(Icons.cancel_rounded, color: AppColors.error, size: 30),
                                tooltip: 'Reddet',
                                onPressed: () => _respond(requestId, 'REJECT'),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
