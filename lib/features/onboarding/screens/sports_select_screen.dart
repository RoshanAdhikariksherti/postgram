import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/authentication/widgets/auth_ui.dart';
import 'package:postgram/features/onboarding/repositories/onboarding_preferences_repository.dart';

/// Lets the user pick their favorite sports to personalize feed & communities.
class SportsSelectScreen extends ConsumerStatefulWidget {
  const SportsSelectScreen({
    super.key,
    this.maxSelections = 5,
    this.onContinue,
  });

  final int maxSelections;
  final VoidCallback? onContinue;

  @override
  ConsumerState<SportsSelectScreen> createState() => _SportsSelectScreenState();
}

class _SportsSelectScreenState extends ConsumerState<SportsSelectScreen> {
  final Set<String> _selected = <String>{};
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSaved() async {
    try {
      final saved = await ref
          .read(onboardingPreferencesRepositoryProvider)
          .loadSelectedSports();
      if (!mounted) return;
      setState(() {
        _selected
          ..clear()
          ..addAll(saved.take(widget.maxSelections));
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toggle(String id) {
    setState(() {
      if (_selected.contains(id)) {
        _selected.remove(id);
      } else if (_selected.length < widget.maxSelections) {
        _selected.add(id);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text('You can select up to ${widget.maxSelections} sports.'),
          ),
        );
      }
    });
  }

  Future<void> _saveAndContinue() async {
    setState(() => _saving = true);
    try {
      await ref
          .read(onboardingPreferencesRepositoryProvider)
          .saveSelectedSports(_selected.toList());
      if (!mounted) return;
      if (widget.onContinue != null) {
        widget.onContinue!();
      } else {
        context.go('/roles-select');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save sports: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final q = _query.trim().toLowerCase();
    final sports = OnboardingPreferencesRepository.defaultSports.where((s) {
      return q.isEmpty ||
          s.name.toLowerCase().contains(q) ||
          s.description.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        elevation: 0,
        leading: AuthBackButton(
          onTap: () =>
              context.canPop() ? context.pop() : context.go('/home'),
        ),
        title: Text(
          'Select Sports',
          style: TextStyle(
            color: palette.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving
                ? null
                : () => widget.onContinue != null
                    ? widget.onContinue!()
                    : context.go('/roles-select'),
            child: const Text('Skip'),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pick up to ${widget.maxSelections} sports to follow match updates, reels, and fan groups.',
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 13.5,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _searchController,
                        onChanged: (v) => setState(() => _query = v),
                        decoration: InputDecoration(
                          hintText: 'Search sports...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          filled: true,
                          fillColor: palette.surface,
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: palette.border),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    itemCount: sports.length,
                    gridDelegate:
                        SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                    // Cards must fit their text at any system text scale;
                    // a fixed aspect ratio clips the name/description instead.
                    mainAxisExtent: MediaQuery.textScalerOf(context).scale(1) >
                            1.7
                        ? 210
                        : MediaQuery.textScalerOf(context).scale(1) > 1.2
                            ? 184
                            : 168,
                    ),
                    itemBuilder: (context, index) {
                      final sport = sports[index];
                      final isSelected = _selected.contains(sport.id);
                      return InkWell(
                        onTap: () => _toggle(sport.id),
                        borderRadius: BorderRadius.circular(16),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? palette.brand.withValues(alpha: 0.14)
                                : palette.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color:
                                  isSelected ? palette.brand : palette.border,
                              width: isSelected ? 2 : 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Icon(
                                    sport.icon,
                                    color: isSelected
                                        ? palette.brand
                                        : palette.textSecondary,
                                    size: 26,
                                  ),
                                  if (isSelected)
                                    Icon(
                                      Icons.check_circle_rounded,
                                      color: palette.brand,
                                      size: 20,
                                    ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              const Spacer(),
                              Text(
                                sport.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.textPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                sport.description,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton(
                        onPressed: _saving ? null : _saveAndContinue,
                        child: _saving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                _selected.isEmpty
                                    ? 'Continue'
                                    : 'Save ${_selected.length} Selected & Continue',
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
