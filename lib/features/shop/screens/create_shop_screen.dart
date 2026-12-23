import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:postgram/core/effects/feedback_effects.dart';
import 'package:postgram/core/services/storage/media_compression_service.dart';
import 'package:postgram/core/theme/design_tokens.dart';
import 'package:postgram/core/widgets/media_size_guard.dart';
import 'package:postgram/features/shop/models/shop_models.dart';
import 'package:postgram/features/shop/providers/shop_providers.dart';

class CreateShopScreen extends ConsumerStatefulWidget {
  const CreateShopScreen({super.key});

  @override
  ConsumerState<CreateShopScreen> createState() => _CreateShopScreenState();
}

class _CreateShopScreenState extends ConsumerState<CreateShopScreen> {
  int _step = 0;
  String _type = 'digital';
  String _category = kShopGlobalCategories.first;

  final _nameCtrl = TextEditingController();
  final _handleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _latCtrl = TextEditingController();
  final _lngCtrl = TextEditingController();
  final _hoursCtrl = TextEditingController(text: '9:00 AM - 7:00 PM');
  final _policiesCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _websiteCtrl = TextEditingController();
  final _instaCtrl = TextEditingController();

  Uint8List? _logoBytes;
  Uint8List? _coverBytes;
  bool _checkingHandle = false;
  bool? _handleAvailable;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _handleCtrl.dispose();
    _descCtrl.dispose();
    _addressCtrl.dispose();
    _latCtrl.dispose();
    _lngCtrl.dispose();
    _hoursCtrl.dispose();
    _policiesCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _websiteCtrl.dispose();
    _instaCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage({required bool isLogo}) async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;
    if (rejectOversizedMedia(
      context,
      picked,
      maxBytes: MediaSizeLimits.postMaxImageBytes,
      mediaLabel: isLogo ? 'shop logo' : 'shop cover',
    )) {
      return;
    }
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    setState(() {
      if (isLogo) {
        _logoBytes = bytes;
      } else {
        _coverBytes = bytes;
      }
    });
  }

  Future<void> _checkHandle() async {
    setState(() {
      _checkingHandle = true;
      _handleAvailable = null;
    });
    try {
      final ok = await ref
          .read(shopRepositoryProvider)
          .isHandleAvailable(_handleCtrl.text);
      if (!mounted) return;
      setState(() => _handleAvailable = ok);
    } catch (_) {
      if (mounted) setState(() => _handleAvailable = null);
    } finally {
      if (mounted) setState(() => _checkingHandle = false);
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final name = _nameCtrl.text.trim();
    final handle = _handleCtrl.text.trim();
    if (name.length < 2) {
      setState(() {
        _error = 'Shop name must be at least 2 characters.';
        _step = 1;
      });
      return;
    }
    if (handle.length < 3) {
      setState(() {
        _error = 'Handle must be at least 3 characters.';
        _step = 1;
      });
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final social = <String, String>{};
      if (_instaCtrl.text.trim().isNotEmpty) {
        social['instagram'] = _instaCtrl.text.trim();
      }
      final shop = await ref.read(shopRepositoryProvider).createShop(
            name: name,
            handle: handle,
            type: _type,
            category: _category,
            description: _descCtrl.text,
            address: _addressCtrl.text,
            lat: double.tryParse(_latCtrl.text.trim()),
            lng: double.tryParse(_lngCtrl.text.trim()),
            openingHours: _hoursCtrl.text,
            contactPhone: _phoneCtrl.text,
            contactEmail: _emailCtrl.text,
            website: _websiteCtrl.text,
            socialLinks: social,
            policies: _policiesCtrl.text,
            logoBytes: _logoBytes,
            coverBytes: _coverBytes,
          );
      if (!mounted) return;
      ref.read(activeShopIdProvider.notifier).state = shop.id;
      AnimatedToast.show(
        context,
        message: 'Shop "${shop.name}" created!',
        tone: ToastTone.success,
      );
      context.go('/shops/${shop.id}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      appBar: AppBar(title: const Text('Create Shop')),
      body: Column(
        children: [
          if (_error != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              color: palette.negative.withValues(alpha: 0.12),
              child: Text(
                _error!,
                style: TextStyle(color: palette.negative, fontSize: 12.5),
              ),
            ),
          Expanded(
            child: Stepper(
              currentStep: _step,
              onStepTapped: (i) => setState(() => _step = i),
              onStepContinue: () {
                if (_step < 4) {
                  setState(() => _step++);
                } else {
                  _submit();
                }
              },
              onStepCancel: () {
                if (_step > 0) setState(() => _step--);
              },
              controlsBuilder: (context, details) => Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  children: [
                    FilledButton(
                      onPressed: _submitting ? null : details.onStepContinue,
                      child: _submitting && _step == 4
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(_step == 4 ? 'Launch Shop' : 'Continue'),
                    ),
                    if (_step > 0) ...[
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: details.onStepCancel,
                        child: const Text('Back'),
                      ),
                    ],
                  ],
                ),
              ),
              steps: [
                Step(
                  title: const Text('Shop Type'),
                  isActive: _step >= 0,
                  content: Column(
                    children: [
                      _TypeOption(
                        selected: _type == 'digital',
                        icon: Icons.language_rounded,
                        title: 'Digital Shop',
                        subtitle:
                            'Online-only storefront. Sell digital or shippable items organized by category.',
                        onTap: () => setState(() => _type = 'digital'),
                      ),
                      const SizedBox(height: 10),
                      _TypeOption(
                        selected: _type == 'physical',
                        icon: Icons.storefront_rounded,
                        title: 'Physical Shop',
                        subtitle:
                            'Real-world store with address, map coordinates, opening hours & local discovery.',
                        onTap: () => setState(() => _type = 'physical'),
                      ),
                    ],
                  ),
                ),
                Step(
                  title: const Text('Identity'),
                  isActive: _step >= 1,
                  content: Column(
                    children: [
                      TextField(
                        controller: _nameCtrl,
                        maxLength: 80,
                        decoration: const InputDecoration(
                          labelText: 'Shop Name',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _handleCtrl,
                              maxLength: 30,
                              onChanged: (_) =>
                                  setState(() => _handleAvailable = null),
                              decoration: InputDecoration(
                                labelText: 'Unique Handle',
                                prefixText: '@',
                                border: const OutlineInputBorder(),
                                helperText: _handleAvailable == null
                                    ? 'e.g. urban.studio'
                                    : (_handleAvailable!
                                        ? 'Handle is available'
                                        : 'Handle is already taken'),
                                helperStyle: TextStyle(
                                  color: _handleAvailable == null
                                      ? null
                                      : (_handleAvailable!
                                          ? Colors.green
                                          : palette.negative),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: _checkingHandle ? null : _checkHandle,
                            child: Text(_checkingHandle ? '...' : 'Check'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        initialValue: _category,
                        decoration: const InputDecoration(
                          labelText: 'Primary Category',
                          border: OutlineInputBorder(),
                        ),
                        items: kShopGlobalCategories
                            .map((c) =>
                                DropdownMenuItem(value: c, child: Text(c)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _category = v);
                        },
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _descCtrl,
                        maxLines: 3,
                        maxLength: 500,
                        decoration: const InputDecoration(
                          labelText: 'Description',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
                Step(
                  title: const Text('Branding'),
                  isActive: _step >= 2,
                  content: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_coverBytes != null)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.memory(
                            _coverBytes!,
                            height: 110,
                            fit: BoxFit.cover,
                          ),
                        ),
                      OutlinedButton.icon(
                        onPressed: () => _pickImage(isLogo: false),
                        icon: const Icon(Icons.panorama_outlined),
                        label: Text(_coverBytes == null
                            ? 'Upload Cover Banner'
                            : 'Change Cover Banner'),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          if (_logoBytes != null) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.memory(
                                _logoBytes!,
                                width: 54,
                                height: 54,
                                fit: BoxFit.cover,
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _pickImage(isLogo: true),
                              icon: const Icon(Icons.add_photo_alternate_outlined),
                              label: Text(_logoBytes == null
                                  ? 'Upload Shop Logo'
                                  : 'Change Shop Logo'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Step(
                  title: Text(_type == 'physical'
                      ? 'Location & Hours'
                      : 'Store Policies'),
                  isActive: _step >= 3,
                  content: Column(
                    children: [
                      if (_type == 'physical') ...[
                        TextField(
                          controller: _addressCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Street Address',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _latCtrl,
                                keyboardType: const TextInputType
                                    .numberWithOptions(
                                  decimal: true,
                                  signed: true,
                                ),
                                decoration: const InputDecoration(
                                  labelText: 'Latitude',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _lngCtrl,
                                keyboardType: const TextInputType
                                    .numberWithOptions(
                                  decimal: true,
                                  signed: true,
                                ),
                                decoration: const InputDecoration(
                                  labelText: 'Longitude',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _hoursCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Opening Hours',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      TextField(
                        controller: _policiesCtrl,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Delivery / Refund Policies',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
                Step(
                  title: const Text('Contact & Social'),
                  isActive: _step >= 4,
                  content: Column(
                    children: [
                      TextField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Phone / WhatsApp',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Contact Email',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _websiteCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Website URL',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _instaCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Instagram / Social Handle',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TypeOption extends StatelessWidget {
  const _TypeOption({
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? palette.brand : palette.border,
            width: selected ? 2 : 1,
          ),
          color: selected ? palette.brandSoft : palette.surface,
        ),
        child: Row(
          children: [
            Icon(icon, color: palette.brand, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              Icon(Icons.check_circle_rounded, color: palette.brand),
          ],
        ),
      ),
    );
  }
}
