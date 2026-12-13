import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/live/repositories/live_stream_repository.dart';
import 'package:postgram/features/live/widgets/live_tiktok_effects.dart';

/// TikTok-style live chat with emoji animations, gift effects, and responsive design
class TikTokLiveChat extends ConsumerStatefulWidget {
  final String streamId;
  final bool allowComments;
  final Function(String)? onCommentSent;
  final Function(String)? onEmojiSent;
  final Function(TikTokGiftOption)? onGiftSent;
  final List<LiveChatMessage> messages;
  final List<LiveGiftEvent> gifts;
  final int viewerCount;
  final int likesCount;

  const TikTokLiveChat({
    super.key,
    required this.streamId,
    this.allowComments = true,
    this.onCommentSent,
    this.onEmojiSent,
    this.onGiftSent,
    required this.messages,
    required this.gifts,
    required this.viewerCount,
    required this.likesCount,
  });

  @override
  ConsumerState<TikTokLiveChat> createState() => _TikTokLiveChatState();
}

class _TikTokLiveChatState extends ConsumerState<TikTokLiveChat> {
  final TextEditingController _commentController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<_ChatMessageData> _displayMessages = [];
  final List<_EmojiBurstData> _emojiBursts = [];
  final List<_GiftAnimationData> _giftAnimations = [];
  final Map<String, DateTime> _seenMessageIds = {};
  final Set<String> _seenGiftIds = {};
  final math.Random _random = math.Random();
  int _nextMessageId = 0;
  int _nextEmojiId = 0;
  int _nextGiftAnimId = 0;
  bool _showEmojiPicker = false;
  bool _showGiftPicker = false;
  Timer? _cleanupTimer;

  static const List<String> _quickEmojis = [
    '🔥',
    '👏',
    '😍',
    '😂',
    '😮',
    '💯',
    '❤️',
    '🎉',
    '👍',
    '🙌',
    '😭',
    '🤯',
    '💪',
    '🌟',
    '✨',
    '💕',
    '🎊',
    '🥰',
    '🤩',
    '😎',
  ];

  @override
  void initState() {
    super.initState();
    _processInitialMessages();
    _startCleanupTimer();
  }

  void _processInitialMessages() {
    _processMessages(widget.messages);
    _processGifts(widget.gifts);
  }

  void _processMessages(List<LiveChatMessage> messages) {
    // The full history is available in the chat sheet. Only inspect the live
    // five-second window here so older history does not animate or replay.
    final cutoff = DateTime.now().subtract(const Duration(seconds: 5));
    final recentMessages = messages
        .takeWhile((message) => !message.sentAt.isBefore(cutoff))
        .toList()
        .reversed;
    // Firestore returns newest first; replay in chronological order.
    for (final msg in recentMessages) {
      if (_seenMessageIds.containsKey(msg.id)) continue;
      _seenMessageIds[msg.id] = msg.sentAt;
      if (msg.kind == 'emoji') {
        _addEmojiBurst(msg.text, msg.username, msg.photoUrl);
      } else if (msg.kind == 'gift') {
        // Gift handled separately via gifts list
      } else {
        _addDisplayMessage(msg);
      }
    }
  }

  void _processGifts(List<LiveGiftEvent> gifts) {
    for (final gift in gifts.reversed) {
      if (!_seenGiftIds.add(gift.id)) continue;
      if (DateTime.now().difference(gift.sentAt) <=
          const Duration(seconds: 5)) {
        _addGiftAnimation(gift);
      }
    }
  }

  void _startCleanupTimer() {
    _cleanupTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted) return;
      final now = DateTime.now();
      _seenMessageIds.removeWhere(
        (_, seenAt) => now.difference(seenAt) > const Duration(seconds: 5),
      );
      if (_displayMessages.isEmpty &&
          _emojiBursts.isEmpty &&
          _giftAnimations.isEmpty) {
        return;
      }
      setState(() {
        _displayMessages.removeWhere(
          (message) =>
              now.difference(message.timestamp) > const Duration(seconds: 5),
        );
        // Keep emoji animation short and let gifts have a slightly longer run.
        _emojiBursts.removeWhere(
          (b) => now.difference(b.createdAt) > const Duration(seconds: 3),
        );
        // Remove old gift animations (older than 5 seconds)
        _giftAnimations.removeWhere(
          (g) => now.difference(g.createdAt) > const Duration(seconds: 5),
        );
        // Keep only last 100 messages
        if (_displayMessages.length > 100) {
          _displayMessages.removeRange(0, _displayMessages.length - 100);
        }
      });
    });
  }

  @override
  void didUpdateWidget(covariant TikTokLiveChat oldWidget) {
    super.didUpdateWidget(oldWidget);
    _processMessages(widget.messages);
    _processGifts(widget.gifts);
  }

  void _addDisplayMessage(LiveChatMessage msg) {
    if (!mounted) return;
    setState(() {
      _displayMessages.add(
        _ChatMessageData(
          id: _nextMessageId++,
          username: msg.username,
          text: msg.text,
          photoUrl: msg.photoUrl,
          timestamp: msg.sentAt,
          kind: msg.kind,
        ),
      );
    });
    _autoScroll();
  }

  void _addEmojiBurst(String emoji, String username, String? photoUrl) {
    if (!mounted) return;
    final emojiChar = emoji.trim();
    if (emojiChar.isEmpty) return;

    setState(() {
      _emojiBursts.add(
        _EmojiBurstData(
          id: _nextEmojiId++,
          emoji: emojiChar,
          username: username,
          photoUrl: photoUrl,
          left: 0.15 + _random.nextDouble() * 0.7,
          drift: -40 + _random.nextDouble() * 80,
          size: 28 + _random.nextDouble() * 24,
          createdAt: DateTime.now(),
        ),
      );
      if (_emojiBursts.length > 15) {
        _emojiBursts.removeRange(0, _emojiBursts.length - 15);
      }
    });
  }

  void _addGiftAnimation(LiveGiftEvent gift) {
    if (!mounted) return;
    final giftOption = tiktokGiftCatalog.firstWhere(
      (g) => g.emoji == gift.emoji,
      orElse: () => tiktokGiftCatalog.first,
    );

    setState(() {
      _giftAnimations.add(
        _GiftAnimationData(
          id: _nextGiftAnimId++,
          gift: gift,
          giftOption: giftOption,
          createdAt: DateTime.now(),
        ),
      );
      if (_giftAnimations.length > 5) {
        _giftAnimations.removeRange(0, _giftAnimations.length - 5);
      }
    });
  }

  void _autoScroll() {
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

  void _sendComment() {
    final text = _commentController.text.trim();
    if (text.isEmpty || !widget.allowComments) return;
    widget.onCommentSent?.call(text);
    _commentController.clear();
    FocusScope.of(context).unfocus();
  }

  Future<void> _openFullChat() async {
    final controller = TextEditingController();
    final palette = context.palette;
    final chatHistory = ref
        .read(liveStreamRepositoryProvider)
        .streamChat(widget.streamId);

    void sendComment() {
      final text = controller.text.trim();
      if (text.isEmpty || !widget.allowComments) return;
      widget.onCommentSent?.call(text);
      controller.clear();
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: palette.elevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * 0.72,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 10, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Live chat · ${widget.messages.length}',
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      icon: Icon(Icons.close, color: palette.textSecondary),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: palette.border),
              Expanded(
                child: StreamBuilder<List<LiveChatMessage>>(
                  stream: chatHistory,
                  initialData: widget.messages,
                  builder: (context, snapshot) {
                    final history = snapshot.data ?? widget.messages;
                    if (history.isEmpty) {
                      return Center(
                        child: Text(
                          'No comments yet',
                          style: TextStyle(color: palette.textSecondary),
                        ),
                      );
                    }
                    return ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.all(14),
                      itemCount: history.length,
                      itemBuilder: (context, index) {
                        final message = history[index];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CircleAvatar(
                                radius: 17,
                                backgroundImage: message.photoUrl == null
                                    ? null
                                    : NetworkImage(message.photoUrl!),
                                child: message.photoUrl == null
                                    ? const Icon(Icons.person, size: 17)
                                    : null,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      message.username,
                                      style: TextStyle(
                                        color: palette.textSecondary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      message.text,
                                      style: TextStyle(
                                        color: palette.textPrimary,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              if (widget.allowComments)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: controller,
                          onSubmitted: (_) => sendComment(),
                          style: TextStyle(color: palette.textPrimary),
                          decoration: InputDecoration(
                            hintText: 'Write a comment…',
                            filled: true,
                            fillColor: palette.surface,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(22),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: sendComment,
                        icon: const Icon(Icons.send_rounded),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    controller.dispose();
  }

  void _sendEmoji(String emoji) {
    widget.onEmojiSent?.call(emoji);
  }

  void _sendGift(TikTokGiftOption gift) {
    widget.onGiftSent?.call(gift);
    // Local preview animation
    _addGiftAnimation(
      LiveGiftEvent(
        id: 'local_${DateTime.now().millisecondsSinceEpoch}',
        userId: 'local',
        username: 'You',
        photoUrl: null,
        name: gift.name,
        emoji: gift.emoji,
        points: gift.points,
        sentAt: DateTime.now(),
      ),
    );
  }

  @override
  void dispose() {
    _commentController.dispose();
    _scrollController.dispose();
    _cleanupTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      children: [
        // Chat messages area
        Expanded(
          child: Stack(
            children: [
              // Short-lived comments keep the live picture clear. Older
              // comments remain available from View all or the comment box.
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 8, 0),
                    child: Row(
                      children: [
                        Text(
                          'Recent comments',
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: _openFullChat,
                          icon: const Icon(Icons.forum_outlined, size: 15),
                          label: const Text('View all'),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            foregroundColor: palette.textPrimary,
                            textStyle: const TextStyle(fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      controller: _scrollController,
                      reverse: true,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      itemCount: _displayMessages.length,
                      itemBuilder: (context, index) {
                        final msg =
                            _displayMessages[_displayMessages.length -
                                1 -
                                index];
                        final age = DateTime.now().difference(msg.timestamp);
                        final fadeProgress =
                            ((const Duration(seconds: 5).inMilliseconds -
                                        age.inMilliseconds) /
                                    1000)
                                .clamp(0.0, 1.0)
                                .toDouble();
                        return AnimatedOpacity(
                          key: ValueKey(msg.id),
                          opacity: fadeProgress,
                          duration: const Duration(milliseconds: 250),
                          child: _ChatBubble(
                            message: msg,
                            isOwn: msg.username == 'You',
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),

              // Emoji bursts overlay
              ..._emojiBursts.map(
                (burst) => _EmojiBurstWidget(
                  data: burst,
                  onDone: () {
                    if (mounted) {
                      setState(
                        () => _emojiBursts.removeWhere((b) => b.id == burst.id),
                      );
                    }
                  },
                ),
              ),

              // Gift animations overlay (center-top)
              ..._giftAnimations.map(
                (anim) => _GiftAnimationWidget(
                  data: anim,
                  onDone: () {
                    if (mounted) {
                      setState(
                        () =>
                            _giftAnimations.removeWhere((a) => a.id == anim.id),
                      );
                    }
                  },
                ),
              ),
            ],
          ),
        ),

        // Quick emoji bar
        if (!_showEmojiPicker && !_showGiftPicker)
          _QuickEmojiBar(
            emojis: _quickEmojis,
            onEmojiTap: _sendEmoji,
            onEmojiPickerTap: () => setState(() => _showEmojiPicker = true),
            onGiftTap: () => setState(() => _showGiftPicker = true),
          ),

        // Full emoji picker
        if (_showEmojiPicker)
          _FullEmojiPicker(
            onEmojiSelected: (emoji) {
              _sendEmoji(emoji);
              setState(() => _showEmojiPicker = false);
            },
            onClose: () => setState(() => _showEmojiPicker = false),
          ),

        // Gift picker
        if (_showGiftPicker)
          _GiftPickerPanel(
            onGiftSelected: (gift) {
              _sendGift(gift);
              setState(() => _showGiftPicker = false);
            },
            onClose: () => setState(() => _showGiftPicker = false),
          ),

        // Comment input
        if (widget.allowComments)
          _CommentInput(
            controller: _commentController,
            onSend: _sendComment,
            onEmojiTap: () => setState(() => _showEmojiPicker = true),
            onHistoryTap: _openFullChat,
            onGiftTap: () => setState(() => _showGiftPicker = true),
          ),
      ],
    );
  }
}

/// Chat message data for display
class _ChatMessageData {
  final int id;
  final String username;
  final String text;
  final String? photoUrl;
  final DateTime timestamp;
  final String kind;

  _ChatMessageData({
    required this.id,
    required this.username,
    required this.text,
    this.photoUrl,
    required this.timestamp,
    required this.kind,
  });
}

/// Emoji burst animation data
class _EmojiBurstData {
  final int id;
  final String emoji;
  final String username;
  final String? photoUrl;
  final double left;
  final double drift;
  final double size;
  final DateTime createdAt;

  _EmojiBurstData({
    required this.id,
    required this.emoji,
    required this.username,
    this.photoUrl,
    required this.left,
    required this.drift,
    required this.size,
    required this.createdAt,
  });
}

/// Gift animation data
class _GiftAnimationData {
  final int id;
  final LiveGiftEvent gift;
  final TikTokGiftOption giftOption;
  final DateTime createdAt;

  _GiftAnimationData({
    required this.id,
    required this.gift,
    required this.giftOption,
    required this.createdAt,
  });
}

/// Individual chat bubble
class _ChatBubble extends StatelessWidget {
  final _ChatMessageData message;
  final bool isOwn;

  const _ChatBubble({required this.message, required this.isOwn});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: isOwn
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        children: [
          if (!isOwn) ...[
            CircleAvatar(
              radius: 16,
              backgroundImage: message.photoUrl != null
                  ? NetworkImage(message.photoUrl!)
                  : null,
              backgroundColor: palette.brand.withValues(alpha: 0.3),
              child: message.photoUrl == null
                  ? Text(
                      message.username.isNotEmpty
                          ? message.username[0].toUpperCase()
                          : '?',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isOwn
                    ? palette.brand.withValues(alpha: 0.3)
                    : Colors.black.withValues(alpha: 0.5),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(isOwn ? 18 : 4),
                  bottomRight: Radius.circular(isOwn ? 4 : 18),
                ),
                border: Border.all(
                  color: isOwn
                      ? palette.brand.withValues(alpha: 0.5)
                      : Colors.white.withValues(alpha: 0.1),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!isOwn)
                    Text(
                      message.username,
                      style: TextStyle(
                        color: palette.brand,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  Text(
                    message.text,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (isOwn) ...[
            const SizedBox(width: 8),
            CircleAvatar(
              radius: 16,
              backgroundColor: palette.brand.withValues(alpha: 0.3),
              child: const Icon(Icons.person, size: 16, color: Colors.white70),
            ),
          ],
        ],
      ),
    );
  }
}

/// Emoji burst widget with 3-second fadeout animation
class _EmojiBurstWidget extends StatefulWidget {
  final _EmojiBurstData data;
  final VoidCallback onDone;

  const _EmojiBurstWidget({required this.data, required this.onDone});

  @override
  State<_EmojiBurstWidget> createState() => _EmojiBurstWidgetState();
}

class _EmojiBurstWidgetState extends State<_EmojiBurstWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final progress = _controller.value;

        // Fade in (0-0.15), hold (0.15-0.7), fade out (0.7-1.0)
        double opacity;
        if (progress < 0.15) {
          opacity = progress / 0.15;
        } else if (progress < 0.7) {
          opacity = 1.0;
        } else {
          opacity = (1.0 - progress) / 0.3;
        }
        opacity = opacity.clamp(0.0, 1.0);

        // Scale animation: pop in, slight grow, then shrink
        double scale;
        if (progress < 0.15) {
          scale = 0.5 + (progress / 0.15) * 0.6;
        } else if (progress < 0.3) {
          scale = 1.1 + (progress - 0.15) * 0.3;
        } else {
          scale = 1.1 - (progress - 0.3) * 0.15;
        }
        scale = scale.clamp(0.5, 1.4);

        // Vertical movement: start from bottom, float up
        final verticalOffset = -progress * 180;

        // Horizontal drift with sine wave
        final horizontalDrift =
            math.sin(progress * math.pi * 2) * 15 +
            widget.data.drift * progress * 0.5;

        return Positioned(
          left: widget.data.left * MediaQuery.sizeOf(context).width,
          bottom: 120 + verticalOffset,
          child: Opacity(
            opacity: opacity,
            child: Transform.translate(
              offset: Offset(horizontalDrift, 0),
              child: Transform.rotate(
                angle: math.sin(progress * math.pi * 2) * 0.15,
                child: Transform.scale(
                  scale: scale,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Username label
                      if (progress < 0.7)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            widget.data.username,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      // Emoji
                      Text(
                        widget.data.emoji,
                        style: TextStyle(
                          fontSize: widget.data.size * scale,
                          shadows: [
                            Shadow(
                              color: Colors.black.withValues(alpha: 0.8),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                            Shadow(
                              color: Colors.pink.withValues(alpha: 0.6),
                              blurRadius: 16,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Gift animation widget with TikTok-style effects
class _GiftAnimationWidget extends StatefulWidget {
  final _GiftAnimationData data;
  final VoidCallback onDone;

  const _GiftAnimationWidget({required this.data, required this.onDone});

  @override
  State<_GiftAnimationWidget> createState() => _GiftAnimationWidgetState();
}

class _GiftAnimationWidgetState extends State<_GiftAnimationWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: _getAnimationDuration(),
    )..forward().whenComplete(widget.onDone);
  }

  Duration _getAnimationDuration() {
    switch (widget.data.giftOption.animationStyle) {
      case GiftAnimationStyle.explode:
        return const Duration(milliseconds: 2500);
      case GiftAnimationStyle.rain:
        return const Duration(milliseconds: 3000);
      case GiftAnimationStyle.spiral:
        return const Duration(milliseconds: 2800);
      case GiftAnimationStyle.float:
        return const Duration(milliseconds: 2200);
      case GiftAnimationStyle.bounce:
        return const Duration(milliseconds: 2000);
      case GiftAnimationStyle.pop:
        return const Duration(milliseconds: 1500);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.data.giftOption.animationStyle;
    final color = widget.data.giftOption.color;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final progress = _controller.value;

        return _buildGiftAnimation(progress, style, color);
      },
    );
  }

  Widget _buildGiftAnimation(
    double progress,
    GiftAnimationStyle style,
    Color color,
  ) {
    final size = MediaQuery.sizeOf(context);

    switch (style) {
      case GiftAnimationStyle.explode:
        return _buildExplodeAnimation(progress, color, size);
      case GiftAnimationStyle.rain:
        return _buildRainAnimation(progress, color, size);
      case GiftAnimationStyle.spiral:
        return _buildSpiralAnimation(progress, color, size);
      case GiftAnimationStyle.float:
        return _buildFloatAnimation(progress, color, size);
      case GiftAnimationStyle.bounce:
        return _buildBounceAnimation(progress, color, size);
      case GiftAnimationStyle.pop:
        return _buildPopAnimation(progress, color, size);
    }
  }

  Widget _buildExplodeAnimation(double p, Color color, Size size) {
    final opacity = p < 0.2 ? p / 0.2 : (p < 0.8 ? 1.0 : (1.0 - p) / 0.2);
    final scale = p < 0.15 ? 0.3 + p / 0.15 * 1.2 : 1.5 - (p - 0.15) * 0.6;

    return Positioned(
      left: size.width / 2 - 80,
      top: size.height * 0.3,
      child: Opacity(
        opacity: opacity.clamp(0.0, 1.0),
        child: Transform.scale(
          scale: scale.clamp(0.3, 2.0),
          child: Column(
            children: [
              Text(
                widget.data.giftOption.emoji,
                style: const TextStyle(fontSize: 100),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: color, width: 2),
                ),
                child: Column(
                  children: [
                    Text(
                      widget.data.gift.username,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'sent ${widget.data.giftOption.name}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      '${widget.data.giftOption.points} pts',
                      style: TextStyle(
                        color: color,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRainAnimation(double p, Color color, Size size) {
    final opacity = p < 0.1 ? p / 0.1 : (p < 0.9 ? 1.0 : (1.0 - p) / 0.1);

    return Positioned.fill(
      child: Opacity(
        opacity: opacity.clamp(0.0, 1.0),
        child: Stack(
          children: List.generate(15, (i) {
            final delay = i / 15;
            final itemProgress = (p - delay).clamp(0.0, 1.0);
            if (itemProgress <= 0) return const SizedBox.shrink();

            final left = (i * 67) % 100 / 100 * size.width;
            final top = itemProgress * size.height;
            final drift = math.sin(itemProgress * math.pi * 2) * 30;

            return Positioned(
              left: left,
              top: top,
              child: Transform.translate(
                offset: Offset(drift, 0),
                child: Text(
                  widget.data.giftOption.emoji,
                  style: TextStyle(fontSize: 24 + (i % 3) * 12),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildSpiralAnimation(double p, Color color, Size size) {
    final opacity = p < 0.15 ? p / 0.15 : (p < 0.85 ? 1.0 : (1.0 - p) / 0.15);
    final angle = p * math.pi * 8;
    final radius = p * 150;

    return Positioned(
      left: size.width / 2 - 60 + math.cos(angle) * radius,
      top: size.height * 0.35 + math.sin(angle) * radius * 0.5,
      child: Opacity(
        opacity: opacity.clamp(0.0, 1.0),
        child: Transform.rotate(
          angle: angle,
          child: Column(
            children: [
              Text(
                widget.data.giftOption.emoji,
                style: const TextStyle(fontSize: 80),
              ),
              const SizedBox(height: 8),
              _buildGiftInfoBox(color),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFloatAnimation(double p, Color color, Size size) {
    final opacity = p < 0.2 ? p / 0.2 : (p < 0.8 ? 1.0 : (1.0 - p) / 0.2);
    final verticalOffset = -p * 200;
    final sway = math.sin(p * math.pi * 4) * 40;

    return Positioned(
      left: size.width / 2 - 70 + sway,
      top: size.height * 0.4 + verticalOffset,
      child: Opacity(
        opacity: opacity.clamp(0.0, 1.0),
        child: Column(
          children: [
            Text(
              widget.data.giftOption.emoji,
              style: const TextStyle(fontSize: 90),
            ),
            const SizedBox(height: 8),
            _buildGiftInfoBox(color),
          ],
        ),
      ),
    );
  }

  Widget _buildBounceAnimation(double p, Color color, Size size) {
    final opacity = p < 0.15 ? p / 0.15 : (p < 0.85 ? 1.0 : (1.0 - p) / 0.15);
    final bounce = math.sin(p * math.pi * 3) * (1 - p) * 60;
    final scale = 0.5 + math.sin(p * math.pi) * 0.5;

    return Positioned(
      left: size.width / 2 - 60,
      top: size.height * 0.35 - bounce,
      child: Opacity(
        opacity: opacity.clamp(0.0, 1.0),
        child: Transform.scale(
          scale: scale.clamp(0.5, 1.5),
          child: Column(
            children: [
              Text(
                widget.data.giftOption.emoji,
                style: const TextStyle(fontSize: 85),
              ),
              const SizedBox(height: 8),
              _buildGiftInfoBox(color),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPopAnimation(double p, Color color, Size size) {
    final opacity = p < 0.1 ? p / 0.1 : (p < 0.9 ? 1.0 : (1.0 - p) / 0.1);
    final scale = p < 0.2 ? 0.1 + p / 0.2 * 1.3 : 1.4 - (p - 0.2) * 0.5;

    return Positioned(
      left: size.width / 2 - 50,
      top: size.height * 0.35,
      child: Opacity(
        opacity: opacity.clamp(0.0, 1.0),
        child: Transform.scale(
          scale: scale.clamp(0.1, 1.5),
          child: Column(
            children: [
              Text(
                widget.data.giftOption.emoji,
                style: const TextStyle(fontSize: 70),
              ),
              const SizedBox(height: 8),
              _buildGiftInfoBox(color),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGiftInfoBox(Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 12,
            backgroundImage: widget.data.gift.photoUrl != null
                ? NetworkImage(widget.data.gift.photoUrl!)
                : null,
            backgroundColor: color.withValues(alpha: 0.3),
            child: widget.data.gift.photoUrl == null
                ? Text(
                    widget.data.gift.username.isNotEmpty
                        ? widget.data.gift.username[0].toUpperCase()
                        : '?',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.data.gift.username,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                'sent ${widget.data.giftOption.name}  ${widget.data.giftOption.points} pts',
                style: TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Quick emoji bar at bottom of chat
class _QuickEmojiBar extends StatelessWidget {
  final List<String> emojis;
  final Function(String) onEmojiTap;
  final VoidCallback onEmojiPickerTap;
  final VoidCallback onGiftTap;

  const _QuickEmojiBar({
    required this.emojis,
    required this.onEmojiTap,
    required this.onEmojiPickerTap,
    required this.onGiftTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          // Emoji button
          _QuickActionButton(
            icon: Icons.emoji_emotions_rounded,
            color: Colors.white,
            onTap: onEmojiPickerTap,
            tooltip: 'Emojis',
          ),
          const SizedBox(width: 6),

          // Quick emojis
          Expanded(
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: emojis.length,
              separatorBuilder: (_, __) => const SizedBox(width: 4),
              itemBuilder: (context, index) {
                final emoji = emojis[index];
                return GestureDetector(
                  onTap: () => onEmojiTap(emoji),
                  child: Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(emoji, style: const TextStyle(fontSize: 18)),
                  ),
                );
              },
            ),
          ),

          const SizedBox(width: 6),

          // Gift button
          _QuickActionButton(
            icon: Icons.card_giftcard_rounded,
            color: Colors.amberAccent,
            onTap: onGiftTap,
            tooltip: 'Gifts',
          ),
        ],
      ),
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final String tooltip;

  const _QuickActionButton({
    required this.icon,
    required this.color,
    required this.onTap,
    required this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.2),
            shape: BoxShape.circle,
            border: Border.all(color: color.withValues(alpha: 0.5)),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
      ),
    );
  }
}

/// Full emoji picker panel
class _FullEmojiPicker extends StatelessWidget {
  final Function(String) onEmojiSelected;
  final VoidCallback onClose;

  const _FullEmojiPicker({
    required this.onEmojiSelected,
    required this.onClose,
  });

  static const List<List<String>> _emojiCategories = [
    [
      '😀',
      '😃',
      '😄',
      '😁',
      '😆',
      '😅',
      '😂',
      '🤣',
      '😊',
      '😇',
      '🙂',
      '🙃',
      '😉',
      '😌',
      '😍',
      '🥰',
      '😘',
      '😗',
      '😙',
      '😚',
      '😋',
      '😛',
      '😝',
      '😜',
      '🤪',
      '🤨',
      '🧐',
      '🤓',
      '😎',
      '🤩',
      '🥳',
      '😏',
      '😒',
      '😞',
      '😔',
      '😟',
      '😕',
      '🙁',
      '☹️',
      '😣',
      '😖',
      '😫',
      '😩',
      '🥺',
      '😢',
      '😭',
      '😤',
      '😠',
      '😡',
      '🤬',
      '🤯',
      '😳',
      '🥵',
      '🥶',
      '😱',
      '😨',
      '😰',
      '😥',
      '😓',
      '🤗',
      '🤔',
      '🤭',
      '🤫',
      '🤥',
      '😶',
      '😐',
      '😑',
      '😬',
      '🙄',
      '😯',
      '😦',
      '😧',
      '😮',
      '😲',
      '🥱',
      '😴',
      '🤤',
      '😪',
      '😵',
      '🤐',
      '🥴',
      '🤢',
      '🤮',
      '🤧',
      '😷',
      '🤒',
      '🤕',
      '🤑',
      '🤠',
      '😈',
      '👿',
      '👹',
      '👺',
      '🤡',
      '💩',
      '👻',
      '💀',
      '☠️',
      '👽',
      '👾',
      '🤖',
      '🎃',
      '😺',
      '😸',
      '😹',
      '😻',
      '😼',
      '😽',
      '🙀',
      '😿',
      '😾',
    ],
    [
      '👋',
      '🤚',
      '🖐️',
      '✋',
      '🖖',
      '👌',
      '🤌',
      '🤏',
      '✌️',
      '🤞',
      '🤟',
      '🤘',
      '🤙',
      '👈',
      '👉',
      '👆',
      '🖕',
      '👇',
      '☝️',
      '👍',
      '👎',
      '✊',
      '👊',
      '🤛',
      '🤜',
      '👏',
      '🙌',
      '👐',
      '🤲',
      '🤝',
      '🙏',
      '✍️',
      '💅',
      '🤳',
      '💪',
      '🦾',
      '🦿',
      '🦵',
      '🦶',
      '👂',
      '🦻',
      '👃',
      '🧠',
      '🫀',
      '🫁',
      '🦷',
      '🦴',
      '👀',
      '👁️',
      '👅',
      '👄',
      '💋',
      '🩸',
    ],
    [
      '❤️',
      '🧡',
      '💛',
      '💚',
      '💙',
      '💜',
      '🖤',
      '🤍',
      '🤎',
      '💔',
      '❣️',
      '💕',
      '💞',
      '💓',
      '💗',
      '💖',
      '💘',
      '💝',
      '💟',
      '☮️',
      '✝️',
      '☪️',
      '🕉️',
      '☸️',
      '✡️',
      '🔯',
      '🕎',
      '☯️',
      '☦️',
      '🛐',
      '⛎',
      '♈',
      '♉',
      '♊',
      '♋',
      '♌',
      '♍',
      '♎',
      '♏',
      '♐',
      '♑',
      '♒',
      '♓',
      '⛔',
      '🛑',
      '🚫',
      '🚷',
      '📵',
      '🚭',
      '🚯',
      '🚱',
      '🚳',
      '🚸',
      '⛔',
      '♻️',
      '⚠️',
      '🚸',
    ],
    [
      '🎉',
      '🎊',
      '🎈',
      '🎁',
      '🎀',
      '🏆',
      '🥇',
      '🥈',
      '🥉',
      '🏅',
      '🎖️',
      '🏵️',
      '🎗️',
      '🎫',
      '🎟️',
      '🎪',
      '🎭',
      '🎨',
      '🖼️',
      '🎪',
      '🎭',
      '🎨',
      '🖼️',
      '🎤',
      '🎧',
      '🎼',
      '🎵',
      '🎶',
      '🎷',
      '🎸',
      '🎻',
      '🎺',
      '🎹',
      '🎮',
      '🕹️',
      '🎲',
      '🎯',
      '🎱',
      '🎰',
      '🎳',
      '🎴',
      '🃏',
      '🀄',
      '🎴',
      '🃏',
      '🀄',
      '🎴',
      '🃏',
      '🀄',
    ],
  ];

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final screenH = MediaQuery.sizeOf(context).height;

    return Container(
      height: (screenH * 0.35).clamp(220.0, 320.0),
      decoration: BoxDecoration(
        color: palette.elevated,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border(top: BorderSide(color: palette.border)),
      ),
      child: Column(
        children: [
          // Header
          Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: palette.border)),
            ),
            child: Row(
              children: [
                Text(
                  'Emojis',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: onClose,
                  icon: Icon(Icons.close_rounded, color: palette.textSecondary),
                ),
              ],
            ),
          ),
          // Category tabs
          Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: const [
                _EmojiCategoryTab(label: 'Smileys', icon: '😀'),
                _EmojiCategoryTab(label: 'Gestures', icon: '👋'),
                _EmojiCategoryTab(label: 'Hearts', icon: '❤️'),
                _EmojiCategoryTab(label: 'Celebrate', icon: '🎉'),
              ],
            ),
          ),
          // Emoji grid
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _emojiCategories.expand((cat) => cat).map((emoji) {
                  return GestureDetector(
                    onTap: () => onEmojiSelected(emoji),
                    child: Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: palette.border),
                      ),
                      child: Text(emoji, style: const TextStyle(fontSize: 20)),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmojiCategoryTab extends StatelessWidget {
  final String label;
  final String icon;

  const _EmojiCategoryTab({required this.label, required this.icon});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(icon, style: const TextStyle(fontSize: 16)),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Gift picker panel with horizontal categories
class _GiftPickerPanel extends StatefulWidget {
  final Function(TikTokGiftOption) onGiftSelected;
  final VoidCallback onClose;

  const _GiftPickerPanel({required this.onGiftSelected, required this.onClose});

  @override
  State<_GiftPickerPanel> createState() => _GiftPickerPanelState();
}

class _GiftPickerPanelState extends State<_GiftPickerPanel>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _selectedCategoryIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: getGiftCategories().length,
      vsync: this,
    );
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        setState(() => _selectedCategoryIndex = _tabController.index);
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final categories = getGiftCategories();
    final screenH = MediaQuery.sizeOf(context).height;

    return Container(
      height: (screenH * 0.45).clamp(300.0, 420.0),
      decoration: BoxDecoration(
        color: palette.elevated,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border(top: BorderSide(color: palette.border)),
      ),
      child: Column(
        children: [
          // Header
          Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: palette.border)),
            ),
            child: Row(
              children: [
                Text(
                  'Send Gift',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: widget.onClose,
                  icon: Icon(Icons.close_rounded, color: palette.textSecondary),
                ),
              ],
            ),
          ),
          // Category tabs
          Container(
            height: 44,
            margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: palette.border),
            ),
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.center,
              dividerColor: Colors.transparent,
              indicator: BoxDecoration(
                color: palette.brand,
                borderRadius: BorderRadius.circular(18),
              ),
              indicatorSize: TabBarIndicatorSize.tab,
              labelColor: Colors.white,
              unselectedLabelColor: palette.textSecondary,
              labelStyle: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
              unselectedLabelStyle: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              tabs: categories.map((cat) => Tab(text: cat)).toList(),
            ),
          ),
          // Gift grid
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: categories.map((category) {
                final gifts = getGiftsByCategory(category);
                return _GiftGridView(
                  gifts: gifts,
                  onGiftTap: widget.onGiftSelected,
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _GiftGridView extends StatelessWidget {
  final List<TikTokGiftOption> gifts;
  final Function(TikTokGiftOption) onGiftTap;

  const _GiftGridView({required this.gifts, required this.onGiftTap});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.85,
      ),
      itemCount: gifts.length,
      itemBuilder: (context, index) {
        final gift = gifts[index];
        final isPremium = gift.isPremium;

        return GestureDetector(
          onTap: () => onGiftTap(gift),
          child: Container(
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isPremium ? gift.color : palette.border,
                width: isPremium ? 2 : 1,
              ),
              boxShadow: isPremium
                  ? [
                      BoxShadow(
                        color: gift.color.withValues(alpha: 0.3),
                        blurRadius: 12,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Gift emoji with animation
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.8, end: 1.0),
                  duration: Duration(milliseconds: 400 + (index % 4) * 100),
                  curve: Curves.easeOutBack,
                  builder: (_, scale, child) =>
                      Transform.scale(scale: scale, child: child),
                  child: Text(gift.emoji, style: const TextStyle(fontSize: 36)),
                ),
                const SizedBox(height: 6),
                // Gift name
                Text(
                  gift.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                // Points
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      isPremium ? Icons.star_rounded : Icons.circle,
                      size: 10,
                      color: gift.color,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${gift.points}',
                      style: TextStyle(
                        color: isPremium ? gift.color : palette.textSecondary,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                if (isPremium) ...[
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: gift.color.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'PREMIUM',
                      style: TextStyle(
                        color: gift.color,
                        fontSize: 7,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Comment input bar
class _CommentInput extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback? onSend;
  final VoidCallback onEmojiTap;
  final VoidCallback onHistoryTap;
  final VoidCallback onGiftTap;

  const _CommentInput({
    required this.controller,
    required this.onSend,
    required this.onEmojiTap,
    required this.onHistoryTap,
    required this.onGiftTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: BoxDecoration(
        color: palette.elevated,
        border: Border(top: BorderSide(color: palette.border)),
      ),
      child: Row(
        children: [
          // Emoji button
          IconButton(
            onPressed: onEmojiTap,
            icon: Icon(
              Icons.emoji_emotions_rounded,
              color: palette.textSecondary,
              size: 22,
            ),
            tooltip: 'Emojis',
          ),
          IconButton(
            onPressed: onHistoryTap,
            icon: Icon(
              Icons.forum_outlined,
              color: palette.textSecondary,
              size: 20,
            ),
            tooltip: 'View all comments',
          ),
          // Text field
          Expanded(
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: palette.border),
              ),
              child: TextField(
                controller: controller,
                onSubmitted: (_) => onSend?.call(),
                style: TextStyle(color: palette.textPrimary, fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'Say something...',
                  hintStyle: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 14,
                  ),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Gift button
          IconButton(
            onPressed: onGiftTap,
            icon: Icon(
              Icons.card_giftcard_rounded,
              color: Colors.amberAccent,
              size: 22,
            ),
            tooltip: 'Gifts',
          ),
          const SizedBox(width: 8),
          // Send button
          GestureDetector(
            onTap: onSend,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: palette.brand,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.send_rounded, color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}
