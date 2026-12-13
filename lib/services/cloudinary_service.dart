import 'package:flutter/foundation.dart';
import '../models/api_error.dart';
import 'api_service.dart';

class CloudinaryService {
  static final CloudinaryService _instance = CloudinaryService._internal();
  factory CloudinaryService() => _instance;
  CloudinaryService._internal();

  /// Uploads an image via the PeerTask backend (`POST /uploads/image`) so
  /// avatars and task attachments work reliably on both Web and Android without
  /// external third-party upload credentials.
  /// [folder] must be one the server allows: `avatars` or `task-attachments`.
  Future<String> uploadImage({
    required ApiService api,
    required Uint8List imageBytes,
    required String fileName,
    String folder = 'task-attachments',
  }) async {
    try {
      return await api.uploadImageBytes(
        imageBytes: imageBytes,
        fileName: fileName,
        folder: folder,
      );
    } catch (e) {
      if (e is ApiError) rethrow;
      debugPrint('Image upload error: $e');
      throw ApiError.server('Failed to upload image');
    }
  }

  /// Get optimized image URL with transformations
  String getOptimizedUrl(
    String imageUrl, {
    int? width,
    int? height,
    String quality = 'auto',
    String format = 'auto',
  }) {
    if (!imageUrl.contains('cloudinary.com')) {
      return imageUrl;
    }

    final transformations = <String>[];

    if (width != null) transformations.add('w_$width');
    if (height != null) transformations.add('h_$height');
    transformations.add('q_$quality');
    transformations.add('f_$format');

    final transformation = transformations.join(',');

    return imageUrl.replaceFirst('/upload/', '/upload/$transformation/');
  }
}
