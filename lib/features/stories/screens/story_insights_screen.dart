import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/stories/repositories/stories_repository.dart';
import 'package:postgram/shared/models/story_model.dart';

/// Insights are based on saved story documents. The current backend records
/// unique viewers, media type and publish/expiry dates; it does not store
/// impression, reply, share, or time-series events.
class StoryInsightsScreen extends ConsumerStatefulWidget {
  const StoryInsightsScreen({super.key, this.storyId});

  final String? storyId;

  @override
  ConsumerState<StoryInsightsScreen> createState() =>
      _StoryInsightsScreenState();
}

class _StoryInsightsScreenState extends ConsumerState<StoryInsightsScreen> {
  late Future<List<StoryModel>> _storiesFuture;
  String? _selectedStoryId;
  final Map<String, Future<List<Map<String, dynamic>>>> _questionResponses = {};

  @override
  void initState() {
    super.initState();
    _selectedStoryId = widget.storyId;
    final uid = ref.read(authRepositoryProvider).currentUser?.uid;
    _storiesFuture = uid == null || uid.isEmpty
        ? Future.value([])
        : ref.read(storiesRepositoryProvider).getOwnStories(uid);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
        backgroundColor: palette.background,
        appBar: AppBar(
          backgroundColor: palette.background,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back, color: palette.textPrimary),
            onPressed: () =>
                context.canPop() ? context.pop() : context.go('/home'),
          ),
          title: Text('Story Insights',
              style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700)),
          centerTitle: true,
        ),
        body: FutureBuilder<List<StoryModel>>(
          future: _storiesFuture,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _message('Story insights could not be loaded.');
            }
            if (!snapshot.hasData) {
              return Center(
                  child: CircularProgressIndicator(color: palette.brand));
            }
            final stories = snapshot.data!;
            if (stories.isEmpty) {
              return _message('Publish a story to see its insights here.');
            }
            final selected = stories
                    .where((story) => story.id == _selectedStoryId)
                    .firstOrNull ??
                stories.first;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                      color: palette.card,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: palette.border)),
                  child: Row(children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(13),
                      child: CachedNetworkImage(imageUrl: selected.mediaUrl,
                          width: 58,
                          height: 72,
                          fit: BoxFit.cover,
                          errorWidget: (_, __, ___) => SizedBox(
                              width: 58,
                              height: 72,
                              child: ColoredBox(
                                  color: palette.skeleton,
                                  child: Icon(Icons.image_outlined,
                                      color: palette.textMuted)))),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(
                              selected.caption?.isNotEmpty == true
                                  ? selected.caption!
                                  : 'Your story',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: palette.textPrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(height: 5),
                          Text('Published ${_date(selected.createdAt)}',
                              style: TextStyle(
                                  color: palette.textMuted, fontSize: 11)),
                          const SizedBox(height: 5),
                          Text(
                              selected.mediaType == StoryMediaType.video
                                  ? 'Video story'
                                  : 'Photo story',
                              style: TextStyle(
                                  color: palette.link, fontSize: 11)),
                        ])),
                    Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('Unique viewers',
                              style: TextStyle(
                                  color: palette.textMuted, fontSize: 10)),
                          Text('${selected.viewerUids.length}',
                              style: TextStyle(
                                  color: palette.textPrimary,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800)),
                        ]),
                  ]),
                ),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(
                      child: _metric(
                          Icons.visibility_outlined,
                          'Unique viewers',
                          '${selected.viewerUids.length}',
                          'Distinct accounts that opened this story')),
                  const SizedBox(width: 12),
                  Expanded(
                      child: _metric(
                          Icons.movie_outlined,
                          'Media type',
                          selected.mediaType == StoryMediaType.video
                              ? 'Video'
                              : 'Photo',
                          'Saved with this story')),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                      child: _metric(Icons.schedule_outlined, 'Published',
                          _date(selected.createdAt), 'Story publish date')),
                  const SizedBox(width: 12),
                  Expanded(
                      child: _metric(
                          Icons.hourglass_bottom_rounded,
                          'Expires',
                          _date(selected.expiresAt),
                          'Story retention deadline')),
                ]),
                const SizedBox(height: 18),
                _storySelector(stories, selected),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                      color: palette.card,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: palette.border)),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Audience',
                            style: TextStyle(
                                color: palette.textPrimary,
                                fontWeight: FontWeight.w700)),
                        const SizedBox(height: 8),
                        Row(children: [
                          Icon(Icons.people_alt_outlined,
                              color: palette.link, size: 18),
                          const SizedBox(width: 8),
                          Text(_audienceLabel(selected.audience),
                              style: TextStyle(
                                  color: palette.textSecondary, fontSize: 13)),
                        ]),
                        const SizedBox(height: 12),
                        Text(
                            'Unique viewers are tracked. Question sticker replies appear below; shares, likes, and reach over time are not tracked.',
                            style: TextStyle(
                                color: palette.textMuted,
                                fontSize: 12,
                                height: 1.4)),
                      ]),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () => context.push(
                      '/stories/viewers?storyId=${Uri.encodeComponent(selected.id)}'),
                  icon: const Icon(Icons.people_outline),
                  label: Text('View ${selected.viewerUids.length} viewers'),
                  style: OutlinedButton.styleFrom(
                      foregroundColor: palette.textPrimary,
                      side: BorderSide(color: palette.borderStrong),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13))),
                ),
                if (selected.questionSticker != null) ...[
                  const SizedBox(height: 18),
                  _questionResponsesSection(selected),
                ],
              ],
            );
          },
        ),
      );
  }

  Widget _questionResponsesSection(StoryModel story) {
    final palette = context.palette;
    final sticker = story.questionSticker!;
    final future = _questionResponses.putIfAbsent(
      story.id,
      () => ref.read(storiesRepositoryProvider).getQuestionResponses(story.id),
    );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Question responses',
              style: TextStyle(
                  color: palette.textPrimary, fontWeight: FontWeight.w700)),
          const SizedBox(height: 5),
          Text(sticker.prompt,
              style: TextStyle(color: palette.link, fontSize: 13)),
          const SizedBox(height: 12),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: future,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Text('Responses could not be loaded.',
                    style: TextStyle(color: palette.textMuted, fontSize: 12));
              }
              if (!snapshot.hasData) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: CircularProgressIndicator(color: palette.brand),
                  ),
                );
              }
              final responses = snapshot.data!;
              if (responses.isEmpty) {
                return Text('No responses yet.',
                    style: TextStyle(color: palette.textMuted, fontSize: 12));
              }
              return Column(
                children: responses.map((response) {
                  final photoUrl = response['photoUrl']?.toString();
                  final name = response['displayName']?.toString() ?? 'Viewer';
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      radius: 18,
                      backgroundImage: photoUrl == null || photoUrl.isEmpty
                          ? null
                          : CachedNetworkImageProvider(photoUrl),
                      child: photoUrl == null || photoUrl.isEmpty
                          ? const Icon(Icons.person_outline)
                          : null,
                    ),
                    title: Text(name,
                        style: TextStyle(
                            color: palette.textPrimary, fontSize: 13)),
                    subtitle: Text(response['answer']?.toString() ?? '',
                        style: TextStyle(
                            color: palette.textSecondary, fontSize: 12)),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _storySelector(List<StoryModel> stories, StoryModel selected) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
          color: palette.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: palette.border)),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: selected.id,
          isExpanded: true,
          dropdownColor: palette.elevated,
          iconEnabledColor: palette.textSecondary,
          style: TextStyle(color: palette.textPrimary, fontSize: 13),
          items: stories
              .map((story) => DropdownMenuItem(
                    value: story.id,
                    child: Text(
                        '${_date(story.createdAt)} · ${story.mediaType == StoryMediaType.video ? 'Video' : 'Photo'} · ${story.viewerUids.length} viewers',
                        overflow: TextOverflow.ellipsis),
                  ))
              .toList(),
          onChanged: (value) => setState(() => _selectedStoryId = value),
        ),
      ),
    );
  }

  Widget _metric(IconData icon, String label, String value, String subtitle) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
          color: palette.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: palette.brand, size: 20),
        const SizedBox(height: 10),
        Text(label, style: TextStyle(color: palette.textMuted, fontSize: 11)),
        const SizedBox(height: 3),
        Text(value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                color: palette.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w800)),
        const SizedBox(height: 3),
        Text(subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                color: palette.textDisabled, fontSize: 9, height: 1.2)),
      ]),
    );
  }

  Widget _message(String value) => Center(
          child: Padding(
        padding: const EdgeInsets.all(28),
        child: Text(value,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.palette.textSecondary)),
      ));

  String _date(DateTime date) => '${date.month}/${date.day}/${date.year}';

  String _audienceLabel(String value) => switch (value) {
        'followers' => 'Followers',
        'closeFriends' || 'close_friends' => 'Close Friends',
        'custom' => 'Custom Audience',
        _ => 'Everyone',
      };
}
