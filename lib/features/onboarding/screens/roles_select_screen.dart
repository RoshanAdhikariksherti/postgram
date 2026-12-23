import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/features/authentication/widgets/auth_ui.dart';
import 'package:postgram/features/onboarding/repositories/onboarding_preferences_repository.dart';

/// Lets the user choose their creator/community roles on Postgram.
class RolesSelectScreen extends ConsumerStatefulWidget {
  const RolesSelectScreen({
    super.key,
    this.maxSelections = 3,
    this.onContinue,
  });

  final int maxSelections;
  final VoidCallback? onContinue;

  @override
  ConsumerState<RolesSelectScreen> createState() => _RolesSelectScreenState();
}

class _RolesSelectScreenState extends ConsumerState<RolesSelectScreen> {
  final Set<String> _selected = <String>{};
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    try {
      final saved = await ref
          .read(onboardingPreferencesRepositoryProvider)
          .loadSelectedRoles();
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
            content: Text('Select up to ${widget.maxSelections} roles.'),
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
          .saveSelectedRoles(_selected.toList());
      if (!mounted) return;
      if (widget.onContinue != null) {
        widget.onContinue!();
      } else {
        context.go('/home');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save roles: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final roles = OnboardingPreferencesRepository.defaultRoles;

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
          'Select Your Roles',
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
                    : context.go('/home'),
            child: const Text('Skip'),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: Text(
                    'Choose up to ${widget.maxSelections} roles that best describe how you use Postgram.',
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 13.5,
                      height: 1.4,
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    itemCount: roles.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final role = roles[index];
                      final isSelected = _selected.contains(role.id);
                      return InkWell(
                        onTap: () => _toggle(role.id),
                        borderRadius: BorderRadius.circular(14),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? palette.brand.withValues(alpha: 0.12)
                                : palette.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color:
                                  isSelected ? palette.brand : palette.border,
                              width: isSelected ? 2 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: palette.brand.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  role.icon,
                                  color: palette.brand,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      role.name,
                                      style: TextStyle(
                                        color: palette.textPrimary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14.5,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      role.description,
                                      style: TextStyle(
                                        color: palette.textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                isSelected
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                color: isSelected
                                    ? palette.brand
                                    : palette.textMuted,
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
                                    : 'Save ${_selected.length} Roles & Continue',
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
