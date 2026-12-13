import 'dart:io';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:tus_client_dart/tus_client_dart.dart';
import 'package:postgram/core/config/app_constants.dart';

class ReelsUploadService {
  /// Requests a direct upload URL from the backend for Cloudflare Stream.
  static Future<Map<String, dynamic>> _getUploadUrl() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('User not signed in');
    final token = await user.getIdToken();

    final response = await http.post(
      Uri.parse('${AppConstants.defaultApiBaseUrl}/api/reels/upload-url'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'duration': 60}),
    );

    if (response.statusCode != 200) {
      throw Exception('Failed to get upload URL: ${response.body}');
    }

    return jsonDecode(response.body);
  }

  /// Uploads a video file using the Tus resumable upload protocol.
  static Future<String> uploadReel({
    required File file,
    required Function(double progress) onProgress,
  }) async {
    // 1. Get direct upload URL from backend
    final uploadData = await _getUploadUrl();
    final uploadUrl = uploadData['uploadUrl'];
    final videoUid = uploadData['uid'];

    // 2. Initialize Tus client for resumable upload
    final client = TusClient(
      file,
      uploadUrl: Uri.parse(uploadUrl),
      metadata: {
        'name': file.path.split('/').last,
      },
    );

    // 3. Start upload with progress tracking
    await client.upload(
      onProgress: (progress) {
        onProgress(progress);
      },
      onComplete: () {
        print('Upload complete for video UID: $videoUid');
      },
    );

    return videoUid;
  }
}
