import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

class AppNetworkImage extends StatelessWidget {
  final String? imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final double borderRadius;
  final Widget? errorWidget;

  const AppNetworkImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius = 0.0,
    this.errorWidget,
  });

  @override
  Widget build(BuildContext context) {
    if (imageUrl == null || imageUrl!.trim().isEmpty) {
      return _buildFallback();
    }

    // Backend'den sadece "/uploads/..." geliyorsa baseUrl ile birleştirme kontrolü
    final fullUrl = imageUrl!.startsWith('http')
        ? imageUrl!
        : 'http://10.0.2.2:3000$imageUrl'; // Cihazına/IP adresine göre baseUrl

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: CachedNetworkImage(
        imageUrl: fullUrl,
        width: width,
        height: height,
        fit: fit,
        // EKRAN BELLEĞİ OPTİMİZASYONU:
        // Cihazın ekran piksel oranına göre görseli RAM'de küçültür (OOM çökmelerini önler)
        memCacheWidth: width != null ? (width! * 2).toInt() : 600,
        memCacheHeight: height != null ? (height! * 2).toInt() : 600,
        placeholder: (context, url) => Container(
          width: width,
          height: height,
          color: Colors.grey.shade900,
          child: const Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.deepPurpleAccent),
            ),
          ),
        ),
        errorWidget: (context, url, error) => _buildFallback(),
      ),
    );
  }

  Widget _buildFallback() {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.grey.shade800,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: errorWidget ?? const Icon(Icons.broken_image, color: Colors.white54, size: 24),
    );
  }
}
