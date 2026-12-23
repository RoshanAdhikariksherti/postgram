import 'dart:async';
import 'dart:io' show File;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/features/messaging/providers/voice_blob_reader.dart'
    if (dart.library.js_interop) 'package:postgram/features/messaging/providers/voice_blob_reader_web.dart'
    as voice_reader;
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart'
    show ImagePicker, ImageSource, XFile;
import 'package:just_audio/just_audio.dart';
import 'package:postgram/core/services/permissions/app_permissions_service.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/services/storage/media_storage_service.dart';
import 'package:postgram/core/widgets/media_size_guard.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/avatar_widget.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/calls/models/call_model.dart';
import 'package:postgram/features/calls/repositories/call_repository.dart';
import 'package:postgram/features/disappearing_messages/models/disappearing_message_model.dart';
import 'package:postgram/features/disappearing_messages/services/disappearing_message_service.dart';
import 'package:postgram/features/messaging/providers/audio_recorder_provider.dart';
import 'package:postgram/features/presence/services/presence_service.dart';
import 'package:postgram/features/messaging/repositories/chat_repository.dart';
import 'package:postgram/shared/models/message_model.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:url_launcher/url_launcher.dart';

class ChatDetailScreen extends ConsumerStatefulWidget {
  final String conversationId;
  final String targetUid;
  final String targetName;
  final String? targetPhotoUrl;

  const ChatDetailScreen({
    super.key,
    required this.conversationId,
    required this.targetUid,
    required this.targetName,
    this.targetPhotoUrl,
  });

  @override
  ConsumerState<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends ConsumerState<ChatDetailScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();
  final AudioPlayer _audioPlayer = AudioPlayer();
  late final ChatRepository _chatRepository;
  late final DisappearingMessageService _disappearingMessageService;
  StreamSubscription<ConversationDisappearingSettings>? _settingsSubscription;
  String? _activeAudioMessageId;
  String? _replyToMessageId;
  String? _replyToText;
  MessageModel? _editingMessage;
  bool _isRecording = false;
  bool _isSending = false;
  bool _hasMessageText = false;
  bool _isSavingExpiry = false;
  int _disappearingSeconds = 0;
  DateTime? _recordingStartedAt;
  final Set<String> _deletingExpiredMessageIds = {};
  final MediaCompressionService _compressionService =
      const MediaCompressionService();
  final List<_PendingMediaMessage> _pendingMediaMessages = [];

  // Advanced messaging state (typing / read receipts / pin / search).
  final Map<String, String> _pinnedMessages = {};
  final Set<String> _pendingPinIds = {};
  final TextEditingController _searchController = TextEditingController();
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
  _typingSubscription;
  Timer? _typingDebounce;
  Timer? _typingClear;
  bool _otherTyping = false;
  bool _searchActive = false;
  String _searchQuery = '';

  // The actual other participant. Seeded from navigation extra (targetUid) and,
  // when missing (deep-link / notification tap), resolved from the conversation
  // document. Used consistently for the header, typing, read receipts and
  // markMessagesRead so none of them silently no-op on direct entry.
  String _peerUid = '';

  @override
  void initState() {
    super.initState();
    _chatRepository = ref.read(chatRepositoryProvider);
    _disappearingMessageService = ref.read(disappearingMessageServiceProvider);
    _messageController.addListener(_onMessageChanged);
    _scrollToBottom();
    _focusNode.addListener(_onFocusChanged);
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user != null) {
      final conversationId = widget.conversationId.isNotEmpty
          ? widget.conversationId
          : widget.targetUid.isNotEmpty
          ? _chatRepository.getConversationId(user.uid, widget.targetUid)
          : '';
      // Seed the peer from navigation extra; when absent it is resolved below.
      _peerUid = widget.targetUid;
      if (conversationId.isNotEmpty) {
        _settingsSubscription = _disappearingMessageService
            .streamConversationSettings(conversationId)
            .listen((settings) {
              if (mounted) {
                setState(
                  () => _disappearingSeconds = settings.hasDisappearingEnabled
                      ? settings.timer.seconds
                      : 0,
                );
              }
            });
        _typingSubscription = _chatRepository
            .streamConversation(conversationId)
            .listen((snap) {
              if (_peerUid.isEmpty) return;
              final typing = (snap.data()?['typing'] as Map?) ?? const {};
              final raw = typing[_peerUid];
              DateTime? at;
              if (raw is Timestamp) {
                at = raw.toDate();
              } else if (raw is String) {
                at = DateTime.tryParse(raw);
              }
              final isTyping =
                  at != null && DateTime.now().difference(at).inSeconds < 6;
              if (mounted && isTyping != _otherTyping) {
                setState(() => _otherTyping = isTyping);
              }
            });
        if (_peerUid.isNotEmpty) {
          unawaited(
            _chatRepository.markMessagesRead(
              conversationId: conversationId,
              otherUid: _peerUid,
              uid: user.uid,
            ),
          );
        } else {
          // Deep-link / notification entry without extra: resolve the real peer
          // from the conversation doc, then mark read + light up the header.
          unawaited(_initDeepLinkPeer(conversationId, user.uid));
        }
      }
    }
  }

  /// Resolves the other participant for conversations opened without a known
  /// targetUid (deep links, notification taps). Never treats the authenticated
  /// user as the recipient, and degrades gracefully for group/invalid/deleted
  /// conversations by leaving [_peerUid] empty (header falls back to "Chat").
  Future<void> _initDeepLinkPeer(String conversationId, String myUid) async {
    try {
      final resolved = await _resolveRecipientUid(conversationId);
      if (!mounted) return;
      if (resolved.isEmpty || resolved == myUid) return;
      setState(() => _peerUid = resolved);
      unawaited(
        _chatRepository.markMessagesRead(
          conversationId: conversationId,
          otherUid: resolved,
          uid: myUid,
        ),
      );
    } catch (_) {
      // Not a resolvable single-peer direct conversation — keep the fallback UI.
    }
  }

  @override
  void dispose() {
    _messageController.removeListener(_onMessageChanged);
    _messageController.dispose();
    _scrollController.dispose();
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();
    unawaited(_settingsSubscription?.cancel());
    unawaited(_audioPlayer.dispose());
    _typingDebounce?.cancel();
    _typingClear?.cancel();
    unawaited(_typingSubscription?.cancel());
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _toggleAudioMessage(MessageModel message) async {
    final mediaUrl = message.mediaUrl;
    if (mediaUrl == null || mediaUrl.isEmpty) return;

    try {
      if (_activeAudioMessageId != message.id) {
        setState(() => _activeAudioMessageId = message.id);
        await _audioPlayer.setUrl(mediaUrl);
      } else if (_audioPlayer.processingState == ProcessingState.completed) {
        await _audioPlayer.seek(Duration.zero);
      }

      if (_audioPlayer.playing) {
        await _audioPlayer.pause();
      } else {
        await _audioPlayer.play();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _activeAudioMessageId = null);
      _showSendError('This audio message could not be played.');
    }
  }

  void _onMessageChanged() {
    final hasText = _messageController.text.trim().isNotEmpty;
    if (hasText != _hasMessageText) {
      setState(() => _hasMessageText = hasText);
    }
    _emitTyping(hasText);
  }

  void _emitTyping(bool hasText) {
    if (widget.conversationId.isEmpty) return;
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return;
    _typingDebounce?.cancel();
    if (!hasText) return;
    _typingDebounce = Timer(const Duration(milliseconds: 900), () {
      unawaited(
        _chatRepository.setTyping(
          conversationId: widget.conversationId,
          uid: user.uid,
          typing: true,
        ),
      );
      _typingClear?.cancel();
      _typingClear = Timer(const Duration(seconds: 5), () {
        unawaited(
          _chatRepository.setTyping(
            conversationId: widget.conversationId,
            uid: user.uid,
            typing: false,
          ),
        );
      });
    });
  }

  void _clearTyping() {
    _typingDebounce?.cancel();
    _typingClear?.cancel();
    if (widget.conversationId.isEmpty) return;
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) return;
    unawaited(
      _chatRepository.setTyping(
        conversationId: widget.conversationId,
        uid: user.uid,
        typing: false,
      ),
    );
  }

  void _onFocusChanged() {
    if (_focusNode.hasFocus && _replyToMessageId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      });
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<String> _resolveRecipientUid(String conversationId) async {
    if (widget.targetUid.isNotEmpty) return widget.targetUid;
    return _chatRepository.getOtherParticipantUid(conversationId);
  }

  void _showSendError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _sendMessage() async {
    if (_isSending) return;
    final content = _messageController.text.trim();
    if (content.isEmpty) return;

    final currentUser = ref.read(authRepositoryProvider).currentUser;
    if (currentUser == null) return;

    final convId = widget.conversationId.isNotEmpty
        ? widget.conversationId
        : _chatRepository.getConversationId(currentUser.uid, widget.targetUid);

    setState(() => _isSending = true);
    try {
      final editing = _editingMessage;
      if (editing != null) {
        await _chatRepository.editMessage(
          conversationId: editing.conversationId,
          messageId: editing.id,
          newContent: content,
          senderUid: editing.senderUid,
          currentUid: currentUser.uid,
        );
        if (!mounted) return;
        _messageController.clear();
        setState(() => _editingMessage = null);
        return;
      }

      final recipientUid = await _resolveRecipientUid(convId);
      final message = MessageModel(
        id: '',
        conversationId: convId,
        senderUid: currentUser.uid,
        senderUsername: currentUser.email?.split('@').first ?? currentUser.uid,
        senderDisplayName:
            currentUser.displayName ??
            currentUser.email?.split('@').first ??
            'User',
        senderPhotoUrl: currentUser.photoURL,
        content: content,
        type: MessageType.text,
        replyToMessageId: _replyToMessageId,
        replyToText: _replyToText,
        createdAt: DateTime.now(),
      );

      await _chatRepository.sendMessage(
        conversationId: convId,
        recipientUid: recipientUid,
        message: message,
        expiresAt: _expiryForMessage(),
      );
      if (!mounted) return;
      _messageController.clear();
      _clearTyping();
      setState(() {
        _replyToMessageId = null;
        _replyToText = null;
      });
      _scrollToBottom();
    } catch (error) {
      debugPrint('Failed to send chat message: $error');
      _showSendError('Message could not be sent. Please try again.');
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  DateTime? _expiryForMessage({bool isVoiceNote = false}) {
    final now = DateTime.now();
    DateTime? expiry = _disappearingSeconds > 0
        ? now.add(Duration(seconds: _disappearingSeconds))
        : null;
    if (isVoiceNote) {
      final voiceNoteExpiry = now.add(const Duration(hours: 24));
      if (expiry == null || voiceNoteExpiry.isBefore(expiry)) {
        expiry = voiceNoteExpiry;
      }
    }
    return expiry;
  }

  Future<void> _setDisappearingTimer(
    BuildContext sheetContext,
    DisappearingMessageTimer timer,
  ) async {
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null || _peerUid.isEmpty || _isSavingExpiry) return;
    setState(() => _isSavingExpiry = true);
    try {
      final conversationId = await _chatRepository.ensureDirectConversation(
        firstUid: user.uid,
        secondUid: _peerUid,
      );
      if (timer == DisappearingMessageTimer.off) {
        await _disappearingMessageService.disableDisappearingMessages(
          conversationId,
        );
      } else {
        await _disappearingMessageService.enableDisappearingMessages(
          conversationId: conversationId,
          timer: timer,
        );
      }
      if (sheetContext.mounted) Navigator.of(sheetContext).pop();
    } catch (_) {
      if (mounted) {
        _showSendError('Could not update disappearing message settings.');
      }
    } finally {
      if (mounted) setState(() => _isSavingExpiry = false);
    }
  }

  void _showDisappearingTimerSheet() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: const Text('Disappearing messages'),
                subtitle: const Text(
                  'New messages expire after the selected time. Voice notes expire within 24 hours.',
                ),
                trailing: _isSavingExpiry
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : null,
              ),
              for (final timer in DisappearingMessageTimer.values)
                if (timer != DisappearingMessageTimer.custom)
                  ListTile(
                    leading: Icon(
                      timer.seconds == _disappearingSeconds
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                    ),
                    title: Text(timer.displayName),
                    onTap: _isSavingExpiry
                        ? null
                        : () => _setDisappearingTimer(sheetContext, timer),
                  ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _startCall({required bool isVideo}) async {
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null || _peerUid.isEmpty) return;
    final permitted = await AppPermissionsService.ensureCallPermissions(
      isVideo: isVideo,
    );
    if (!permitted) {
      _showSendError(
        isVideo
            ? 'Camera and microphone permissions are required for video calls.'
            : 'Microphone permission is required for audio calls.',
      );
      return;
    }
    try {
      final callId = await ref
          .read(callRepositoryProvider)
          .startCall(
            calleeUid: _peerUid,
            calleeName: widget.targetName,
            calleePhoto: widget.targetPhotoUrl,
            type: isVideo ? CallType.video : CallType.voice,
          );
      if (!mounted) return;
      context.push(
        '/call/${Uri.encodeComponent(callId)}',
        extra: {
          'targetUid': _peerUid,
          'targetName': widget.targetName,
          'targetPhotoUrl': widget.targetPhotoUrl,
          'isVideo': isVideo,
        },
      );
    } catch (error) {
      debugPrint('Could not start call: $error');
      final message = error is StateError
          ? error.message.toString()
          : 'Could not start the call. Check call permissions and try again.';
      _showSendError(message);
    }
  }

  void _expireMessage(MessageModel message) {
    if (!_deletingExpiredMessageIds.add(message.id)) return;
    unawaited(_chatRepository.deleteExpiredMessage(message).catchError((_) {}));
  }

  Future<void> _sendMediaMessage(
    ImageSource source, {
    required bool isVideo,
  }) async {
    if (_isSending) return;
    final currentUser = ref.read(authRepositoryProvider).currentUser;
    if (currentUser == null) return;

    final picker = ImagePicker();
    XFile? picked;
    try {
      if (isVideo) {
        picked = await picker.pickVideo(source: source);
      } else {
        picked = await picker.pickImage(source: source);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open the picker.')),
        );
      }
      return;
    }
    if (picked == null) return;

    // Reject oversized media at pick time with a friendly message BEFORE any
    // compression or upload attempt.
    if (rejectOversizedMedia(
      context,
      picked,
      maxBytes: isVideo
          ? MediaSizeLimits.chatMaxVideoBytes
          : MediaSizeLimits.chatMaxImageBytes,
      mediaLabel: isVideo ? 'video' : 'photo',
    )) {
      return;
    }

    final convId = widget.conversationId.isNotEmpty
        ? widget.conversationId
        : _chatRepository.getConversationId(currentUser.uid, widget.targetUid);

    setState(() => _isSending = true);
    final pendingId = 'pending_${DateTime.now().microsecondsSinceEpoch}';
    try {
      final rawName = picked.name.isNotEmpty
          ? picked.name
          : (isVideo ? 'video.mp4' : 'image.jpg');

      // 1. Compress media FIRST before displaying in chat or uploading.
      final CompressedMediaResult compressed;
      if (isVideo) {
        if (!kIsWeb && picked.path.isNotEmpty) {
          compressed = await _compressionService.compressVideoFile(
            File(picked.path),
            fileName: rawName,
            contentType: picked.mimeType ?? 'video/mp4',
            maxBytes: MediaSizeLimits.chatMaxVideoBytes,
          );
        } else {
          final rawBytes = await picked.readAsBytes();
          compressed = await _compressionService.compressVideoBytes(
            rawBytes,
            fileName: rawName,
            contentType: picked.mimeType ?? 'video/mp4',
            maxBytes: MediaSizeLimits.chatMaxVideoBytes,
          );
        }
      } else {
        final rawBytes = await picked.readAsBytes();
        compressed = await _compressionService.compressImageBytes(
          rawBytes,
          fileName: rawName,
          contentType: picked.mimeType ?? 'image/jpeg',
          maxBytes: MediaSizeLimits.chatMaxImageBytes,
        );
      }

      if (!mounted) return;
      final senderUsername =
          currentUser.email?.split('@').first ?? currentUser.uid;
      final senderDisplayName =
          currentUser.displayName ??
          currentUser.email?.split('@').first ??
          'User';

      // 2. Show the compressed media immediately on the chat screen.
      final optimisticMessage = MessageModel(
        id: pendingId,
        conversationId: convId,
        senderUid: currentUser.uid,
        senderUsername: senderUsername,
        senderDisplayName: senderDisplayName,
        senderPhotoUrl: currentUser.photoURL,
        content: '',
        type: isVideo ? MessageType.video : MessageType.image,
        fileName: compressed.fileName,
        fileSize: compressed.compressedSize,
        createdAt: DateTime.now(),
      );

      setState(() {
        _pendingMediaMessages.insert(
          0,
          _PendingMediaMessage(
            message: optimisticMessage,
            bytes: compressed.bytes,
          ),
        );
      });
      _scrollToBottom();

      // 3. Upload the already-compressed media to the cloud server.
      final recipientUid = await _resolveRecipientUid(convId);
      await _chatRepository.sendMessage(
        conversationId: convId,
        recipientUid: recipientUid,
        message: optimisticMessage.copyWithId(''),
        media: ChatMediaAttachment(
          bytes: compressed.bytes,
          fileName: compressed.fileName,
          contentType: compressed.contentType,
          alreadyCompressed: true,
        ),
      );
      if (!mounted) return;
      setState(() {
        _pendingMediaMessages.removeWhere((p) => p.message.id == pendingId);
      });
      _scrollToBottom();
    } on MediaSizeLimitException catch (e) {
      if (mounted) {
        setState(() {
          _pendingMediaMessages.removeWhere((p) => p.message.id == pendingId);
        });
      }
      _showSendError(e.message);
    } catch (_) {
      if (mounted) {
        setState(() {
          _pendingMediaMessages.removeWhere((p) => p.message.id == pendingId);
        });
      }
      _showSendError('Media could not be sent. Please try again.');
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _sendDocumentMessage() async {
    if (_isSending) return;
    final currentUser = ref.read(authRepositoryProvider).currentUser;
    if (currentUser == null) return;

    List<PlatformFile> picked = const [];
    try {
      picked = await FilePicker.pickFiles(type: FileType.any);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open file picker.')),
        );
      }
      return;
    }
    if (picked.isEmpty) return;
    final file = picked.first;

    // Reject oversized documents at pick time with a friendly message BEFORE
    // any compression or upload attempt.
    {
      final sizeError = MediaSizeGuard.check(
        file.lengthSync(),
        maxBytes: MediaSizeLimits.chatMaxDocumentBytes,
        mediaLabel: 'file',
      );
      if (sizeError != null) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(sizeError)));
        }
        return;
      }
    }

    final convId = widget.conversationId.isNotEmpty
        ? widget.conversationId
        : _chatRepository.getConversationId(currentUser.uid, widget.targetUid);

    setState(() => _isSending = true);
    final pendingId = 'pending_${DateTime.now().microsecondsSinceEpoch}';
    try {
      final rawBytes = await file.xFile.readAsBytes();
      if (rawBytes.isEmpty) {
        throw StateError('The selected document is empty.');
      }

      // 1. Compress document FIRST before displaying in chat or uploading.
      final compressed = await _compressionService.compressDocumentBytes(
        rawBytes,
        fileName: file.name,
        maxBytes: MediaSizeLimits.chatMaxDocumentBytes,
      );

      if (!mounted) return;
      final senderUsername =
          currentUser.email?.split('@').first ?? currentUser.uid;
      final senderDisplayName =
          currentUser.displayName ??
          currentUser.email?.split('@').first ??
          'User';

      // 2. Show the compressed document immediately on the chat screen.
      final optimisticMessage = MessageModel(
        id: pendingId,
        conversationId: convId,
        senderUid: currentUser.uid,
        senderUsername: senderUsername,
        senderDisplayName: senderDisplayName,
        senderPhotoUrl: currentUser.photoURL,
        content: '',
        type: MessageType.document,
        fileName: compressed.fileName,
        fileSize: compressed.compressedSize,
        createdAt: DateTime.now(),
      );

      setState(() {
        _pendingMediaMessages.insert(
          0,
          _PendingMediaMessage(
            message: optimisticMessage,
            bytes: compressed.bytes,
          ),
        );
      });
      _scrollToBottom();

      // 3. Upload the already-compressed document to the cloud server.
      final recipientUid = await _resolveRecipientUid(convId);
      await _chatRepository.sendMessage(
        conversationId: convId,
        recipientUid: recipientUid,
        message: optimisticMessage.copyWithId(''),
        media: ChatMediaAttachment(
          bytes: compressed.bytes,
          fileName: compressed.fileName,
          contentType: compressed.contentType,
          alreadyCompressed: true,
        ),
      );
      if (!mounted) return;
      setState(() {
        _pendingMediaMessages.removeWhere((p) => p.message.id == pendingId);
      });
      _scrollToBottom();
    } on MediaSizeLimitException catch (e) {
      if (mounted) {
        setState(() {
          _pendingMediaMessages.removeWhere((p) => p.message.id == pendingId);
        });
      }
      _showSendError(e.message);
    } catch (_) {
      if (mounted) {
        setState(() {
          _pendingMediaMessages.removeWhere((p) => p.message.id == pendingId);
        });
      }
      _showSendError('Document could not be sent. Please try again.');
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  void _showAttachSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: Theme.of(ctx).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Photo or GIF from gallery'),
                subtitle: const Text('Auto-compressed • Max 5 MB'),
                onTap: () {
                  Navigator.pop(ctx);
                  _sendMediaMessage(ImageSource.gallery, isVideo: false);
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Take photo'),
                subtitle: const Text('Auto-compressed • Max 5 MB'),
                onTap: () {
                  Navigator.pop(ctx);
                  _sendMediaMessage(ImageSource.camera, isVideo: false);
                },
              ),
              ListTile(
                leading: const Icon(Icons.videocam_outlined),
                title: const Text('Video from gallery'),
                subtitle: const Text('Auto-compressed • Max 80 MB'),
                onTap: () {
                  Navigator.pop(ctx);
                  _sendMediaMessage(ImageSource.gallery, isVideo: true);
                },
              ),
              ListTile(
                leading: const Icon(Icons.insert_drive_file_outlined),
                title: const Text('Document / File'),
                subtitle: const Text('Auto-compressed • Max 20 MB'),
                onTap: () {
                  Navigator.pop(ctx);
                  _sendDocumentMessage();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _sendVoiceMessage(
    String audioPath, {
    required int durationSeconds,
  }) async {
    if (_isSending) return;
    final currentUser = ref.read(authRepositoryProvider).currentUser;
    if (currentUser == null) return;

    final convId = widget.conversationId.isNotEmpty
        ? widget.conversationId
        : _chatRepository.getConversationId(currentUser.uid, widget.targetUid);
    const fileName = kIsWeb ? 'voice_message.wav' : 'voice_message.m4a';

    setState(() => _isSending = true);
    try {
      final recipientUid = await _resolveRecipientUid(convId);
      // On web the record plugin returns a blob: URL from stop(); XFile cannot
      // read those, so fetch the bytes over HTTP instead.
      final Uint8List bytes;
      if (kIsWeb || audioPath.startsWith('blob:')) {
        try {
          bytes = await voice_reader.readRecordingBytes(audioPath);
        } catch (e) {
          debugPrint('Failed to read recorded blob ($audioPath): $e');
          throw StateError('Could not read the recorded audio: $e');
        }
      } else {
        bytes = await XFile(audioPath).readAsBytes();
      }
      if (bytes.isEmpty) {
        throw StateError('The voice recording is empty.');
      }
      final message = MessageModel(
        id: '',
        conversationId: convId,
        senderUid: currentUser.uid,
        senderUsername: currentUser.email?.split('@').first ?? currentUser.uid,
        senderDisplayName:
            currentUser.displayName ??
            currentUser.email?.split('@').first ??
            'User',
        senderPhotoUrl: currentUser.photoURL,
        content: '',
        type: MessageType.audio,
        fileName: fileName,
        fileSize: bytes.length,
        createdAt: DateTime.now(),
      );

      await _chatRepository.sendMessage(
        conversationId: convId,
        recipientUid: recipientUid,
        message: message,
        expiresAt: _expiryForMessage(isVoiceNote: true),
        voiceNoteDurationSeconds: durationSeconds,
        media: ChatMediaAttachment(
          bytes: bytes,
          fileName: fileName,
          contentType: kIsWeb ? 'audio/wav' : 'audio/mp4',
        ),
      );
      if (mounted) _scrollToBottom();
    } catch (error) {
      debugPrint('Failed to send voice message: $error');
      _showSendError(
        'Voice message could not be sent ($error). Please try again.',
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _startRecording() async {
    if (_isSending || _isRecording) return;
    try {
      final recorder = ref.read(audioRecorderProvider);
      await recorder.startRecording();
      if (mounted) {
        setState(() {
          _isRecording = true;
          _recordingStartedAt = DateTime.now();
        });
      }

      // Auto-stop after 60 seconds.
      await Future.delayed(const Duration(seconds: 60));
      if (mounted) {
        await _stopRecording();
      }
    } catch (e) {
      debugPrint('Failed to start voice recording: $e');
      if (mounted) {
        setState(() => _isRecording = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Microphone permission required')),
        );
      }
    }
  }

  Future<void> _stopRecording() async {
    if (!_isRecording || _isSending) return;

    try {
      final recorder = ref.read(audioRecorderProvider);
      final path = await recorder.stopRecording();
      final durationSeconds = DateTime.now()
          .difference(_recordingStartedAt ?? DateTime.now())
          .inSeconds
          .clamp(1, 60)
          .toInt();
      if (!mounted) return;
      setState(() {
        _isRecording = false;
        _recordingStartedAt = null;
      });

      if (path != null) {
        await _sendVoiceMessage(path, durationSeconds: durationSeconds);
      }
    } catch (e) {
      debugPrint('Failed to stop voice recording: $e');
      if (mounted) {
        setState(() => _isRecording = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error recording voice message')),
        );
      }
    }
  }

  String _pinPreview(MessageModel msg) {
    final trimmed = msg.content.trim();
    if (trimmed.isNotEmpty) return trimmed;
    return switch (msg.type) {
      MessageType.image => '📷 Photo',
      MessageType.video => '🎬 Video',
      MessageType.audio => '🎤 Voice message',
      MessageType.document => '📎 Attachment',
      MessageType.location => '📍 Location',
      MessageType.text => 'Message',
    };
  }

  bool _pinnedMapsEqual(Map<String, String> a, Map<String, String> b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
  }

  void _togglePin(MessageModel msg) {
    final willPin = !_pinnedMessages.containsKey(msg.id);
    final preview = _pinPreview(msg);
    setState(() {
      if (willPin) {
        _pinnedMessages[msg.id] = preview;
      } else {
        _pinnedMessages.remove(msg.id);
      }
    });
    _pendingPinIds.add(msg.id);
    unawaited(_applyPin(msg.id, willPin, preview));
  }

  Future<void> _applyPin(
    String messageId,
    bool willPin,
    String preview,
  ) async {
    try {
      await _chatRepository.setMessagePinned(
        conversationId: widget.conversationId,
        messageId: messageId,
        isPinned: willPin,
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          if (willPin) {
            _pinnedMessages.remove(messageId);
          } else {
            _pinnedMessages[messageId] = preview;
          }
        });
        _showSendError('Could not update the pinned message.');
      }
    } finally {
      _pendingPinIds.remove(messageId);
    }
  }

  void _showMessageActions(MessageModel msg, bool isMe) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final currentUser = ref.read(authRepositoryProvider).currentUser;
    if (currentUser == null) return;

    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // React
            ListTile(
              leading: const Icon(Icons.emoji_emotions_outlined),
              title: const Text('React'),
              onTap: () {
                Navigator.pop(context);
                _showReactionPicker(msg, currentUser.uid);
              },
            ),
            // Reply
            ListTile(
              leading: const Icon(Icons.reply_outlined),
              title: const Text('Reply'),
              onTap: () {
                Navigator.pop(context);
                _replyToMessage(msg);
              },
            ),
            // Copy
            ListTile(
              leading: const Icon(Icons.content_copy_outlined),
              title: const Text('Copy'),
              onTap: () {
                Navigator.pop(context);
                Clipboard.setData(ClipboardData(text: msg.content));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Message copied to clipboard')),
                );
              },
            ),
            // Pin / Unpin
            ListTile(
              leading: Icon(
                _pinnedMessages.containsKey(msg.id)
                    ? Icons.push_pin_rounded
                    : Icons.push_pin_outlined,
              ),
              title: Text(
                _pinnedMessages.containsKey(msg.id)
                    ? 'Unpin message'
                    : 'Pin message',
              ),
              onTap: () {
                Navigator.pop(context);
                _togglePin(msg);
              },
            ),
            // Edit (only for own messages)
            if (isMe) ...[
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Edit'),
                onTap: () {
                  Navigator.pop(context);
                  _editMessage(msg);
                },
              ),
            ],
            // Delete (only for own messages)
            if (isMe) ...[
              ListTile(
                leading: Icon(Icons.delete_outline_rounded, color: cs.error),
                title: Text(
                  'Delete',
                  style: theme.textTheme.bodyLarge?.copyWith(color: cs.error),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _showDeleteDialog(msg);
                },
              ),
            ],
            // Forward
            ListTile(
              leading: const Icon(Icons.forward_outlined),
              title: const Text('Forward'),
              onTap: () {
                Navigator.pop(context);
                unawaited(_showForwardSheet(msg));
              },
            ),
            ListTile(
              leading: const Icon(Icons.cancel_rounded),
              title: const Text('Cancel'),
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showForwardSheet(MessageModel msg) async {
    final currentUser = ref.read(authRepositoryProvider).currentUser;
    if (currentUser == null) return;

    final forwardedContent = msg.type == MessageType.text
        ? msg.content
        : [
            if (msg.content.trim().isNotEmpty) msg.content.trim(),
            if (msg.mediaUrl != null && msg.mediaUrl!.isNotEmpty) msg.mediaUrl!,
          ].join('\n');
    if (forwardedContent.trim().isEmpty) return;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetCtx) {
        final sheetHeight = (MediaQuery.sizeOf(sheetCtx).height * 0.55).clamp(
          280.0,
          420.0,
        );
        return SizedBox(
          height: sheetHeight,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text(
                  'Forward message to',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                child: FutureBuilder<List<Map<String, dynamic>>>(
                  future: _chatRepository.getUsersForForward(currentUser.uid),
                  builder: (context, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snap.hasError) {
                      return const Center(child: Text('Error loading users'));
                    }
                    final users = snap.data ?? [];
                    if (users.isEmpty) {
                      return const Center(child: Text('No users available'));
                    }
                    return ListView.builder(
                      itemCount: users.length,
                      itemBuilder: (context, index) {
                        final data = users[index];
                        final name = (data['displayName'] as String?)?.trim();
                        final username = (data['username'] as String?)?.trim();
                        final label = (name != null && name.isNotEmpty)
                            ? name
                            : (username != null && username.isNotEmpty
                                  ? username
                                  : 'User');
                        final photoUrl = data['photoUrl'] as String?;

                        return ListTile(
                          leading: AvatarWidget(
                            photoUrl: photoUrl,
                            name: label,
                            radius: 20,
                          ),
                          title: Text(label),
                          subtitle: username != null && username.isNotEmpty
                              ? Text('@$username')
                              : null,
                          trailing: const Icon(Icons.send_rounded, size: 18),
                          onTap: () async {
                            Navigator.pop(sheetCtx);
                            final chatRepo = ref.read(chatRepositoryProvider);
                            final targetUid = data['id'] as String;
                            final convId = await chatRepo
                                .ensureDirectConversation(
                                  firstUid: currentUser.uid,
                                  secondUid: targetUid,
                                );
                            await chatRepo.sendMessage(
                              conversationId: convId,
                              recipientUid: targetUid,
                              message: MessageModel(
                                id: '',
                                conversationId: convId,
                                senderUid: currentUser.uid,
                                senderUsername:
                                    currentUser.email?.split('@').first ??
                                    'user',
                                senderDisplayName:
                                    currentUser.displayName ?? 'Postgram User',
                                senderPhotoUrl: currentUser.photoURL,
                                content: forwardedContent,
                                createdAt: DateTime.now(),
                              ),
                            );
                            if (!mounted) return;
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              SnackBar(content: Text('Forwarded to $label')),
                            );
                          },
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _editMessage(MessageModel msg) {
    if (msg.isDeleted) return;
    setState(() {
      _editingMessage = msg;
      _replyToMessageId = null;
      _replyToText = null;
    });
    _messageController.text = msg.content;
    _messageController.selection = TextSelection.fromPosition(
      TextPosition(offset: _messageController.text.length),
    );
    FocusScope.of(context).requestFocus(_focusNode);
  }

  void _showReactionPicker(MessageModel msg, String uid) {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(DesignTokens.space4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'React to message',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: DesignTokens.space3),
              Wrap(
                spacing: DesignTokens.space2,
                runSpacing: DesignTokens.space2,
                children: [
                  _buildReactionButton('❤️', msg, uid),
                  _buildReactionButton('👍', msg, uid),
                  _buildReactionButton('👎', msg, uid),
                  _buildReactionButton('😂', msg, uid),
                  _buildReactionButton('😢', msg, uid),
                  _buildReactionButton('🎉', msg, uid),
                ],
              ),
              const SizedBox(height: DesignTokens.space4),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReactionButton(String emoji, MessageModel msg, String uid) {
    final currentReaction = msg.reactions[uid];
    final isSelected = currentReaction == emoji;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return GestureDetector(
      onTap: () async {
        await _chatRepository.addReaction(
          conversationId: msg.conversationId,
          messageId: msg.id,
          uid: uid,
          emoji: isSelected ? '' : emoji,
        );
        if (mounted) {
          Navigator.pop(context);
        }
      },
      child: Container(
        padding: const EdgeInsets.all(DesignTokens.space2),
        decoration: BoxDecoration(
          color: isSelected
              ? cs.primary.withValues(alpha: 0.15)
              : cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
        ),
        child: Text(emoji, style: theme.textTheme.headlineSmall),
      ),
    );
  }

  void _replyToMessage(MessageModel msg) {
    _replyToMessageId = msg.id;
    _replyToText = msg.isDeleted ? 'Deleted message' : msg.content;
    FocusScope.of(context).requestFocus(_focusNode);
    setState(() {});
  }

  void _showDeleteDialog(MessageModel msg) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Message'),
        content: const Text(
          'Delete this message? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final currentUser = ref.read(authRepositoryProvider).currentUser;
              if (currentUser == null) return;

              await _chatRepository.deleteMessage(
                conversationId: msg.conversationId,
                messageId: msg.id,
                deleteForEveryone: true,
                senderUid: msg.senderUid,
                currentUid: currentUser.uid,
              );
            },
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(MessageModel msg, bool isMe) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    // Read receipt for MY messages = has the recipient (resolved peer) read it.
    // (The sender's own uid is always present in readByUids, so checking it
    // would make every sent message render as "Read".)
    final isRead = _peerUid.isNotEmpty && msg.readByUids.contains(_peerUid);

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: isMe
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          // Sender info for group chats (optional)
          if (!isMe && widget.conversationId.contains('_')) ...[
            Padding(
              padding: const EdgeInsets.only(
                left: DesignTokens.space2,
                bottom: DesignTokens.space1,
              ),
              child: Text(
                msg.senderDisplayName,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],

          // Message content
          Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.symmetric(
              horizontal: DesignTokens.space3,
              vertical: DesignTokens.space2,
            ),
            constraints: const BoxConstraints(maxWidth: 280),
            decoration: BoxDecoration(
              color: isMe ? cs.primary : cs.surfaceContainerHighest,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(DesignTokens.radiusMd),
                topRight: const Radius.circular(DesignTokens.radiusMd),
                bottomLeft: isMe
                    ? const Radius.circular(DesignTokens.radiusMd)
                    : const Radius.circular(DesignTokens.radiusSm),
                bottomRight: isMe
                    ? const Radius.circular(DesignTokens.radiusSm)
                    : const Radius.circular(DesignTokens.radiusMd),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Reply preview
                if (msg.replyToText != null && msg.replyToText!.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(DesignTokens.space2),
                    margin: const EdgeInsets.only(bottom: DesignTokens.space2),
                    decoration: BoxDecoration(
                      color: isMe
                          ? context.palette.onBrand.withValues(alpha: 0.12)
                          : cs.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(
                        DesignTokens.radiusSm,
                      ),
                      border: Border.all(
                        color: isMe
                            ? context.palette.onBrand.withValues(alpha: 0.24)
                            : cs.outlineVariant,
                      ),
                    ),
                    child: Text(
                      msg.replyToText!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: isMe
                            ? context.palette.onBrand.withValues(alpha: 0.7)
                            : cs.onSurfaceVariant,
                        fontStyle: FontStyle.italic,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: DesignTokens.space1),
                ],

                if (msg.storyId != null) ...[
                  InkWell(
                    borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                    onTap: () => context.push(
                      '/stories?storyId=${Uri.encodeComponent(msg.storyId!)}',
                    ),
                    child: Container(
                      width: 220,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: isMe
                            ? context.palette.onBrand.withValues(alpha: 0.12)
                            : cs.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(
                          DesignTokens.radiusSm,
                        ),
                        border: Border.all(
                          color: isMe
                              ? context.palette.onBrand.withValues(alpha: 0.24)
                              : cs.outlineVariant,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (msg.storyMediaType == 'image' &&
                              msg.storyMediaUrl?.isNotEmpty == true)
                            Image.network(
                              msg.storyMediaUrl!,
                              width: 220,
                              height: 128,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const SizedBox(
                                width: 220,
                                height: 128,
                                child: Icon(Icons.broken_image_outlined),
                              ),
                            )
                          else
                            SizedBox(
                              width: 220,
                              height: 84,
                              child: Icon(
                                msg.storyMediaType == 'video'
                                    ? Icons.play_circle_outline_rounded
                                    : Icons.auto_awesome_outlined,
                                size: 36,
                                color: isMe
                                    ? context.palette.onBrand.withValues(
                                        alpha: 0.7,
                                      )
                                    : cs.primary,
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: DesignTokens.space2,
                              vertical: DesignTokens.space1,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.auto_awesome_rounded,
                                  size: 14,
                                  color: isMe
                                      ? context.palette.onBrand.withValues(
                                          alpha: 0.7,
                                        )
                                      : cs.primary,
                                ),
                                const SizedBox(width: DesignTokens.space1),
                                Expanded(
                                  child: Text(
                                    'Story from ${msg.storyAuthorName ?? 'Postgram user'}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: isMe
                                          ? context.palette.onBrand.withValues(
                                              alpha: 0.7,
                                            )
                                          : cs.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: DesignTokens.space2),
                ],

                // Pending local compressed media (shown immediately before upload finishes)
                if (msg.id.startsWith('pending_')) ...[
                  _buildPendingMediaPreview(msg, isMe, cs, theme),
                  const SizedBox(height: DesignTokens.space2),
                ]
                // Media (Image)
                else if (msg.mediaUrl != null &&
                    msg.type == MessageType.image) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
                    child: Image.network(
                      msg.mediaUrl!,
                      width: 220,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        width: 220,
                        height: 150,
                        color: cs.surfaceContainerHighest,
                        child: Icon(
                          Icons.broken_image_outlined,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return SizedBox(
                          width: 220,
                          height: 150,
                          child: Center(
                            child: CircularProgressIndicator(
                              value: loadingProgress.expectedTotalBytes != null
                                  ? loadingProgress.cumulativeBytesLoaded /
                                        loadingProgress.expectedTotalBytes!
                                  : null,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: DesignTokens.space2),
                ]
                // Media (Video)
                else if (msg.mediaUrl != null &&
                    msg.type == MessageType.video) ...[
                  _buildVideoBubble(msg, isMe, cs, theme),
                  const SizedBox(height: DesignTokens.space2),
                ]
                // Media (Document / File)
                else if (msg.mediaUrl != null &&
                    msg.type == MessageType.document) ...[
                  _buildDocumentBubble(msg, isMe, cs, theme),
                  const SizedBox(height: DesignTokens.space2),
                ],

                // Voice message
                if (msg.type == MessageType.audio && msg.mediaUrl != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: DesignTokens.space2,
                      vertical: DesignTokens.space2,
                    ),
                    decoration: BoxDecoration(
                      color: isMe
                          ? context.palette.onBrand.withValues(alpha: 0.12)
                          : cs.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(
                        DesignTokens.radiusSm,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        StreamBuilder<PlayerState>(
                          stream: _audioPlayer.playerStateStream,
                          initialData: _audioPlayer.playerState,
                          builder: (context, snapshot) {
                            final playerState = snapshot.data;
                            final isActive = _activeAudioMessageId == msg.id;
                            final isLoading =
                                isActive &&
                                (playerState?.processingState ==
                                        ProcessingState.loading ||
                                    playerState?.processingState ==
                                        ProcessingState.buffering);
                            final isPlaying =
                                isActive && (playerState?.playing ?? false);

                            return IconButton(
                              tooltip: isPlaying ? 'Pause audio' : 'Play audio',
                              icon: isLoading
                                  ? SizedBox.square(
                                      dimension: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: isMe
                                            ? context.palette.onBrand
                                            : cs.primary,
                                      ),
                                    )
                                  : Icon(
                                      isPlaying
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                      color: isMe
                                          ? context.palette.onBrand
                                          : cs.onSurface,
                                    ),
                              onPressed: isLoading
                                  ? null
                                  : () => _toggleAudioMessage(msg),
                            );
                          },
                        ),
                        const SizedBox(width: DesignTokens.space2),
                        Text(
                          'Voice Message',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: isMe
                                ? context.palette.onBrand.withValues(alpha: 0.7)
                                : cs.onSurfaceVariant,
                          ),
                        ),
                        if (msg.voiceNoteDurationSeconds != null &&
                            msg.voiceNoteDurationSeconds! > 0) ...[
                          const SizedBox(width: DesignTokens.space1),
                          Text(
                            '${(msg.voiceNoteDurationSeconds! ~/ 60).toString().padLeft(2, '0')}:${(msg.voiceNoteDurationSeconds! % 60).toString().padLeft(2, '0')}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: isMe
                                  ? context.palette.onBrand.withValues(
                                      alpha: 0.7,
                                    )
                                  : cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                        const SizedBox(width: DesignTokens.space2),
                        if (msg.fileSize != null)
                          Text(
                            '${(msg.fileSize! / 1024 / 1024).toStringAsFixed(1)} MB',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: isMe
                                  ? context.palette.onBrand.withValues(
                                      alpha: 0.7,
                                    )
                                  : cs.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: DesignTokens.space2),
                ],

                // Content
                if (msg.content.isNotEmpty || msg.isDeleted)
                  SelectableText(
                    msg.isDeleted ? 'This message was deleted' : msg.content,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: isMe ? context.palette.onBrand : cs.onSurface,
                      decoration: msg.isEdited && !msg.isDeleted
                          ? TextDecoration.none
                          : null,
                    ),
                  ),
                const SizedBox(height: DesignTokens.space1),

                // Message metadata row
                Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      timeago.format(msg.createdAt, locale: 'en_short'),
                      style: TextStyle(
                        fontSize: DesignTokens.fontMicro,
                        color: isMe
                            ? context.palette.onBrand.withValues(alpha: 0.7)
                            : cs.onSurfaceVariant,
                      ),
                    ),
                    if (isMe) ...[
                      const SizedBox(width: 4),
                      Icon(
                        isRead ? Icons.done_all_rounded : Icons.done_rounded,
                        size: 14,
                        color: isRead
                            ? context.palette.onBrand.withValues(alpha: 0.7)
                            : context.palette.onBrand.withValues(alpha: 0.7),
                      ),
                    ],
                    if (msg.isEdited && !msg.isDeleted) ...[
                      const SizedBox(width: 4),
                      Icon(
                        Icons.edit_outlined,
                        size: 14,
                        color: isMe
                            ? context.palette.onBrand.withValues(alpha: 0.7)
                            : cs.onSurfaceVariant,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          // Reactions row
          if (msg.reactions.isNotEmpty && !msg.isDeleted) ...[
            const SizedBox(height: 2),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: isMe
                    ? cs.primary.withValues(alpha: 0.2)
                    : cs.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(DesignTokens.radiusFull),
              ),
              child: Wrap(
                spacing: 4,
                children: msg.reactions.entries.map((entry) {
                  final emoji = entry.value;
                  final count = msg.reactions.values
                      .where((e) => e == emoji)
                      .length;
                  return Text(
                    '$emoji${count > 1 ? count : ''}',
                    style: theme.textTheme.bodySmall,
                  );
                }).toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final currentUser = ref.watch(authRepositoryProvider).currentUser;

    final convId = widget.conversationId.isNotEmpty
        ? widget.conversationId
        : currentUser != null
        ? _chatRepository.getConversationId(currentUser.uid, widget.targetUid)
        : '';

    return GestureDetector(
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: Row(
            children: [
              _peerUid.isEmpty
                  ? const SizedBox.shrink()
                  : Expanded(
                    child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                      stream: _chatRepository.streamUser(_peerUid),
                      builder: (context, snap) {
                        final userData = snap.data?.data();
                        final isOnline = isUserOnline(userData);
                        String nonEmpty(String? value) => value?.trim() ?? '';
                        final liveName = nonEmpty(
                          userData?['displayName'] as String?,
                        );
                        final liveUsername = nonEmpty(
                          userData?['username'] as String?,
                        );
                        final passedName = nonEmpty(widget.targetName);
                        final displayName = liveName.isNotEmpty
                            ? liveName
                            : liveUsername.isNotEmpty
                            ? liveUsername
                            : passedName.isNotEmpty
                            ? passedName
                            : 'Chat';
                        final livePhoto = nonEmpty(userData?['photoUrl'] as String?);
                        final passedPhoto = nonEmpty(widget.targetPhotoUrl);
                        final photoUrl = livePhoto.isNotEmpty
                            ? livePhoto
                            : passedPhoto.isNotEmpty
                            ? passedPhoto
                            : null;
                        return Row(
                          children: [
                            AvatarWidget(
                              photoUrl: photoUrl,
                              name: displayName,
                              radius: 18,
                              isOnline: isOnline,
                            ),
                            const SizedBox(width: DesignTokens.space2),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    displayName,
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    _otherTyping
                                        ? 'typing…'
                                        : _disappearingSeconds > 0
                                        ? 'Messages disappear after ${DisappearingMessageTimer.fromSeconds(_disappearingSeconds).displayName}'
                                        : isOnline
                                        ? 'Online'
                                        : 'Last seen',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: _otherTyping
                                          ? cs.primary
                                          : _disappearingSeconds > 0
                                          ? cs.primary
                                          : isOnline
                                          ? context.palette.positive
                                          : cs.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                         );
                       },
                     ),
                  ),
            ],
          ),
          actions: [
            IconButton(
              icon: Icon(
                _searchActive ? Icons.close_rounded : Icons.search_rounded,
              ),
              onPressed: () {
                setState(() {
                  _searchActive = !_searchActive;
                  if (!_searchActive) {
                    _searchController.clear();
                    _searchQuery = '';
                  }
                });
              },
              tooltip: 'Search in conversation',
            ),
            IconButton(
              icon: Icon(
                _disappearingSeconds > 0
                    ? Icons.timer_rounded
                    : Icons.timer_outlined,
                color: _disappearingSeconds > 0 ? cs.primary : null,
              ),
              onPressed: _showDisappearingTimerSheet,
              tooltip: 'Disappearing messages',
            ),
            IconButton(
              icon: const Icon(Icons.call_outlined),
              onPressed: () => _startCall(isVideo: false),
              tooltip: 'Voice Call',
            ),
            IconButton(
              icon: const Icon(Icons.videocam_outlined),
              onPressed: () => _startCall(isVideo: true),
              tooltip: 'Video Call',
            ),
          ],
        ),
        body: Column(
          children: [
            // In-conversation search bar
            if (_searchActive)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: DesignTokens.space3,
                  vertical: DesignTokens.space2,
                ),
                child: TextField(
                  controller: _searchController,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search in this conversation',
                    prefixIcon: const Icon(Icons.search_rounded),
                    isDense: true,
                    filled: true,
                    fillColor: cs.surfaceContainerHighest,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        DesignTokens.radiusLg,
                      ),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onChanged: (value) =>
                      setState(() => _searchQuery = value.trim().toLowerCase()),
                ),
              ),

            // Pinned messages bar
            if (_pinnedMessages.isNotEmpty)
              Container(
                width: double.infinity,
                color: cs.surfaceContainerHighest,
                padding: const EdgeInsets.symmetric(
                  horizontal: DesignTokens.space3,
                  vertical: DesignTokens.space1,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.push_pin_rounded,
                          size: 16,
                          color: cs.primary,
                        ),
                        const SizedBox(width: DesignTokens.space2),
                        Text(
                          'Pinned messages',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: cs.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    for (final entry in _pinnedMessages.entries)
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              entry.value,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.close_rounded, size: 16),
                            tooltip: 'Unpin',
                            onPressed: () =>
                                setState(() => _pinnedMessages.remove(entry.key)),
                          ),
                        ],
                      ),
                  ],
                ),
              ),

            // Messages list
            Expanded(
              child: StreamBuilder<List<MessageModel>>(
                stream: _chatRepository.streamMessages(convId),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return Center(
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(cs.primary),
                      ),
                    );
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Text(
                        'Error loading messages',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    );
                  }
                  final allMessages = snapshot.data ?? [];
                  for (final message in allMessages) {
                    if (message.expiresAt != null &&
                        !message.expiresAt!.isAfter(DateTime.now())) {
                      _expireMessage(message);
                    }
                  }
                  final streamMessages = allMessages
                      .where(
                        (message) =>
                            message.expiresAt == null ||
                            message.expiresAt!.isAfter(DateTime.now()),
                      )
                      .toList();
                  final messages = <MessageModel>[
                    ..._pendingMediaMessages.map((p) => p.message),
                    ...streamMessages,
                  ];

                  // Reconcile pinned set from the server, protecting any
                  // in-flight optimistic toggle from being reverted.
                  final pinnedFromServer = <String, String>{
                    for (final m in messages)
                      if (m.isPinned) m.id: _pinPreview(m),
                  };
                  final desiredPinned = Map<String, String>.from(
                    pinnedFromServer,
                  );
                  for (final id in _pendingPinIds) {
                    if (_pinnedMessages.containsKey(id)) {
                      desiredPinned[id] = _pinnedMessages[id]!;
                    } else {
                      desiredPinned.remove(id);
                    }
                  }
                  if (!_pinnedMapsEqual(desiredPinned, _pinnedMessages)) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) {
                        setState(() {
                          _pinnedMessages
                            ..clear()
                            ..addAll(desiredPinned);
                        });
                      }
                    });
                  }

                  final visible = _searchQuery.isEmpty
                      ? messages
                      : messages
                            .where(
                              (m) => m.content
                                  .toLowerCase()
                                  .contains(_searchQuery),
                            )
                            .toList();

                  if (_searchQuery.isNotEmpty && visible.isEmpty) {
                    return Center(
                      child: Text(
                        'No messages match "${_searchController.text.trim()}"',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    );
                  }

                  if (messages.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.message_outlined,
                            size: 64,
                            color: cs.onSurfaceVariant,
                          ),
                          const SizedBox(height: DesignTokens.space4),
                          Text(
                            'Start a conversation',
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: DesignTokens.space2),
                          Text(
                            'Send a message to ${widget.targetName}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: cs.onSurfaceVariant.withValues(alpha: 0.7),
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView.builder(
                    controller: _scrollController,
                    reverse: true,
                    padding: EdgeInsets.only(
                      top: DesignTokens.space3,
                      bottom:
                          MediaQuery.of(context).viewInsets.bottom +
                          DesignTokens.space5,
                    ),
                    itemCount: visible.length,
                    itemBuilder: (context, index) {
                      final msg = visible[index];
                      final isMe = msg.senderUid == currentUser?.uid;
                      return GestureDetector(
                        onLongPress: () => _showMessageActions(msg, isMe),
                        child: _buildMessageBubble(msg, isMe),
                      );
                    },
                  );
                },
              ),
            ),

            // Edit indicator
            if (_editingMessage != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: DesignTokens.space3,
                  vertical: DesignTokens.space2,
                ),
                color: cs.primaryContainer.withValues(alpha: 0.35),
                child: Row(
                  children: [
                    Icon(Icons.edit_rounded, size: 16, color: cs.primary),
                    const SizedBox(width: DesignTokens.space2),
                    Expanded(
                      child: Text(
                        'Editing: ${_editingMessage!.content}',
                        style: theme.textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        _messageController.clear();
                        setState(() => _editingMessage = null);
                      },
                    ),
                  ],
                ),
              ),
            ],

            // Reply indicator
            if (_replyToMessageId != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: DesignTokens.space3,
                  vertical: DesignTokens.space2,
                ),
                color: cs.surfaceContainerHighest,
                child: Row(
                  children: [
                    Container(
                      width: 3,
                      height: 24,
                      decoration: BoxDecoration(
                        color: cs.primary,
                        borderRadius: BorderRadius.circular(
                          DesignTokens.radiusFull,
                        ),
                      ),
                    ),
                    const SizedBox(width: DesignTokens.space2),
                    Expanded(
                      child: Text(
                        'Replying to: ${_replyToText ?? "message"}',
                        style: theme.textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        _replyToMessageId = null;
                        _replyToText = null;
                        setState(() {});
                      },
                    ),
                  ],
                ),
              ),
            ],

            // Input area
            Container(
              color: cs.surface,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: DesignTokens.space3,
                    vertical: DesignTokens.space2,
                  ),
                  child: Row(
                    children: [
                      // Attachment button
                      IconButton(
                        icon: const Icon(Icons.attach_file_rounded),
                        onPressed: _isSending ? null : _showAttachSheet,
                      ),
                      // Camera button
                      IconButton(
                        icon: const Icon(Icons.camera_alt_rounded),
                        onPressed: _isSending
                            ? null
                            : () => _sendMediaMessage(
                                ImageSource.camera,
                                isVideo: false,
                              ),
                      ),
                      // Message input
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: cs.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(
                              DesignTokens.radiusLg,
                            ),
                          ),
                          child: TextField(
                            controller: _messageController,
                            focusNode: _focusNode,
                            decoration: const InputDecoration(
                              hintText: 'Type a message...',
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: DesignTokens.space4,
                                vertical: DesignTokens.space3,
                              ),
                              isDense: true,
                            ),
                            maxLines: 5,
                            minLines: 1,
                            onSubmitted: _isSending
                                ? null
                                : (_) => _sendMessage(),
                          ),
                        ),
                      ),
                      const SizedBox(width: DesignTokens.space2),

                      // Voice message / Send button
                      if (_isRecording) ...[
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: cs.error,
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            icon: Icon(
                              Icons.stop_rounded,
                              color: cs.onError,
                              size: 20,
                            ),
                            tooltip: 'Stop recording',
                            onPressed: _isSending ? null : _stopRecording,
                          ),
                        ),
                      ] else if (_isSending) ...[
                        const SizedBox(
                          width: 48,
                          height: 48,
                          child: Padding(
                            padding: EdgeInsets.all(14),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      ] else if (_hasMessageText) ...[
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: cs.primary,
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            icon: Icon(
                              Icons.send_rounded,
                              color: cs.onPrimary,
                              size: 20,
                            ),
                            onPressed: _sendMessage,
                          ),
                        ),
                      ] else ...[
                        IconButton(
                          icon: const Icon(Icons.mic_none_rounded),
                          onPressed: _startRecording,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPendingMediaPreview(
    MessageModel msg,
    bool isMe,
    ColorScheme cs,
    ThemeData theme,
  ) {
    final pending = _pendingMediaMessages
        .cast<_PendingMediaMessage?>()
        .firstWhere((p) => p?.message.id == msg.id, orElse: () => null);
    if (pending == null) return const SizedBox.shrink();

    if (msg.type == MessageType.image) {
      return Stack(
        alignment: Alignment.center,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
            child: Image.memory(pending.bytes, width: 220, fit: BoxFit.cover),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black54,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  MediaSizeLimits.formatBytes(pending.bytes.length),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return Container(
      width: 220,
      padding: const EdgeInsets.all(DesignTokens.space3),
      decoration: BoxDecoration(
        color: isMe
            ? context.palette.onBrand.withValues(alpha: 0.14)
            : cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
      ),
      child: Row(
        children: [
          Icon(
            msg.type == MessageType.video
                ? Icons.videocam_rounded
                : Icons.insert_drive_file_rounded,
            color: isMe ? context.palette.onBrand : cs.primary,
          ),
          const SizedBox(width: DesignTokens.space2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  msg.fileName ?? 'Attachment',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: isMe ? context.palette.onBrand : cs.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'Uploading • ${MediaSizeLimits.formatBytes(pending.bytes.length)}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: isMe
                        ? context.palette.onBrand.withValues(alpha: 0.75)
                        : cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: isMe ? context.palette.onBrand : cs.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVideoBubble(
    MessageModel msg,
    bool isMe,
    ColorScheme cs,
    ThemeData theme,
  ) {
    final thumbUrl = MediaStorageService.videoThumbnailUrl(msg.mediaUrl!);
    return InkWell(
      onTap: () => _openMediaUrl(msg.mediaUrl!),
      borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
      child: Stack(
        alignment: Alignment.center,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
            child: thumbUrl != null
                ? Image.network(
                    thumbUrl,
                    width: 220,
                    height: 150,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _videoPlaceholder(cs),
                  )
                : _videoPlaceholder(cs),
          ),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: const BoxDecoration(
              color: Colors.black54,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.play_arrow_rounded,
              color: Colors.white,
              size: 28,
            ),
          ),
          if (msg.fileSize != null)
            Positioned(
              right: 8,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  MediaSizeLimits.formatBytes(msg.fileSize!),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.white,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _videoPlaceholder(ColorScheme cs) {
    return Container(
      width: 220,
      height: 150,
      color: cs.surfaceContainerHighest,
      child: Icon(Icons.videocam_rounded, size: 40, color: cs.onSurfaceVariant),
    );
  }

  Widget _buildDocumentBubble(
    MessageModel msg,
    bool isMe,
    ColorScheme cs,
    ThemeData theme,
  ) {
    return InkWell(
      onTap: () => _openMediaUrl(msg.mediaUrl!),
      borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
      child: Container(
        width: 220,
        padding: const EdgeInsets.all(DesignTokens.space3),
        decoration: BoxDecoration(
          color: isMe
              ? context.palette.onBrand.withValues(alpha: 0.12)
              : cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(DesignTokens.radiusSm),
        ),
        child: Row(
          children: [
            Icon(
              Icons.insert_drive_file_rounded,
              color: isMe ? context.palette.onBrand : cs.primary,
            ),
            const SizedBox(width: DesignTokens.space2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    msg.fileName ?? 'Document',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: isMe ? context.palette.onBrand : cs.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (msg.fileSize != null)
                    Text(
                      MediaSizeLimits.formatBytes(msg.fileSize!),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: isMe
                            ? context.palette.onBrand.withValues(alpha: 0.7)
                            : cs.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            Icon(
              Icons.open_in_new_rounded,
              size: 16,
              color: isMe
                  ? context.palette.onBrand.withValues(alpha: 0.7)
                  : cs.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openMediaUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}

class _PendingMediaMessage {
  final MessageModel message;
  final Uint8List bytes;

  const _PendingMediaMessage({required this.message, required this.bytes});
}
