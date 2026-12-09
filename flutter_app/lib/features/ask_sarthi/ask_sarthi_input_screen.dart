import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_bottom_nav.dart';
import '../../core/widgets/app_top_bar.dart';
import '../../core/widgets/section_heading.dart';
import '../../core/widgets/state_views.dart';
import '../../providers/app_state.dart';
import '../../services/api_client.dart';
import '../animations/ai_loading_overlay.dart';
import '../profile/profile_screen.dart';
import 'farming_advisory_screen.dart';

class AskSarthiInputScreen extends StatefulWidget {
  final AppState appState;
  final String? initialCrop;

  const AskSarthiInputScreen({
    super.key,
    required this.appState,
    this.initialCrop,
  });

  @override
  State<AskSarthiInputScreen> createState() => _AskSarthiInputScreenState();
}

class _AskSarthiInputScreenState extends State<AskSarthiInputScreen> {
  String _selectedCrop = 'Cotton';
  final _customCropCtrl = TextEditingController();
  String _selectedProblem = 'Yellowing Leaves';
  String _selectedDuration = '4–7 Days';
  final _detailsCtrl = TextEditingController();

  bool _isGenerating = false;
  bool _requestCancelled = false;
  String? _errorTitle;
  String? _errorMessage;
  bool _isConfigError = false;

  static const Map<String, IconData> _problemIcons = {
    'Yellowing Leaves': Icons.eco_outlined,
    'Pest Attack': Icons.bug_report_outlined,
    'Leaf Spots': Icons.blur_on_rounded,
    'Poor Plant Growth': Icons.trending_down_rounded,
    'Wilting': Icons.water_drop_outlined,
    'Nutrient Deficiency': Icons.science_outlined,
    'Irrigation Problem': Icons.opacity_rounded,
    'Flower or Fruit Drop': Icons.local_florist_outlined,
    'Other Problem': Icons.more_horiz_rounded,
  };

  @override
  void initState() {
    super.initState();
    if (widget.initialCrop != null && widget.initialCrop!.isNotEmpty) {
      if (AppConstants.crops.contains(widget.initialCrop)) {
        _selectedCrop = widget.initialCrop!;
      } else {
        _selectedCrop = 'Other';
        _customCropCtrl.text = widget.initialCrop!;
      }
    }
  }

  @override
  void dispose() {
    _customCropCtrl.dispose();
    _detailsCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitQuestion() async {
    final effectiveCrop = _selectedCrop == 'Other'
        ? _customCropCtrl.text.trim()
        : _selectedCrop;
    if (effectiveCrop.isEmpty) {
      setState(() {
        _errorTitle = 'Crop Name Required';
        _errorMessage = 'Please enter your crop name under Other.';
        _isConfigError = false;
      });
      return;
    }

    _requestCancelled = false;
    setState(() {
      _isGenerating = true;
      _errorTitle = null;
      _errorMessage = null;
      _isConfigError = false;
    });

    try {
      final result = await widget.appState.api.askSarthi(
        crop: effectiveCrop,
        problem: _selectedProblem,
        duration: _selectedDuration,
        additionalDetails: _detailsCtrl.text.trim(),
        location: widget.appState.profile?.displayLocation,
        language: widget.appState.profile?.preferredLanguage ?? 'English',
      );
      if (!mounted || _requestCancelled) return;
      setState(() => _isGenerating = false);
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => FarmingAdvisoryScreen(
            appState: widget.appState,
            advisory: result,
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted || _requestCancelled) return;
      setState(() {
        _isGenerating = false;
        _isConfigError = e.isConfigurationRequired;
        _errorTitle = e.isConfigurationRequired ? 'Groq AI Configuration Required' : 'Could Not Generate Advisory';
        _errorMessage = e.message;
      });
    } catch (e) {
      if (!mounted || _requestCancelled) return;
      setState(() {
        _isGenerating = false;
        _isConfigError = false;
        _errorTitle = 'Request Failed';
        _errorMessage = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.secondaryBackground,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                SubPageAppBar(
                  title: 'Ask Sarthi',
                  subtitle: 'Your farming assistant',
                  onProfileTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => ProfileScreen(appState: widget.appState)),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Intro Banner
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.lightGreen,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 46,
                                height: 46,
                                decoration: const BoxDecoration(
                                  color: AppColors.background,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.smart_toy_rounded, color: AppColors.primaryGreen, size: 28),
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'How can I help your crop today?',
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primaryText,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      'Select your crop and describe the problem to get personalised farming guidance.',
                                      style: TextStyle(fontSize: 12, color: AppColors.secondaryText, height: 1.3),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        if (_errorMessage != null) ...[
                          _isConfigError
                              ? InfoBannerCard.configurationRequired(
                                  title: _errorTitle ?? 'Configuration Required',
                                  message: _errorMessage!,
                                  onRetry: _submitQuestion,
                                )
                              : InfoBannerCard.error(
                                  title: _errorTitle ?? 'Error',
                                  message: _errorMessage!,
                                  onRetry: _submitQuestion,
                                ),
                          const SizedBox(height: 14),
                        ],

                        // Stage 1A: Text-only Crop Selector (strictly NO crop images)
                        const SectionHeading(title: 'Select Your Crop'),
                        const SizedBox(height: 10),
                        GridView.count(
                          crossAxisCount: 3,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 2.55,
                          children: AppConstants.crops
                              .where((c) => c != 'Other')
                              .map((crop) => _TextCropChip(
                                    label: crop,
                                    selected: _selectedCrop == crop,
                                    onTap: () => setState(() => _selectedCrop = crop),
                                  ))
                              .toList(),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          height: 42,
                          child: _TextCropChip(
                            label: 'Other',
                            selected: _selectedCrop == 'Other',
                            onTap: () => setState(() => _selectedCrop = 'Other'),
                          ),
                        ),
                        if (_selectedCrop == 'Other') ...[
                          const SizedBox(height: 10),
                          TextField(
                            controller: _customCropCtrl,
                            decoration: const InputDecoration(hintText: 'Enter crop name (e.g. Chilli, Mustard)'),
                          ),
                        ],

                        const SizedBox(height: 18),
                        const SectionHeading(title: 'What problem are you facing?'),
                        const SizedBox(height: 10),
                        GridView.count(
                          crossAxisCount: 3,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 1.55,
                          children: AppConstants.problemCategories.map((problem) {
                            final selected = _selectedProblem == problem;
                            return InkWell(
                              onTap: () => setState(() => _selectedProblem = problem),
                              borderRadius: BorderRadius.circular(12),
                              child: Stack(
                                children: [
                                  Container(
                                    width: double.infinity,
                                    height: double.infinity,
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: selected ? AppColors.lightGreen : AppColors.background,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: selected ? AppColors.primaryGreen : AppColors.border,
                                        width: selected ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          _problemIcons[problem] ?? Icons.help_outline_rounded,
                                          size: 16,
                                          color: selected ? AppColors.darkGreen : AppColors.primaryGreen,
                                        ),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            problem,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                              color: AppColors.primaryText,
                                              height: 1.15,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (selected)
                                    const Positioned(
                                      top: 4,
                                      right: 4,
                                      child: Icon(Icons.check_circle_rounded, size: 15, color: AppColors.primaryGreen),
                                    ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),

                        const SizedBox(height: 18),
                        const SectionHeading(title: 'How long have you noticed this problem?'),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: AppConstants.durations.map((dur) {
                            final selected = _selectedDuration == dur;
                            return InkWell(
                              onTap: () => setState(() => _selectedDuration = dur),
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                decoration: BoxDecoration(
                                  color: selected ? AppColors.lightGreen : AppColors.background,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: selected ? AppColors.primaryGreen : AppColors.border,
                                    width: selected ? 1.5 : 1,
                                  ),
                                ),
                                child: Text(
                                  dur,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                    color: selected ? AppColors.darkGreen : AppColors.primaryText,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),

                        const SizedBox(height: 18),
                        const Text(
                          'Any other details? (Optional)',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryText,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _detailsCtrl,
                          maxLength: 200,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            hintText: 'Tell us more about the symptoms...',
                          ),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: _isGenerating ? null : _submitQuestion,
                          child: const Text('Get Farming Advice'),
                        ),
                        const SizedBox(height: 10),
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.info_outline_rounded, size: 14, color: AppColors.primaryGreen),
                            SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Advice is based on the information you provide and available agricultural references.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 11.5, color: AppColors.secondaryText),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (_isGenerating)
              AiLoadingOverlay(
                message: 'Understanding your farming problem...',
                onCancel: () => setState(() {
                  _requestCancelled = true;
                  _isGenerating = false;
                }),
              ),
          ],
        ),
      ),
      bottomNavigationBar: KisanBottomNav(
        currentIndex: widget.appState.currentTabIndex,
        onTap: (idx) {
          widget.appState.setTab(idx);
          Navigator.of(context).popUntil((route) => route.isFirst);
        },
      ),
    );
  }
}

class _TextCropChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _TextCropChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        children: [
          Container(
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
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? AppColors.darkGreen : AppColors.primaryText,
              ),
            ),
          ),
          if (selected)
            const Positioned(
              top: 4,
              right: 4,
              child: Icon(Icons.check_circle_rounded, size: 15, color: AppColors.primaryGreen),
            ),
        ],
      ),
    );
  }
}
