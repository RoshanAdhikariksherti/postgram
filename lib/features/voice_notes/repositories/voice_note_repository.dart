import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:postgram/core/services/storage/media_storage_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:postgram/features/voice_notes/models/voice_note_model.dart';

/// Voice Note Repository - Handles all data operations for voice notes
class VoiceNoteRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  VoiceNoteRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  // Collection names
  static const String _voiceNotesCollection = 'voice_notes';

  // Get current user ID
  String get _currentUserId => _auth.currentUser?.uid ?? '';

  // ===========================================================================
  // VOICE NOTE OPERATIONS
  // ===========================================================================

  /// Create a voice note and return the message ID
  Future<String> createVoiceNote({
    required String audioUrl,
    required int duration,
    int durationMs = 0,
    double size = 0,
    String? waveform,
    String? waveformData,
    required String conversationId,
  }) async {
    try {
      if (_currentUserId.isEmpty) {
        throw StateError('Sign in before sending a voice note.');
      }
      // Create voice note document
      final messageRef = _firestore
          .collection('conversations')
          .doc(conversationId)
          .collection('messages')
          .doc();
      final voiceNoteId = messageRef.id;
      final now = DateTime.now();
      final expiresAt = now.add(const Duration(hours: 24));
      final voiceNote = VoiceNoteModel(
        id: voiceNoteId,
        messageId: messageRef.id,
        conversationId: conversationId,
        senderId: _currentUserId,
        senderName: _auth.currentUser?.displayName ?? 'Unknown',
        audioUrl: audioUrl,
        duration: duration,
        durationMs: durationMs,
        size: size,
        waveform: waveform,
        sentAt: now,
        waveformData: waveformData,
      );

      final messageData = {
        'id': messageRef.id,
        'conversationId': conversationId,
        'senderUid': _currentUserId,
        'senderUsername':
            _auth.currentUser?.email?.split('@').first ?? _currentUserId,
        'senderDisplayName': _auth.currentUser?.displayName ?? 'Unknown',
        'senderPhotoUrl': _auth.currentUser?.photoURL,
        'type': 'audio',
        'voiceNoteId': voiceNoteId,
        'voiceNoteDurationSeconds': duration,
        'content': '',
        'mediaUrl': audioUrl,
        'fileName': 'voice_note.m4a',
        'fileSize': size.toInt(),
        'readByUids': [_currentUserId],
        'isPlayed': false,
        'createdAt': now.toIso8601String(),
        'expiresAt': Timestamp.fromDate(expiresAt),
      };

      // Start batch
      final batch = _firestore.batch();

      // Add voice note
      batch.set(_firestore.collection(_voiceNotesCollection).doc(voiceNoteId), {
        ...voiceNote.toFirestore(),
        'id': voiceNoteId,
        'expiresAt': Timestamp.fromDate(expiresAt),
      });

      batch.set(messageRef, messageData);

      // Update conversation
      batch.update(_firestore.collection('conversations').doc(conversationId), {
        'lastMessage': 'Voice note',
        'lastMessageTime': now.toIso8601String(),
        'lastMessageSenderUid': _currentUserId,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await batch.commit();

      return messageRef.id;
    } catch (e) {
      throw Exception('Failed to create voice note: $e');
    }
  }

  /// Upload audio file and create voice note
  Future<String> uploadAndCreateVoiceNote({
    required File audioFile,
    required String conversationId,
    String? waveformData,
    Function(double progress)? onUploadProgress,
  }) async {
    try {
      // Upload audio file
      final audioUrl = await _uploadAudio(
        audioFile,
        conversationId,
        onUploadProgress,
      );

      // Get file info
      final file = audioFile;
      final duration = await _getAudioDuration(file);
      final size = await file.length();

      // Create voice note
      final messageId = await createVoiceNote(
        audioUrl: audioUrl,
        duration: duration.inSeconds,
        durationMs: duration.inMilliseconds,
        size: size.toDouble(),
        waveformData: waveformData,
        conversationId: conversationId,
      );

      return messageId;
    } catch (e) {
      throw Exception('Failed to upload and create voice note: $e');
    }
  }

  /// Upload audio directly to Cloudinary.
  Future<String> _uploadAudio(
    File audioFile,
    String conversationId,
    Function(double)? onUploadProgress,
  ) async {
    try {
      final storage = MediaStorageService();
      final name =
          '${DateTime.now().millisecondsSinceEpoch}_${audioFile.uri.pathSegments.last}';
      final result = await storage.uploadAudioFile(
        audioFile,
        folder: 'chats/$conversationId/$_currentUserId',
        fileName: name,
        contentType: 'audio/mp4',
        onProgress: onUploadProgress,
      );
      return result.url;
    } catch (e) {
      throw Exception('Failed to upload audio: $e');
    }
  }

  /// Get audio duration from file
  Future<Duration> _getAudioDuration(File audioFile) async {
    final player = AudioPlayer();
    try {
      return await player.setFilePath(audioFile.path) ?? Duration.zero;
    } finally {
      await player.dispose();
    }
  }

  /// Get voice note by ID
  Future<VoiceNoteModel?> getVoiceNote(String voiceNoteId) async {
    try {
      final doc = await _firestore
          .collection(_voiceNotesCollection)
          .doc(voiceNoteId)
          .get();

      if (doc.exists) {
        return VoiceNoteModel.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to get voice note: $e');
    }
  }

  /// Get voice note by message ID
  Future<VoiceNoteModel?> getVoiceNoteByMessageId(String messageId) async {
    try {
      final query = await _firestore
          .collection(_voiceNotesCollection)
          .where('messageId', isEqualTo: messageId)
          .limit(1)
          .get();

      if (query.docs.isNotEmpty) {
        return VoiceNoteModel.fromFirestore(query.docs.first);
      }
      return null;
    } catch (e) {
      throw Exception('Failed to get voice note by message: $e');
    }
  }

  /// Get voice notes for a conversation
  Future<List<VoiceNoteModel>> getVoiceNotes(
    String conversationId, {
    int limit = 50,
    DocumentSnapshot? lastDocument,
  }) async {
    try {
      Query query = _firestore
          .collection(_voiceNotesCollection)
          .where('conversationId', isEqualTo: conversationId)
          .orderBy('sentAt', descending: true)
          .limit(limit);

      if (lastDocument != null) {
        query = query.startAfterDocument(lastDocument);
      }

      final snapshot = await query.get();
      return snapshot.docs
          .map((doc) => VoiceNoteModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      throw Exception('Failed to get voice notes: $e');
    }
  }

  /// Mark voice note as played
  Future<void> markAsPlayed(String voiceNoteId) async {
    try {
      final voiceNoteDoc = await _firestore
          .collection(_voiceNotesCollection)
          .doc(voiceNoteId)
          .get();

      if (voiceNoteDoc.exists) {
        final voiceNote = VoiceNoteModel.fromFirestore(voiceNoteDoc);

        // Only update if not already played
        if (!voiceNote.isPlayed) {
          await _firestore
              .collection(_voiceNotesCollection)
              .doc(voiceNoteId)
              .update({'isPlayed': true, 'playedAt': Timestamp.now()});

          // Also update the message
          await _firestore
              .collection('conversations')
              .doc(voiceNote.conversationId)
              .collection('messages')
              .doc(voiceNote.messageId)
              .update({'isPlayed': true});
        }
      }
    } catch (e) {
      throw Exception('Failed to mark voice note as played: $e');
    }
  }

  /// Delete voice note
  Future<void> deleteVoiceNote(String voiceNoteId) async {
    try {
      // Get voice note to find message ID
      final voiceNoteDoc = await _firestore
          .collection(_voiceNotesCollection)
          .doc(voiceNoteId)
          .get();

      if (!voiceNoteDoc.exists) return;

      final voiceNote = VoiceNoteModel.fromFirestore(voiceNoteDoc);

      // Start batch
      final batch = _firestore.batch();

      // Delete voice note
      batch.delete(
        _firestore.collection(_voiceNotesCollection).doc(voiceNoteId),
      );

      // Delete message if it exists
      if (voiceNote.messageId.isNotEmpty) {
        final messageRef = _firestore
            .collection('conversations')
            .doc(voiceNote.conversationId)
            .collection('messages')
            .doc(voiceNote.messageId);
        final messageDoc = await messageRef.get();

        if (messageDoc.exists) {
          if (voiceNote.senderId != _currentUserId) {
            throw StateError('Only the sender can delete this voice note.');
          }
          batch.delete(messageRef);
        }
      }

      await batch.commit();
    } catch (e) {
      throw Exception('Failed to delete voice note: $e');
    }
  }

  /// Get unplayed voice notes count for a conversation
  Future<int> getUnplayedCount(String conversationId) async {
    try {
      final query = await _firestore
          .collection(_voiceNotesCollection)
          .where('conversationId', isEqualTo: conversationId)
          .where('senderId', isNotEqualTo: _currentUserId)
          .where('isPlayed', isEqualTo: false)
          .get();

      return query.docs.length;
    } catch (e) {
      return 0;
    }
  }

  // ===========================================================================
  // WAVEFORM OPERATIONS
  // ===========================================================================

  /// Update waveform data for a voice note
  Future<void> updateWaveform(String voiceNoteId, String waveformData) async {
    try {
      await _firestore
          .collection(_voiceNotesCollection)
          .doc(voiceNoteId)
          .update({'waveformData': waveformData});
    } catch (e) {
      throw Exception('Failed to update waveform: $e');
    }
  }

  // ===========================================================================
  // STATISTICS
  // ===========================================================================

  /// Get voice note statistics for a user
  Future<Map<String, dynamic>> getVoiceNoteStats(String userId) async {
    try {
      // Total voice notes sent
      final sentQuery = await _firestore
          .collection(_voiceNotesCollection)
          .where('senderId', isEqualTo: userId)
          .get();

      // Total voice notes received
      final receivedQuery = await _firestore
          .collection(_voiceNotesCollection)
          .where('conversationId', whereIn: await _getUserConversations(userId))
          .where('senderId', isNotEqualTo: userId)
          .get();

      // Total duration sent
      final sentDuration = sentQuery.docs
          .map((doc) => doc['duration'] as int? ?? 0)
          .reduce((a, b) => a + b);

      // Total duration received
      final receivedDuration = receivedQuery.docs
          .map((doc) => doc['duration'] as int? ?? 0)
          .reduce((a, b) => a + b);

      return {
        'totalSent': sentQuery.docs.length,
        'totalReceived': receivedQuery.docs.length,
        'totalDurationSent': sentDuration,
        'totalDurationReceived': receivedDuration,
        'avgDurationSent': sentQuery.docs.isNotEmpty
            ? sentDuration / sentQuery.docs.length
            : 0,
        'avgDurationReceived': receivedQuery.docs.isNotEmpty
            ? receivedDuration / receivedQuery.docs.length
            : 0,
      };
    } catch (e) {
      return {
        'totalSent': 0,
        'totalReceived': 0,
        'totalDurationSent': 0,
        'totalDurationReceived': 0,
        'avgDurationSent': 0,
        'avgDurationReceived': 0,
      };
    }
  }

  /// Get user conversations
  Future<List<String>> _getUserConversations(String userId) async {
    try {
      final query = await _firestore
          .collection('conversations')
          .where('participants', arrayContains: userId)
          .get();

      return query.docs.map((doc) => doc.id).toList();
    } catch (e) {
      return [];
    }
  }
}
