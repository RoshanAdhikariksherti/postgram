import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/features/authentication/widgets/auth_ui.dart';
import '../models/interest_model.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Onboarding step where the user picks the topics that shape their feed.
class SelectInterestsScreen extends StatefulWidget {
  const SelectInterestsScreen({
    super.key,
    this.initialTopics,
    this.maxSelections = 5,
    this.onContinue,
    this.onSelectionChanged,
  });

  final List<InterestTopic>? initialTopics;
  final int maxSelections;
  final VoidCallback? onContinue;
  final ValueChanged<List<InterestTopic>>? onSelectionChanged;

  @override
  State<SelectInterestsScreen> createState() => _SelectInterestsScreenState();
}

class _SelectInterestsScreenState extends State<SelectInterestsScreen> {
  late List<InterestTopic> _topics;
  final List<InterestTopic> _selectedTopics = [];

  @override
  void initState() {
    super.initState();
    _topics = (widget.initialTopics ?? InterestTopic.defaultTopics)
        .map((topic) => topic.copyWith(isSelected: false))
        .toList();
    if (widget.initialTopics == null) {
      _hydrateSavedInterests();
    }
  }

  Future<void> _hydrateSavedInterests() async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null || uid.isEmpty) return;
      final doc =
          await FirebaseFirestore.instance.collection('users').doc(uid).get();
      final saved = (doc.data()?['interests'] as List?)
              ?.map((e) => e.toString())
              .toSet() ??
          const <String>{};
      if (saved.isEmpty || !mounted) return;
      final restored = _topics
          .where((t) => saved.contains(t.id))
          .take(widget.maxSelections)
          .toList();
      if (restored.isEmpty) return;
      setState(() {
        _selectedTopics
          ..clear()
          ..addAll(restored);
        _topics = _topics
            .map((t) => t.copyWith(
                isSelected: restored.any((sel) => sel.id == t.id)))
            .toList();
      });
    } catch (_) {
      // Non-fatal in offline/preview flows.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.palette.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 20, 0),
              child: Row(
                children: [
                  AuthBackButton(onTap: _handleBack),
                  const SizedBox(width: 6),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child:
                                Container(height: 4, color: AuthColors.violet),
                          ),
                          Expanded(
                            child: Container(
                                height: 4, color: const Color(0xFFE2DCF3)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'What Are You Interested In?',
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                        letterSpacing: -0.6,
                        color: context.palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Choose a few topics to get personalized recommendations '
                      'for your feed and discover new communities.',
                      style: TextStyle(
                          fontSize: 14, height: 1.5, color: context.palette.textSecondary),
                    ),
                    const SizedBox(height: 22),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _topics.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 0.98,
                      ),
                      itemBuilder: (context, index) {
                        final topic = _topics[index];
                        final selected =
                            _selectedTopics.any((t) => t.id == topic.id);
                        return _InterestTile(
                          topic: topic,
                          selected: selected,
                          onTap: () => _toggleSelection(topic),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              padding: const EdgeInsets.fromLTRB(18, 10, 10, 10),
              decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: context.palette.border),
                boxShadow: authCardShadow,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${_selectedTopics.length} selected',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: context.palette.textPrimary,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 170,
                    height: 46,
                    child: ElevatedButton(
                      onPressed:
                          _selectedTopics.isEmpty ? null : _handleContinue,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AuthColors.violet,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: const Color(0xFFCFC4F2),
                        disabledForegroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(23),
                        ),
                      ),
                      child: const Text('Continue',
                          style: TextStyle(
                              fontSize: 14.5, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _handleBack() {
    if (widget.onContinue != null) {
      Navigator.of(context).pop();
    } else {
      context.go('/find-people');
    }
  }

  void _toggleSelection(InterestTopic topic) {
    final updated = List<InterestTopic>.from(_selectedTopics);
    final index = updated.indexWhere((t) => t.id == topic.id);
    final isSelecting = index < 0;

    if (!isSelecting) {
      updated.removeAt(index);
    } else {
      if (_selectedTopics.length >= widget.maxSelections) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Maximum ${widget.maxSelections} topics selected'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
      updated.add(topic);
    }

    setState(() {
      _selectedTopics
        ..clear()
        ..addAll(updated);
      _topics = _topics
          .map(
              (t) => t.id == topic.id ? t.copyWith(isSelected: isSelecting) : t)
          .toList();
    });

    widget.onSelectionChanged?.call(List<InterestTopic>.from(_selectedTopics));
  }

  Future<void> _handleContinue() async {
    if (_selectedTopics.isEmpty) return;
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null && uid.isNotEmpty) {
        await FirebaseFirestore.instance.collection('users').doc(uid).set({
          'interests': _selectedTopics.map((t) => t.id).toList(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } catch (_) {
      // Non-fatal in offline/preview flows.
    }
    if (!mounted) return;
    if (widget.onContinue != null) {
      widget.onContinue!();
      Navigator.of(context).pop(List<InterestTopic>.from(_selectedTopics));
    } else {
      context.go('/setup-complete');
    }
  }
}

class _InterestTile extends StatelessWidget {
  const _InterestTile({
    required this.topic,
    required this.selected,
    required this.onTap,
  });

  final InterestTopic topic;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          color: selected ? AuthColors.violet : context.palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AuthColors.violet : context.palette.border,
          ),
          boxShadow: selected ? authCardShadow : null,
        ),
        child: Stack(
          children: [
            if (selected)
              const Positioned(
                top: 7,
                right: 7,
                child: Icon(Icons.check_circle, size: 17, color: Colors.white),
              ),
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected
                          ? Colors.white.withValues(alpha: 0.18)
                          : context.palette.brand.withValues(alpha: 0.12),
                    ),
                    child: Center(
                      child: Text(
                        topic.icon,
                        style: const TextStyle(fontSize: 21),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    topic.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.2,
                      fontWeight: FontWeight.w600,
                      color: selected ? Colors.white : context.palette.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
