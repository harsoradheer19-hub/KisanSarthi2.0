import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_top_bar.dart';
import '../../core/widgets/section_heading.dart';
import '../../core/widgets/state_views.dart';
import '../../models/expert_request_model.dart';
import '../../providers/app_state.dart';
import 'request_submitted_screen.dart';

class _AttachedPhoto {
  final Uint8List bytes;
  final String filename;
  final String mimeType;
  _AttachedPhoto({required this.bytes, required this.filename, required this.mimeType});
}

class AskExpertScreen extends StatefulWidget {
  final AppState appState;
  final String? initialCrop;
  final String? initialProblem;
  final String? initialDescription;
  final bool showBackButton;

  const AskExpertScreen({
    super.key,
    required this.appState,
    this.initialCrop,
    this.initialProblem,
    this.initialDescription,
    this.showBackButton = false,
  });

  @override
  State<AskExpertScreen> createState() => _AskExpertScreenState();
}

class _AskExpertScreenState extends State<AskExpertScreen> {
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _villageCtrl;
  late final TextEditingController _descCtrl;

  String _state = 'Maharashtra';
  String _district = 'Nashik';
  String? _selectedCrop;
  String? _selectedProblem;
  final List<_AttachedPhoto> _photos = [];

  bool _submitting = false;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    final p = widget.appState.profile;
    _nameCtrl = TextEditingController(text: p?.fullName ?? '');
    final rawPhone = (p?.phone ?? '').replaceAll('+91', '').replaceAll(RegExp(r'\D'), '');
    _phoneCtrl = TextEditingController(text: rawPhone);
    _emailCtrl = TextEditingController(text: p?.email ?? '');
    _villageCtrl = TextEditingController(text: p?.village ?? '');
    _descCtrl = TextEditingController(text: widget.initialDescription ?? '');

    if (p != null && AppConstants.statesAndDistricts.containsKey(p.state)) {
      _state = p.state;
      final dList = AppConstants.statesAndDistricts[_state]!;
      _district = dList.contains(p.district) ? p.district : dList.first;
    }

    if (widget.initialCrop != null && AppConstants.crops.contains(widget.initialCrop)) {
      _selectedCrop = widget.initialCrop;
    }
    if (widget.initialProblem != null &&
        AppConstants.problemCategories.contains(widget.initialProblem)) {
      _selectedProblem = widget.initialProblem;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _villageCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final file = await _picker.pickImage(source: ImageSource.gallery, maxWidth: 1400, imageQuality: 80);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    final lower = file.name.toLowerCase();
    setState(() {
      _photos.add(_AttachedPhoto(
        bytes: bytes,
        filename: file.name,
        mimeType: lower.endsWith('.png') ? 'image/png' : 'image/jpeg',
      ));
    });
  }

  Future<void> _submitRequest() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedCrop == null || _selectedProblem == null) {
      setState(() => _errorMsg = 'Please select both Crop and Problem Category.');
      return;
    }

    setState(() {
      _submitting = true;
      _errorMsg = null;
    });
    try {
      final uploadedUrls = <String>[];
      for (final photo in _photos) {
        final url = await widget.appState.api.uploadExpertImage(
          imageBytes: photo.bytes,
          filename: photo.filename,
          mimeType: photo.mimeType,
        );
        uploadedUrls.add(url);
      }

      final created = await widget.appState.api.submitExpertRequest(
        fullName: _nameCtrl.text.trim(),
        phone: '+91${_phoneCtrl.text.trim()}',
        email: _emailCtrl.text.trim(),
        state: _state,
        district: _district,
        village: _villageCtrl.text.trim(),
        cropName: _selectedCrop!,
        problemCategory: _selectedProblem!,
        description: _descCtrl.text.trim(),
        imageUrls: uploadedUrls,
      );

      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => RequestSubmittedScreen(
            request: created,
            onBackToHome: () {
              widget.appState.setTab(0);
              Navigator.of(context).popUntil((route) => route.isFirst);
            },
          ),
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _errorMsg = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _openHistorySheet() async {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => FutureBuilder<List<ExpertRequestModel>>(
        future: widget.appState.api.listExpertRequests(),
        builder: (ctx, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const SizedBox(
              height: 200,
              child: Center(child: CircularProgressIndicator(color: AppColors.primaryGreen)),
            );
          }
          if (snap.hasError) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Text('Could not load requests: ${snap.error}'),
            );
          }
          final items = snap.data ?? [];
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('My Expert Requests', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                if (items.isEmpty)
                  const Text('You have not submitted any expert requests yet.',
                      style: TextStyle(color: AppColors.secondaryText))
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 300),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const Divider(),
                      itemBuilder: (_, idx) {
                        final req = items[idx];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text('${req.requestCode} • ${req.cropName}',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                          subtitle: Text('${req.problemCategory}\n${req.description}', maxLines: 2),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.lightGreen,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              req.status,
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.darkGreen),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final districts = AppConstants.statesAndDistricts[_state] ?? ['Other'];
    if (!districts.contains(_district)) _district = districts.first;

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SubPageAppBar(
            title: 'Ask an Expert',
            subtitle: 'Get guidance from agricultural professionals.',
            onBack: widget.showBackButton
                ? () => Navigator.of(context).pop()
                : () => widget.appState.setTab(0),
            trailing: TextButton(
              onPressed: _openHistorySheet,
              child: const Text('My Requests', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.darkGreen)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Info Banner
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.lightGreen,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.support_agent_rounded, color: AppColors.darkGreen, size: 36),
                        SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Need help with your crop?',
                                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Share your farming problem with us. Our agricultural experts will review your request and guide you.',
                                style: TextStyle(fontSize: 12, color: AppColors.primaryText, height: 1.3),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (_errorMsg != null) ...[
                    InfoBannerCard.error(title: 'Submission Error', message: _errorMsg!),
                    const SizedBox(height: 12),
                  ],

                  const SectionHeading(title: 'Your Details'),
                  const SizedBox(height: 10),
                  const Text('Full Name *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 5),
                  TextFormField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.person_rounded, size: 19),
                      hintText: 'Enter your full name',
                    ),
                    validator: (v) => (v == null || v.trim().length < 2) ? 'Full name is required' : null,
                  ),
                  const SizedBox(height: 10),

                  const Text('Mobile Number *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 5),
                  TextFormField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.smartphone_rounded, size: 19),
                      prefixText: '+91  ',
                      hintText: 'Enter your 10-digit mobile number',
                    ),
                    validator: (v) {
                      final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                      if (digits.length < 10) return 'Enter a valid 10-digit mobile number';
                      return null;
                    },
                  ),
                  const SizedBox(height: 10),

                  const Text('Email Address (Optional)', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 5),
                  TextFormField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.email_outlined, size: 19),
                      hintText: 'Enter your email address',
                    ),
                  ),
                  const SizedBox(height: 10),

                  const Text('Location', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _state,
                          isExpanded: true,
                          decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10)),
                          items: AppConstants.statesAndDistricts.keys
                              .map((s) => DropdownMenuItem(value: s, child: Text(s, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5))))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() {
                                _state = v;
                                _district = AppConstants.statesAndDistricts[v]!.first;
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _district,
                          isExpanded: true,
                          decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10)),
                          items: districts
                              .map((d) => DropdownMenuItem(value: d, child: Text(d, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5))))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _district = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextFormField(
                          controller: _villageCtrl,
                          style: const TextStyle(fontSize: 12.5),
                          decoration: const InputDecoration(
                            hintText: 'Village / City',
                            contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  const SectionHeading(title: 'Crop Details'),
                  const SizedBox(height: 10),
                  const Text('Select Crop *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 5),
                  DropdownButtonFormField<String>(
                    value: _selectedCrop,
                    hint: const Text('Choose a crop'),
                    decoration: const InputDecoration(prefixIcon: Icon(Icons.eco_rounded, color: AppColors.primaryGreen, size: 19)),
                    items: AppConstants.crops.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                    onChanged: (v) => setState(() => _selectedCrop = v),
                  ),
                  const SizedBox(height: 10),

                  const Text('Problem Category *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 5),
                  DropdownButtonFormField<String>(
                    value: _selectedProblem,
                    hint: const Text('Select problem category'),
                    decoration: const InputDecoration(prefixIcon: Icon(Icons.warning_amber_rounded, color: AppColors.darkGreen, size: 19)),
                    items: AppConstants.problemCategories
                        .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                        .toList(),
                    onChanged: (v) => setState(() => _selectedProblem = v),
                  ),
                  const SizedBox(height: 10),

                  const Text('Describe Your Problem *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 5),
                  TextFormField(
                    controller: _descCtrl,
                    maxLength: 500,
                    maxLines: 3,
                    decoration: const InputDecoration(hintText: 'Explain what is happening to your crop...'),
                    validator: (v) => (v == null || v.trim().length < 10)
                        ? 'Please describe the problem (minimum 10 characters)'
                        : null,
                  ),
                  const SizedBox(height: 8),

                  const Row(
                    children: [
                      Icon(Icons.camera_alt_rounded, size: 17, color: AppColors.primaryGreen),
                      SizedBox(width: 6),
                      Text('Add Crop Images (Optional)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                    ],
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Upload clear photos of affected leaves, stems or fruits.',
                    style: TextStyle(fontSize: 11.5, color: AppColors.secondaryText),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _pickPhoto,
                          icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                          label: const Text('Upload Image'),
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                      if (_photos.isNotEmpty) ...[
                        const SizedBox(width: 10),
                        SizedBox(
                          height: 48,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            shrinkWrap: true,
                            itemCount: _photos.length,
                            separatorBuilder: (_, __) => const SizedBox(width: 6),
                            itemBuilder: (_, idx) => Stack(
                              clipBehavior: Clip.none,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.memory(
                                    _photos[idx].bytes,
                                    width: 56,
                                    height: 48,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                Positioned(
                                  top: -6,
                                  right: -6,
                                  child: GestureDetector(
                                    onTap: () => setState(() => _photos.removeAt(idx)),
                                    child: Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: const BoxDecoration(
                                        color: AppColors.darkGreen,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(Icons.close_rounded, size: 12, color: Colors.white),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 18),

                  ElevatedButton(
                    onPressed: _submitting ? null : _submitRequest,
                    child: _submitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Text('Submit Request'),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Your information will only be used to provide agricultural assistance.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.5, color: AppColors.secondaryText),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
