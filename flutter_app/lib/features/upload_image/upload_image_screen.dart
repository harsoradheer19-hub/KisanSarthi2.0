import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_top_bar.dart';
import '../../core/widgets/section_heading.dart';
import '../../core/widgets/state_views.dart';
import '../../models/image_analysis_model.dart';
import '../../providers/app_state.dart';
import '../../services/api_client.dart';
import '../animations/ai_loading_overlay.dart';
import '../ask_expert/ask_expert_screen.dart';
import '../profile/profile_screen.dart';

class UploadImageScreen extends StatefulWidget {
  final AppState appState;
  const UploadImageScreen({super.key, required this.appState});

  @override
  State<UploadImageScreen> createState() => _UploadImageScreenState();
}

class _UploadImageScreenState extends State<UploadImageScreen> {
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _notesCtrl = TextEditingController();

  String _selectedCrop = 'Cotton';
  Uint8List? _imageBytes;
  String _filename = 'crop_photo.jpg';
  String _mimeType = 'image/jpeg';

  bool _isAnalysing = false;
  bool _cancelled = false;
  ImageAnalysisResult? _result;
  String? _errorTitle;
  String? _errorMessage;
  bool _isConfigError = false;

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final lower = file.name.toLowerCase();
      setState(() {
        _imageBytes = bytes;
        _filename = file.name;
        _mimeType = lower.endsWith('.png')
            ? 'image/png'
            : (lower.endsWith('.webp') ? 'image/webp' : 'image/jpeg');
        _result = null;
        _errorMessage = null;
      });
    } catch (e) {
      setState(() {
        _errorTitle = 'Image Selection Failed';
        _errorMessage = e.toString();
        _isConfigError = false;
      });
    }
  }

  Future<void> _analyseImage() async {
    if (_imageBytes == null) return;
    _cancelled = false;
    setState(() {
      _isAnalysing = true;
      _errorMessage = null;
      _isConfigError = false;
    });

    try {
      final res = await widget.appState.api.analyzeCropImage(
        cropName: _selectedCrop,
        imageBytes: _imageBytes!,
        filename: _filename,
        mimeType: _mimeType,
        notes: _notesCtrl.text.trim(),
      );
      if (!mounted || _cancelled) return;
      setState(() {
        _isAnalysing = false;
        _result = res;
      });
    } on ApiException catch (e) {
      if (!mounted || _cancelled) return;
      setState(() {
        _isAnalysing = false;
        _isConfigError = e.isConfigurationRequired;
        _errorTitle = e.isConfigurationRequired ? 'Gemini AI Configuration Required' : 'Image Analysis Failed';
        _errorMessage = e.message;
      });
    } catch (e) {
      if (!mounted || _cancelled) return;
      setState(() {
        _isAnalysing = false;
        _errorTitle = 'Error';
        _errorMessage = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              KisanBrandAppBar(
                onProfileTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => ProfileScreen(appState: widget.appState)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Upload Image',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryText,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Upload a clear photo of affected leaves, stems, or fruits for preliminary screening.',
                      style: TextStyle(fontSize: 13, color: AppColors.secondaryText),
                    ),
                    const SizedBox(height: 16),

                    // Text-only crop selector
                    const SectionHeading(title: 'Select Crop'),
                    const SizedBox(height: 10),
                    GridView.count(
                      crossAxisCount: 3,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 2.6,
                      children: AppConstants.crops.where((c) => c != 'Other').map((crop) {
                        final selected = _selectedCrop == crop;
                        return InkWell(
                          onTap: () => setState(() => _selectedCrop = crop),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: selected ? AppColors.lightGreen : AppColors.background,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: selected ? AppColors.primaryGreen : AppColors.border,
                                width: selected ? 1.5 : 1,
                              ),
                            ),
                            child: Text(
                              crop,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                color: selected ? AppColors.darkGreen : AppColors.primaryText,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: 18),
                    const SectionHeading(title: 'Crop Photo'),
                    const SizedBox(height: 10),

                    if (_imageBytes == null)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: const BoxDecoration(
                                color: AppColors.lightGreen,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.add_a_photo_outlined, color: AppColors.primaryGreen, size: 28),
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'Capture or select a well-lit photo',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Focus closely on the affected leaf or plant part.',
                              style: TextStyle(fontSize: 12, color: AppColors.secondaryText),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => _pickImage(ImageSource.camera),
                                    icon: const Icon(Icons.camera_alt_outlined, size: 18),
                                    label: const Text('Camera'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: () => _pickImage(ImageSource.gallery),
                                    icon: const Icon(Icons.photo_library_outlined, size: 18),
                                    label: const Text('Gallery'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.memory(
                                _imageBytes!,
                                height: 220,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => _pickImage(ImageSource.gallery),
                                    icon: const Icon(Icons.refresh_rounded, size: 18),
                                    label: const Text('Change Photo'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                IconButton(
                                  onPressed: () => setState(() {
                                    _imageBytes = null;
                                    _result = null;
                                  }),
                                  icon: const Icon(Icons.delete_outline_rounded, color: AppColors.errorRed),
                                  tooltip: 'Remove image',
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                    const SizedBox(height: 14),
                    TextField(
                      controller: _notesCtrl,
                      maxLength: 200,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        hintText: 'Optional notes (e.g. spots appeared after rain)...',
                      ),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      onPressed: (_imageBytes == null || _isAnalysing) ? null : _analyseImage,
                      icon: const Icon(Icons.biotech_outlined, size: 20),
                      label: const Text('Analyse Crop Image'),
                    ),

                    if (_errorMessage != null) ...[
                      const SizedBox(height: 14),
                      _isConfigError
                          ? InfoBannerCard.configurationRequired(
                              title: _errorTitle ?? 'Configuration Required',
                              message: _errorMessage!,
                              onRetry: _analyseImage,
                            )
                          : InfoBannerCard.error(
                              title: _errorTitle ?? 'Error',
                              message: _errorMessage!,
                              onRetry: _analyseImage,
                            ),
                    ],

                    if (_result != null) ...[
                      const SizedBox(height: 18),
                      _ImageAnalysisResultCard(
                        result: _result!,
                        onContactExpert: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => Scaffold(
                                body: SafeArea(
                                  child: AskExpertScreen(
                                    appState: widget.appState,
                                    initialCrop: _result!.cropName,
                                    initialProblem: 'Leaf Spots',
                                    initialDescription: _result!.observations.join(' '),
                                    showBackButton: true,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_isAnalysing)
          AiLoadingOverlay(
            message: 'Analysing your crop image...',
            onCancel: () => setState(() {
              _cancelled = true;
              _isAnalysing = false;
            }),
          ),
      ],
    );
  }
}

class _ImageAnalysisResultCard extends StatelessWidget {
  final ImageAnalysisResult result;
  final VoidCallback onContactExpert;

  const _ImageAnalysisResultCard({
    required this.result,
    required this.onContactExpert,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Uncertainty notice first
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.precautionBackground,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.warningOrange.withOpacity(0.35)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline_rounded, color: AppColors.warningOrange, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  result.uncertaintyNotice,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, height: 1.35),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _ResultListCard(
          title: 'Preliminary Visual Observations',
          icon: Icons.visibility_outlined,
          items: result.observations,
        ),
        const SizedBox(height: 10),
        _ResultListCard(
          title: 'Possible Symptoms',
          icon: Icons.eco_outlined,
          items: result.possibleSymptoms,
        ),
        const SizedBox(height: 10),
        _ResultListCard(
          title: 'Recommended Next Steps',
          icon: Icons.checklist_rounded,
          items: result.recommendedNextSteps,
          numbered: true,
        ),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: onContactExpert,
          icon: const Icon(Icons.support_agent_rounded, size: 18),
          label: const Text('Consult an Agricultural Expert'),
        ),
      ],
    );
  }
}

class _ResultListCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<String> items;
  final bool numbered;

  const _ResultListCard({
    required this.title,
    required this.icon,
    required this.items,
    this.numbered = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.primaryGreen, size: 20),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.primaryText),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...List.generate(items.length, (i) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    numbered ? '${i + 1}. ' : '•  ',
                    style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.darkGreen),
                  ),
                  Expanded(
                    child: Text(items[i], style: const TextStyle(fontSize: 13, height: 1.35)),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
