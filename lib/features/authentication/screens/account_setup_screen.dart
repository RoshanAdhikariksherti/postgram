import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/authentication/widgets/auth_ui.dart';
import 'package:postgram/features/profiles/repositories/profile_repository.dart';
import 'package:postgram/core/theme/design_tokens.dart';

/// Account setup, step 1 of 3. Collects the identity details that personalize
/// the profile before the username and interest steps.
class AccountSetupScreen extends ConsumerStatefulWidget {
  const AccountSetupScreen({super.key, this.displayName});

  final String? displayName;

  @override
  ConsumerState<AccountSetupScreen> createState() => _AccountSetupScreenState();
}

class _AccountSetupScreenState extends ConsumerState<AccountSetupScreen> {
  static const List<String> _countries = [
    'United States',
    'United Kingdom',
    'Canada',
    'Australia',
    'India',
    'Nepal',
    'United Arab Emirates',
    'Germany',
    'France',
    'Japan',
    'Brazil',
    'Other',
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _fullNameController;
  final _phoneController = TextEditingController();

  DateTime? _selectedDate;
  String _selectedCountry = 'United States';
  String? _selectedGender = 'Female';
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _fullNameController = TextEditingController(text: widget.displayName ?? '');
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_fullNameController.text.isNotEmpty) return;
    try {
      final extra = GoRouterState.of(context).extra;
      if (extra is Map) {
        final displayName = extra['displayName'];
        if (displayName is String && displayName.trim().isNotEmpty) {
          _fullNameController.text = displayName.trim();
        }
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime(2000),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(
            context,
          ).colorScheme.copyWith(primary: context.palette.brand),
        ),
        child: child!,
      ),
    );
    if (!mounted || picked == null) return;
    setState(() => _selectedDate = picked);
  }

  Future<void> _handleSubmit() async {
    if (_isLoading || !(_formKey.currentState?.validate() ?? false)) return;
    final displayName = _fullNameController.text.trim();
    final user = ref.read(authRepositoryProvider).currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Your session expired. Please sign in again.'),
          backgroundColor: context.palette.negative,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final profileRepository = ref.read(profileRepositoryProvider);
      await profileRepository.updateOnboardingDisplayName(
        uid: user.uid,
        displayName: displayName,
      );
      await profileRepository.updateOnboardingDetails(
        uid: user.uid,
        dateOfBirth: _selectedDate,
        gender: _selectedGender,
        phoneNumber: _phoneController.text,
        country: _selectedCountry,
      );
      if (!mounted) return;
      context.pushReplacement(
        '/choose-username',
        extra: {'displayName': displayName},
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not save your details: $e'),
            backgroundColor: context.palette.negative,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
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
              padding: const EdgeInsets.fromLTRB(12, 4, 18, 0),
              child: Row(
                children: [
                  AuthBackButton(onTap: () => context.pop()),
                  Expanded(
                    child: Text(
                      'Step 1 of 3',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: context.palette.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 34),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Row(
                children: [
                  Expanded(child: _stepSegment(filled: true)),
                  const SizedBox(width: 6),
                  Expanded(child: _stepSegment(filled: false)),
                  const SizedBox(width: 6),
                  Expanded(child: _stepSegment(filled: false)),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Let's Set Up Your Account",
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
                      'Welcome to Postgram! Fill in your details to get started '
                      'connecting with friends.',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: context.palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 22),
                    AuthCard(
                      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AuthField(
                              label: 'Full Name',
                              controller: _fullNameController,
                              hintText: 'e.g., Alex Johnson',
                              textInputAction: TextInputAction.next,
                              validator: (v) => v == null || v.trim().isEmpty
                                  ? 'Full name is required'
                                  : null,
                            ),
                            const SizedBox(height: 16),
                            const _FieldLabel('Date of Birth'),
                            const SizedBox(height: 7),
                            _DateField(date: _selectedDate, onTap: _selectDate),
                            const SizedBox(height: 16),
                            const _FieldLabel('Phone Number (Optional)'),
                            const SizedBox(height: 7),
                            AuthField(
                              label: '',
                              controller: _phoneController,
                              hintText: 'Phone Number',
                              keyboardType: TextInputType.phone,
                              prefix: Padding(
                                padding: const EdgeInsets.only(
                                  left: 12,
                                  right: 8,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text(
                                      '\u{1F1FA}\u{1F1F8}',
                                      style: TextStyle(fontSize: 16),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      '+1',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: context.palette.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    Icon(
                                      Icons.arrow_drop_down,
                                      size: 16,
                                      color: context.palette.textSecondary,
                                    ),
                                    const SizedBox(width: 8),
                                    SizedBox(
                                      height: 18,
                                      child: VerticalDivider(
                                        color: context.palette.border,
                                        width: 1,
                                        thickness: 1,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            const _FieldLabel('Country'),
                            const SizedBox(height: 7),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              decoration: BoxDecoration(
                                color: context.palette.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: context.palette.border,
                                ),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: _selectedCountry,
                                  isExpanded: true,
                                  icon: Icon(
                                    Icons.keyboard_arrow_down,
                                    color: context.palette.textSecondary,
                                  ),
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    color: context.palette.textPrimary,
                                  ),
                                  items: _countries
                                      .map(
                                        (c) => DropdownMenuItem(
                                          value: c,
                                          child: Text(c),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) {
                                    if (v == null) return;
                                    setState(() => _selectedCountry = v);
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            const _FieldLabel('Gender'),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 18,
                              runSpacing: 8,
                              children: [
                                _genderOption('Female'),
                                _genderOption('Male'),
                                _genderOption('Custom', hasInfo: true),
                              ],
                            ),
                            const SizedBox(height: 24),
                            AuthPrimaryButton(
                              label: 'Continue',
                              loading: _isLoading,
                              onPressed: _handleSubmit,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepSegment({required bool filled}) => Container(
    height: 4,
    decoration: BoxDecoration(
      color: filled ? context.palette.brand : context.palette.border,
      borderRadius: BorderRadius.circular(3),
    ),
  );

  Widget _genderOption(String label, {bool hasInfo = false}) {
    final selected = _selectedGender == label;
    return InkWell(
      onTap: () => setState(() => _selectedGender = label),
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected
                      ? context.palette.brand
                      : context.palette.textMuted,
                  width: 2,
                ),
              ),
              child: selected
                  ? Center(
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: context.palette.brand,
                        ),
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                color: context.palette.textPrimary,
              ),
            ),
            if (hasInfo) ...[
              const SizedBox(width: 4),
              Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: context.palette.textSecondary,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: context.palette.textPrimary,
    ),
  );
}

class _DateField extends StatelessWidget {
  const _DateField({required this.date, required this.onTap});
  final DateTime? date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: context.palette.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.palette.border),
        ),
        child: Row(
          children: [
            Text(
              date == null
                  ? 'Select date'
                  : DateFormat('MMM dd, yyyy').format(date!),
              style: TextStyle(
                fontSize: 14.5,
                color: date == null
                    ? context.palette.textMuted
                    : context.palette.textPrimary,
              ),
            ),
            const Spacer(),
            Icon(
              Icons.calendar_today_outlined,
              size: 18,
              color: context.palette.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
