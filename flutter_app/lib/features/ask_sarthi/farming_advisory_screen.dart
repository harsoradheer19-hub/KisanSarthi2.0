import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_bottom_nav.dart';
import '../../core/widgets/app_top_bar.dart';
import '../../core/widgets/visual_thumbnails.dart';
import '../../models/advisory_model.dart';
import '../../providers/app_state.dart';
import '../ask_expert/ask_expert_screen.dart';
import 'helpful_products_screen.dart';

/// Ask Sarthi Stage 2: Structured Farming Advisory
class FarmingAdvisoryScreen extends StatelessWidget {
  final AppState appState;
  final AdvisoryResult advisory;

  const FarmingAdvisoryScreen({
    super.key,
    required this.appState,
    required this.advisory,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.secondaryBackground,
      body: SafeArea(
        child: Column(
          children: [
            const SubPageAppBar(title: 'Farming Advisory'),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header Assistant Card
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
                            width: 44,
                            height: 44,
                            decoration: const BoxDecoration(
                              color: AppColors.background,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.smart_toy_rounded, color: AppColors.primaryGreen, size: 26),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  advisory.crop,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primaryText,
                                  ),
                                ),
                                const Text(
                                  'Your farming assistant is here to help!',
                                  style: TextStyle(fontSize: 12.5, color: AppColors.secondaryText),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Summary Card with Edit Details
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              CropThumbnail(cropName: advisory.crop, size: 58),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _SummaryRow(label: 'Crop', value: advisory.crop),
                                    const SizedBox(height: 2),
                                    _SummaryRow(label: 'Problem', value: advisory.problem),
                                    const SizedBox(height: 2),
                                    _SummaryRow(label: 'Duration', value: advisory.duration),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: () => Navigator.of(context).pop(),
                              icon: const Icon(Icons.edit_outlined, size: 15),
                              label: const Text('Edit Details'),
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.darkGreen,
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                minimumSize: const Size(0, 28),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Green Banner Header
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: const BoxDecoration(
                        color: AppColors.primaryGreen,
                        borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
                      ),
                      child: const Text(
                        "Here's what you should know",
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),

                    // Possible Causes Card
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: const BoxDecoration(
                        color: AppColors.background,
                        border: Border(
                          left: BorderSide(color: AppColors.border),
                          right: BorderSide(color: AppColors.border),
                          bottom: BorderSide(color: AppColors.border),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              CircleAvatar(
                                radius: 13,
                                backgroundColor: AppColors.primaryGreen,
                                child: Icon(Icons.eco_rounded, color: Colors.white, size: 15),
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Possible Causes',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryText,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ...advisory.possibleCauses.map(
                            (cause) => Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('•  ', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.darkGreen)),
                                  Expanded(
                                    child: Text(cause, style: const TextStyle(fontSize: 13.5, height: 1.35)),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '(${advisory.disclaimer})',
                            style: const TextStyle(fontSize: 12, color: AppColors.secondaryText, fontStyle: FontStyle.italic),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Recommended Actions Card
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              CircleAvatar(
                                radius: 13,
                                backgroundColor: AppColors.primaryGreen,
                                child: Icon(Icons.check_rounded, color: Colors.white, size: 16),
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Recommended Actions',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryText,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ...List.generate(advisory.recommendedActions.length, (i) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 20,
                                    height: 20,
                                    alignment: Alignment.center,
                                    decoration: const BoxDecoration(
                                      color: AppColors.primaryGreen,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Text(
                                      '${i + 1}',
                                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      advisory.recommendedActions[i],
                                      style: const TextStyle(fontSize: 13.5, height: 1.35),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Precautions Card (subtle cream/amber)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.precautionBackground,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.warningOrange.withOpacity(0.3)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.warning_rounded, color: AppColors.warningOrange, size: 24),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Precautions',
                                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.primaryText),
                                ),
                                const SizedBox(height: 4),
                                Text(advisory.precautions, style: const TextStyle(fontSize: 13, height: 1.35)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // When to Contact an Expert Card
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.lightGreen.withOpacity(0.55),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.support_agent_rounded, color: AppColors.darkGreen, size: 24),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'When to Contact an Expert',
                                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.primaryText),
                                ),
                                const SizedBox(height: 4),
                                Text(advisory.whenToContactExpert, style: const TextStyle(fontSize: 13, height: 1.35)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (advisory.sourceReferences.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        'References: ${advisory.sourceReferences.join(' • ')}',
                        style: const TextStyle(fontSize: 11.5, color: AppColors.secondaryText),
                      ),
                    ],

                    const SizedBox(height: 14),
                    // Stage 3 CTA: Products That May Help
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => HelpfulProductsScreen(
                              appState: appState,
                              cropName: advisory.crop,
                              products: advisory.recommendedProducts,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.shopping_bag_outlined, size: 18),
                      label: const Text('Products That May Help →'),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Ask Another Question'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => Scaffold(
                                    body: SafeArea(
                                      child: AskExpertScreen(
                                        appState: appState,
                                        initialCrop: advisory.crop,
                                        initialProblem: advisory.problem,
                                        showBackButton: true,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                            child: const Text('Contact an Expert'),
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
      ),
      bottomNavigationBar: KisanBottomNav(
        currentIndex: appState.currentTabIndex,
        onTap: (idx) {
          appState.setTab(idx);
          Navigator.of(context).popUntil((route) => route.isFirst);
        },
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  const _SummaryRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: const TextStyle(fontSize: 12.5, color: AppColors.primaryText),
        children: [
          TextSpan(text: '$label: ', style: const TextStyle(color: AppColors.secondaryText)),
          TextSpan(text: value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
