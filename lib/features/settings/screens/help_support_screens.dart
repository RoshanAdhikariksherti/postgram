import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/widgets/postgram_ui_kit.dart';
import 'package:postgram/features/settings/providers/settings_providers.dart';
import 'package:postgram/features/settings/repositories/settings_repository.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// ============================================================================
/// HELP & SUPPORT SUITE
/// ============================================================================
///
/// - [HelpCenterScreen]     — searchable help articles grouped by topic.
/// - [SupportChatScreen]    — a real support conversation stored in
///   `support_tickets` (first message creates the ticket, follow-ups append
///   replies).
/// - [ReportProblemScreen]  — a real report written to the `reports`
///   collection.
/// - [SupportRequestsScreen]— the live list of the user's tickets.
/// - [AboutScreen]          — product information and legal links.
/// ============================================================================

/// ---------------------------------------------------------------------------
/// Help Center
/// ---------------------------------------------------------------------------

class HelpCenterScreen extends StatefulWidget {
  const HelpCenterScreen({super.key});

  @override
  State<HelpCenterScreen> createState() => _HelpCenterScreenState();
}

class _HelpCenterScreenState extends State<HelpCenterScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  String _expandedId = '';

  static const _topics = <String, List<(String, String)>>{
    'Getting Started': [
      (
        'Create your account',
        'Sign up with an email address or phone number and pick a username.'
      ),
      (
        'Set up your profile',
        'Add a photo, a bio and your links so people know who you are.'
      ),
      (
        'Find people to follow',
        'Use Search from the home screen to look up creators and follow the ones you like.'
      ),
    ],
    'Posts & Feed': [
      (
        'Write a post',
        'Tap the plus button to share a photo, a poll, a quote or a text post.'
      ),
      (
        'Schedule a post',
        'Open the composer, pick Schedule and choose the exact date and time.'
      ),
      (
        'Save a post',
        'Tap the bookmark icon on any post to save it to your collection.'
      ),
      (
        'Pin a post',
        'Open your own post menu and choose Pin post to keep it on top.'
      ),
    ],
    'Stories & Live': [
      (
        'Share a story',
        'Add a photo or short video to your story; it disappears after 24 hours.'
      ),
      (
        'Go live',
        'Open the camera, choose Live and start broadcasting to your followers.'
      ),
      (
        'Invite guests to a live',
        'While live, open the invite screen and pick the people you want.'
      ),
    ],
    'Chat & Calls': [
      (
        'Send a message',
        'Open a conversation from your inbox and start typing.'
      ),
      (
        'Start a voice call',
        'Open a conversation and tap the phone icon for an audio call.'
      ),
      (
        'Disappearing messages',
        'Turn on disappearing messages in the conversation settings.'
      ),
    ],
    'Account & Privacy': [
      (
        'Change your password',
        'Open Settings, Security and choose Change password.'
      ),
      (
        'Two-factor authentication',
        'Add an extra layer of protection in Settings, Security.'
      ),
      (
        'Block or report someone',
        'Open the profile menu and choose Block or Report.'
      ),
      (
        'Download or delete your data',
        'Request an export or deletion from Settings, Account Management.'
      ),
    ],
  };

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() => _query = _searchController.text.trim().toLowerCase());
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<(String, String, String)> get _results {
    final results = <(String, String, String)>[];
    for (final entry in _topics.entries) {
      for (final article in entry.value) {
        final matches = _query.isEmpty ||
            article.$1.toLowerCase().contains(_query) ||
            article.$2.toLowerCase().contains(_query) ||
            entry.key.toLowerCase().contains(_query);
        if (matches) results.add((entry.key, article.$1, article.$2));
      }
    }
    return results;
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;
    return Pk.page(context: context, title: 'Help Center', children: [
      Text(
        'Find answers, guides and troubleshooting tips for Postgram.',
        style: TextStyle(color: context.palette.textSecondary, fontSize: 13, height: 1.5),
      ),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: context.palette.background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(Icons.search_rounded, color: context.palette.textMuted, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _searchController,
                style: TextStyle(color: context.palette.textPrimary, fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Search for help topics...',
                  hintStyle: TextStyle(color: context.palette.textMuted, fontSize: 12.5),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
            if (_query.isNotEmpty)
              IconButton(
                icon:
                    Icon(Icons.close_rounded, color: context.palette.textMuted, size: 18),
                onPressed: _searchController.clear,
              ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final topic in _topics.keys)
            _HelpChip(
              label: topic,
              onTap: () {
                setState(() {
                  _query = topic.toLowerCase();
                  _searchController.text = topic.toLowerCase();
                });
              },
            ),
        ],
      ),
      if (results.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: InfoNote(
            text:
                'No articles match your search. Try a different keyword or contact support below.',
            icon: Icons.search_off_rounded,
          ),
        )
      else
        for (final result in results)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PkCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(result.$2,
                      style: TextStyle(
                          color: context.palette.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  AnimatedCrossFade(
                    duration: const Duration(milliseconds: 180),
                    crossFadeState: _expandedId == '${result.$1}/${result.$2}'
                        ? CrossFadeState.showSecond
                        : CrossFadeState.showFirst,
                    firstChild: const SizedBox(width: double.infinity),
                    secondChild: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(result.$3,
                          style: TextStyle(
                              color: context.palette.textSecondary, fontSize: 12.5, height: 1.55)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () {
                        final id = '${result.$1}/${result.$2}';
                        setState(
                            () => _expandedId = _expandedId == id ? '' : id);
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: Pk.violet,
                        padding: EdgeInsets.zero,
                      ),
                      child: Text(
                        _expandedId == '${result.$1}/${result.$2}'
                            ? 'Hide'
                            : 'Read more',
                        style: TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      const SectionLabel('Still need help?'),
      PkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Our support team replies to every conversation.',
              style: TextStyle(color: context.palette.textSecondary, fontSize: 12.5, height: 1.5),
            ),
            const SizedBox(height: 12),
            PrimaryButton(
              label: 'Chat with Support',
              icon: Icons.chat_bubble_outline_rounded,
              onPressed: () => context.push('/settings/support-chat'),
            ),
          ],
        ),
      ),
    ]);
  }
}

class _HelpChip extends StatelessWidget {
  const _HelpChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: context.palette.brand.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
              color: Pk.violet, fontSize: 11.5, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// Support chat — a real conversation backed by `support_tickets`.
/// ---------------------------------------------------------------------------

class SupportChatScreen extends ConsumerStatefulWidget {
  const SupportChatScreen({super.key, this.initialTicketId});

  final String? initialTicketId;

  @override
  ConsumerState<SupportChatScreen> createState() => _SupportChatScreenState();
}

class _SupportChatScreenState extends ConsumerState<SupportChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  String? _ticketId;
  bool _sending = false;
  bool _started = false;
  String? _error;

  static const _quickPrompts = [
    'I cannot sign in',
    'My post did not upload',
    'How do I report a user?',
    'I want to delete my account',
  ];

  @override
  void initState() {
    super.initState();
    final initialTicketId = widget.initialTicketId;
    if (initialTicketId != null && initialTicketId.isNotEmpty) {
      _ticketId = initialTicketId;
      _started = true;
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _startConversation(String message) async {
    final text = message.trim();
    if (text.isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final id = await ref.read(settingsRepositoryProvider).createSupportTicket(
            category: 'support',
            description: text,
          );
      if (!mounted) return;
      setState(() {
        _ticketId = id;
        _started = true;
        _messageController.clear();
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _sendReply() async {
    final text = _messageController.text.trim();
    final ticketId = _ticketId;
    if (text.isEmpty || ticketId == null || _sending) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(settingsRepositoryProvider)
          .replyToTicket(ticketId: ticketId, message: text);
      if (!mounted) return;
      _messageController.clear();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _scrollToEnd() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tickets = ref.watch(supportTicketsProvider);
    return Pk.page(context: context, title: 'Support Chat', children: [
      if (_error != null)
        InfoNote(text: _error!, icon: Icons.error_outline_rounded),
      Text(
        'Send us a message and our team will get back to you.',
        style: TextStyle(color: context.palette.textSecondary, fontSize: 13, height: 1.5),
      ),
      const SizedBox(height: 14),
      if (!_started) ...[
        const SectionLabel('How can we help?'),
        for (final prompt in _quickPrompts)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PkCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(prompt,
                        style: TextStyle(
                            color: context.palette.textPrimary, fontSize: 12.5, height: 1.4)),
                  ),
                  IconButton(
                    icon: Icon(Icons.arrow_upward_rounded,
                        color: Pk.violet, size: 18),
                    onPressed: () => _startConversation(prompt),
                  ),
                ],
              ),
            ),
          ),
        const SectionLabel('Your message'),
        PkCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _messageController,
                maxLines: 4,
                style: TextStyle(color: context.palette.textPrimary, fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Describe your problem...',
                  hintStyle: TextStyle(color: context.palette.textMuted, fontSize: 12.5),
                  border: InputBorder.none,
                ),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: PrimaryButton(
                  label: _sending ? 'Sending…' : 'Send message',
                  onPressed: _sending
                      ? null
                      : () => _startConversation(
                            _messageController.text,
                          ),
                ),
              ),
            ],
          ),
        ),
      ] else
        tickets.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator(color: Pk.violet)),
          ),
          error: (error, _) => InfoNote(
            text: 'Could not load your conversation: $error',
            icon: Icons.cloud_off_outlined,
          ),
          data: (list) {
            final ticket = list.where((t) => t.id == _ticketId).firstOrNull;
            if (ticket == null) {
              return const InfoNote(
                text: 'Your conversation could not be found.',
                icon: Icons.help_outline_rounded,
              );
            }
            WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd());
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionLabel('Conversation'),
                Container(
                  constraints: const BoxConstraints(maxHeight: 320),
                  padding: const EdgeInsets.only(right: 4),
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _bubble(
                          text: ticket.description,
                          time: ticket.createdAt,
                          mine: true,
                        ),
                        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                          stream: FirebaseFirestore.instance
                              .collection('support_tickets')
                              .doc(ticket.id)
                              .collection('replies')
                              .orderBy('createdAt')
                              .snapshots(),
                          builder: (context, snapshot) {
                            if (snapshot.hasError) {
                              return Text(
                                  'Could not load replies: ${snapshot.error}');
                            }
                            return Column(children: [
                              for (final document in snapshot.data?.docs ?? [])
                                _bubble(
                                  text: (document.data()['message'] ?? '')
                                      .toString(),
                                  time: (document.data()['createdAt']
                                              as Timestamp?)
                                          ?.toDate() ??
                                      DateTime.now(),
                                  mine: document.data()['authorUid'] ==
                                      FirebaseAuth.instance.currentUser?.uid,
                                ),
                            ]);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                PkCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _messageController,
                        maxLines: 3,
                        style: TextStyle(color: context.palette.textPrimary, fontSize: 13),
                        decoration: InputDecoration(
                          hintText: 'Write a reply...',
                          hintStyle: TextStyle(color: context.palette.textMuted, fontSize: 12.5),
                          border: InputBorder.none,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: PrimaryButton(
                          label: _sending ? 'Sending…' : 'Send reply',
                          onPressed: _sending ? null : _sendReply,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      const SectionLabel('Other options'),
      PkCard(
        child: Column(
          children: [
            NavRow(
              icon: Icons.report_problem_outlined,
              title: 'Report a problem',
              subtitle: 'Send a report to our moderation team.',
              onTap: () => context.push('/settings/report-problem'),
            ),
            const SizedBox(height: 8),
            NavRow(
              icon: Icons.receipt_long_outlined,
              title: 'My support requests',
              subtitle: 'See every conversation you have with us.',
              onTap: () => context.push('/settings/support-requests'),
            ),
          ],
        ),
      ),
    ]);
  }

  Widget _bubble(
      {required String text, required DateTime time, required bool mine}) {
    final timeLabel =
        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: const BoxConstraints(maxWidth: 300),
        decoration: BoxDecoration(
          color: mine ? Pk.violet : context.palette.background,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(14),
            topRight: const Radius.circular(14),
            bottomLeft: Radius.circular(mine ? 14 : 4),
            bottomRight: Radius.circular(mine ? 4 : 14),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              text,
              style: TextStyle(
                  color: mine ? context.palette.onBrand : context.palette.textPrimary,
                  fontSize: 12.5,
                  height: 1.45),
            ),
            const SizedBox(height: 4),
            Text(
              timeLabel,
              style: TextStyle(
                  color: mine ? context.palette.textSecondary : context.palette.textMuted, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// Report a problem
/// ---------------------------------------------------------------------------

class ReportProblemScreen extends ConsumerStatefulWidget {
  const ReportProblemScreen({super.key});

  @override
  ConsumerState<ReportProblemScreen> createState() =>
      _ReportProblemScreenState();
}

class _ReportProblemScreenState extends ConsumerState<ReportProblemScreen> {
  final TextEditingController _descriptionController = TextEditingController();
  String _category = 'Bug report';
  bool _sending = false;
  bool _sent = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _descriptionController.addListener(() => setState(() {}));
  }

  static const _categories = [
    'Bug report',
    'Account issue',
    'Content issue',
    'Privacy concern',
    'Billing',
    'Other',
  ];

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final description = _descriptionController.text.trim();
    if (description.isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref.read(settingsRepositoryProvider).submitReport(
            targetType: 'app',
            targetId: 'report_${DateTime.now().millisecondsSinceEpoch}',
            reason: _category,
            description: description,
          );
      if (!mounted) return;
      setState(() => _sent = true);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_sent) {
      return Pk.page(context: context, title: 'Report a Problem', children: [
        const SizedBox(height: 40),
        Center(
          child: Column(
            children: [
              Icon(Icons.check_circle_rounded, color: Pk.green, size: 56),
              const SizedBox(height: 14),
              Text(
                'Report sent',
                style: TextStyle(
                    color: context.palette.textPrimary, fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              SizedBox(
                width: 280,
                child: Text(
                  'Thank you. Our team will review your report and get back to you if we need more details.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.palette.textSecondary, fontSize: 12.5, height: 1.5),
                ),
              ),
              const SizedBox(height: 20),
              PrimaryButton(
                label: 'Back to Help',
                icon: Icons.arrow_back_rounded,
                onPressed: () => context.pop(),
              ),
            ],
          ),
        ),
      ]);
    }
    return Pk.page(context: context, title: 'Report a Problem', children: [
      if (_error != null)
        InfoNote(text: _error!, icon: Icons.error_outline_rounded),
      Text(
        'Tell us what went wrong. Our team reviews every report.',
        style: TextStyle(color: context.palette.textSecondary, fontSize: 13, height: 1.5),
      ),
      const SectionLabel('Category'),
      PkCard(
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final category in _categories)
              ChoiceChip(
                label: Text(category),
                selected: _category == category,
                onSelected: (_) => setState(() => _category = category),
              ),
          ],
        ),
      ),
      const SectionLabel('Describe the problem'),
      PkCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _descriptionController,
              maxLines: 6,
              maxLength: 1000,
              style: TextStyle(color: context.palette.textPrimary, fontSize: 13, height: 1.45),
              decoration: InputDecoration(
                hintText: 'What happened?',
                hintStyle: TextStyle(color: context.palette.textMuted, fontSize: 12.5),
                border: InputBorder.none,
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                '${_descriptionController.text.length}/1000',
                style: TextStyle(color: context.palette.textMuted, fontSize: 11),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      PrimaryButton(
        label: _sending ? 'Sending…' : 'Submit report',
        icon: Icons.send_rounded,
        onPressed: _sending || _descriptionController.text.trim().isEmpty
            ? null
            : _submit,
      ),
    ]);
  }
}

/// ---------------------------------------------------------------------------
/// Support requests — the live list of the current user's tickets.
/// ---------------------------------------------------------------------------

class SupportRequestsScreen extends ConsumerWidget {
  const SupportRequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tickets = ref.watch(supportTicketsProvider);
    return Pk.page(context: context, title: 'Support Requests', children: [
      Text(
        'Every conversation you have started with Postgram support.',
        style: TextStyle(color: context.palette.textSecondary, fontSize: 13, height: 1.5),
      ),
      const SizedBox(height: 14),
      tickets.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator(color: Pk.violet)),
        ),
        error: (error, _) => InfoNote(
          text: 'Could not load your requests: $error',
          icon: Icons.cloud_off_outlined,
        ),
        data: (list) {
          if (list.isEmpty) {
            return const InfoNote(
              text:
                  'You have not contacted support yet. Start a conversation from the Help Center.',
              icon: Icons.support_agent_rounded,
            );
          }
          return Column(
            children: [
              for (final ticket in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            SupportChatScreen(initialTicketId: ticket.id),
                      ),
                    ),
                    child: PkCard(
                      child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                ticket.category,
                                style: TextStyle(
                                    color: context.palette.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700),
                              ),
                            ),
                            StatusPill(
                              label: ticket.status,
                              color: ticket.status == 'open'
                                  ? Pk.amber
                                  : ticket.status == 'resolved'
                                      ? Pk.green
                                      : context.palette.textMuted,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          ticket.description,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: context.palette.textSecondary, fontSize: 12, height: 1.45),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${ticket.replies.length} repl(y/ies) • '
                              '${ticket.createdAt.year}-${ticket.createdAt.month.toString().padLeft(2, '0')}-${ticket.createdAt.day.toString().padLeft(2, '0')}',
                              style: TextStyle(color: context.palette.textMuted, fontSize: 11),
                            ),
                            Text(
                              'Open chat →',
                              style: TextStyle(
                                color: Pk.violet,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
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
        },
      ),
    ]);
  }
}

/// ---------------------------------------------------------------------------
/// About
/// ---------------------------------------------------------------------------

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Pk.page(context: context, title: 'About', children: [
      const SizedBox(height: 10),
      Center(
        child: Column(
          children: [
            Pk.wordmark(),
            const SizedBox(height: 10),
            Text(
              'Postgram 1.0.0 (1)',
              style: TextStyle(color: context.palette.textSecondary, fontSize: 12),
            ),
          ],
        ),
      ),
      const SizedBox(height: 26),
      const SectionLabel('What is Postgram?'),
      Text(
        'Postgram is a place to share the moments that matter — photos, thoughts, '
        'live streams and conversations with the people you care about. Everything '
        'you post stays yours: you decide who sees it, and you can take it down '
        'at any time.',
        style: TextStyle(color: context.palette.textSecondary, fontSize: 12.5, height: 1.65),
      ),
      const SectionLabel('Legal'),
      PkCard(
        child: Column(
          children: [
            NavRow(
              icon: Icons.privacy_tip_outlined,
              title: 'Terms of Service',
              subtitle: 'The rules that keep Postgram fair for everyone.',
              onTap: () => context.push('/settings/terms'),
            ),
            const SizedBox(height: 8),
            NavRow(
              icon: Icons.gavel_rounded,
              title: 'Privacy Policy',
              subtitle: 'How we collect, use and protect your data.',
              onTap: () => context.push('/settings/privacy-policy'),
            ),
            const SizedBox(height: 8),
            NavRow(
              icon: Icons.groups_outlined,
              title: 'Community Guidelines',
              subtitle: 'Standards that keep Postgram safe and welcoming.',
              onTap: () => context.push('/settings/community-guidelines'),
            ),
          ],
        ),
      ),
      const SectionLabel('Open Source'),
      InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => showLicensePage(
          context: context,
          applicationName: 'Postgram',
          applicationVersion: '1.0.0 (1)',
        ),
        child: PkCard(
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.code_rounded, color: Pk.violet, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Postgram includes open-source packages. Licenses are listed in the app.',
                    style: TextStyle(color: context.palette.textSecondary, fontSize: 12, height: 1.5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Tap to view open-source licenses',
              style: TextStyle(color: Pk.violet, fontSize: 11.5, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        ),
      ),
      const SizedBox(height: 18),
      Center(
        child: Text(
          'Better Together ✦',
          style: TextStyle(
              color: context.palette.textMuted, fontSize: 11.5, fontWeight: FontWeight.w600),
        ),
      ),
    ]);
  }
}
