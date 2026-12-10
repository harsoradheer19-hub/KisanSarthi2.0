import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_top_bar.dart';
import '../../core/widgets/section_heading.dart';
import '../../core/widgets/state_views.dart';
import '../../core/widgets/visual_thumbnails.dart';
import '../../models/crop_model.dart';
import '../../models/expert_request_model.dart';
import '../../providers/app_state.dart';
import '../ask_expert/expert_request_detail_sheet.dart';
import '../profile/profile_screen.dart';
import 'crop_analytics_screen.dart';

class YourCropScreen extends StatefulWidget {
  final AppState appState;
  const YourCropScreen({super.key, required this.appState});

  @override
  State<YourCropScreen> createState() => _YourCropScreenState();
}

class _YourCropScreenState extends State<YourCropScreen> {
  List<Map<String, dynamic>> _activities = [];
  List<ExpertRequestModel> _expertRequests = [];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.appState.refreshCrops();
      final results = await Future.wait<dynamic>([
        widget.appState.api.getRecentActivity(),
        widget.appState.api.listExpertRequests().catchError((_) => <ExpertRequestModel>[]),
      ]);
      _activities = results[0] as List<Map<String, dynamic>>;
      _expertRequests = results[1] as List<ExpertRequestModel>;
    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openAddCropSheet() async {
    String cropName = AppConstants.registeredCropChoices.first;
    final profile = widget.appState.profile;
    String state = AppConstants.statesAndDistricts.containsKey(profile?.state)
        ? profile!.state
        : 'Maharashtra';
    String district = AppConstants.statesAndDistricts[state]!.contains(profile?.district)
        ? profile!.district
        : AppConstants.statesAndDistricts[state]!.first;
    DateTime sowingDate = DateTime.now().subtract(const Duration(days: 30));
    final notesCtrl = TextEditingController();
    bool saving = false;
    String? sheetError;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final districts = AppConstants.statesAndDistricts[state] ?? ['Other'];
          if (!districts.contains(district)) district = districts.first;

          return Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              18,
              18,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Add New Crop',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.primaryText),
                  ),
                  const SizedBox(height: 14),
                  if (sheetError != null) ...[
                    Text(sheetError!, style: const TextStyle(color: AppColors.errorRed, fontSize: 12.5)),
                    const SizedBox(height: 8),
                  ],
                  DropdownButtonFormField<String>(
                    value: cropName,
                    decoration: const InputDecoration(labelText: 'Crop Name'),
                    items: AppConstants.registeredCropChoices
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setSheetState(() => cropName = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: state,
                    decoration: const InputDecoration(labelText: 'State'),
                    items: AppConstants.statesAndDistricts.keys
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setSheetState(() {
                          state = v;
                          district = AppConstants.statesAndDistricts[v]!.first;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: district,
                    decoration: const InputDecoration(labelText: 'District'),
                    items: districts.map((d) => DropdownMenuItem(value: d, child: Text(d))).toList(),
                    onChanged: (v) {
                      if (v != null) setSheetState(() => district = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: sowingDate,
                        firstDate: DateTime(2023),
                        lastDate: DateTime.now().add(const Duration(days: 60)),
                      );
                      if (picked != null) {
                        setSheetState(() => sowingDate = picked);
                      }
                    },
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Sowing Date',
                        suffixIcon: Icon(Icons.calendar_today_rounded, size: 18),
                      ),
                      child: Text(DateFormat('dd MMM yyyy').format(sowingDate)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(labelText: 'Notes (Optional)'),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: saving
                        ? null
                        : () async {
                            setSheetState(() {
                              saving = true;
                              sheetError = null;
                            });
                            try {
                              await widget.appState.api.addCrop(
                                cropName: cropName,
                                location: '$district, $state',
                                state: state,
                                district: district,
                                sowingDate: sowingDate,
                                notes: notesCtrl.text.trim(),
                              );
                              await widget.appState.refreshCrops();
                              if (ctx.mounted) Navigator.pop(ctx);
                            } catch (e) {
                              setSheetState(() => sheetError = e.toString());
                            } finally {
                              if (ctx.mounted) setSheetState(() => saving = false);
                            }
                          },
                    child: Text(saving ? 'Saving...' : 'Save Crop'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final crops = widget.appState.crops;
    final activeCount = crops.where((c) => c.status == 'Growing').length;
    final stateName = (widget.appState.profile?.state.isNotEmpty == true)
        ? widget.appState.profile!.state
        : (crops.isNotEmpty && crops.first.state.isNotEmpty ? crops.first.state : 'India');

    return RefreshIndicator(
      color: AppColors.primaryGreen,
      onRefresh: _loadData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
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
                    'Your Crop',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.primaryText),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Manage and monitor your crops.',
                    style: TextStyle(fontSize: 13, color: AppColors.secondaryText),
                  ),
                  const SizedBox(height: 14),

                  // Summary Banner
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                    decoration: BoxDecoration(
                      color: AppColors.lightGreen,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _StatColumn(
                            icon: Icons.eco_rounded,
                            value: crops.length.toString().padLeft(2, '0'),
                            label: 'Total Crops',
                          ),
                        ),
                        Container(width: 1, height: 42, color: AppColors.border),
                        Expanded(
                          child: _StatColumn(
                            icon: Icons.spa_rounded,
                            value: activeCount.toString().padLeft(2, '0'),
                            label: 'Active Growing',
                          ),
                        ),
                        Container(width: 1, height: 42, color: AppColors.border),
                        Expanded(
                          child: _StatColumn(
                            icon: Icons.location_on_rounded,
                            value: stateName,
                            label: 'Location',
                            smallValue: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  const SectionHeading(title: 'My Registered Crops'),
                  const SizedBox(height: 12),

                  if (_error != null) ...[
                    InfoBannerCard.error(title: 'Could Not Load Crops', message: _error!, onRetry: _loadData),
                    const SizedBox(height: 12),
                  ],

                  if (_loading && crops.isEmpty)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(color: AppColors.primaryGreen),
                      ),
                    )
                  else if (crops.isEmpty)
                    EmptyStateCard(
                      icon: Icons.eco_outlined,
                      title: 'No Crops Registered Yet',
                      subtitle: 'Add your first crop to track estimated growth stages and weather suitability.',
                      actionLabel: '+ Add New Crop',
                      onAction: _openAddCropSheet,
                    )
                  else
                    ...crops.map((crop) => _RegisteredCropCard(
                          crop: crop,
                          onViewAnalytics: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => CropAnalyticsScreen(
                                  appState: widget.appState,
                                  crop: crop,
                                ),
                              ),
                            );
                          },
                        )),

                  const SizedBox(height: 6),
                  ElevatedButton.icon(
                    onPressed: _openAddCropSheet,
                    icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
                    label: const Text('Add New Crop'),
                  ),
                  const SizedBox(height: 22),

                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'My Expert Requests & Updates',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.primaryText),
                        ),
                      ),
                      Text(
                        '${_expertRequests.length} requests',
                        style: const TextStyle(fontSize: 12.5, color: AppColors.primaryGreen, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (_expertRequests.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Text(
                        'Your submitted Ask Expert requests, status progress, and expert messages will appear here.',
                        style: TextStyle(fontSize: 12.5, color: AppColors.secondaryText),
                      ),
                    )
                  else
                    ..._expertRequests.map((req) => ExpertRequestSummaryCard(
                          request: req,
                          onTap: () => showExpertRequestDetailSheet(context, req),
                        )),
                  const SizedBox(height: 16),

                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Recent Crop Activity',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.primaryText),
                        ),
                      ),
                      Text(
                        '${_activities.length} items',
                        style: const TextStyle(fontSize: 12.5, color: AppColors.primaryGreen, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (_activities.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Text(
                        'Your recent Ask Sarthi advisories and crop checks will appear here.',
                        style: TextStyle(fontSize: 12.5, color: AppColors.secondaryText),
                      ),
                    )
                  else
                    ..._activities.take(3).map((act) => Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              const CircleAvatar(
                                radius: 18,
                                backgroundColor: AppColors.lightGreen,
                                child: Icon(Icons.eco_rounded, color: AppColors.primaryGreen, size: 18),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${act['crop_name'] ?? 'Crop'} – ${act['problem_type'] ?? 'Advisory'}',
                                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                                    ),
                                    Text(
                                      (act['created_at'] ?? '').toString().split('T').first,
                                      style: const TextStyle(fontSize: 11.5, color: AppColors.secondaryText),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right_rounded, color: AppColors.secondaryText),
                            ],
                          ),
                        )),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final bool smallValue;

  const _StatColumn({
    required this.icon,
    required this.value,
    required this.label,
    this.smallValue = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: AppColors.primaryGreen, size: 20),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: smallValue ? 13.5 : 17,
            fontWeight: FontWeight.w800,
            color: AppColors.primaryText,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 11.5, color: AppColors.secondaryText),
        ),
      ],
    );
  }
}

class _RegisteredCropCard extends StatelessWidget {
  final CropModel crop;
  final VoidCallback onViewAnalytics;

  const _RegisteredCropCard({
    required this.crop,
    required this.onViewAnalytics,
  });

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('dd MMM yyyy');
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CropThumbnail(cropName: crop.cropName, size: 78),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            crop.cropName,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.primaryText),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.lightGreen,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.circle, size: 8, color: AppColors.primaryGreen),
                              const SizedBox(width: 5),
                              Text(
                                crop.status,
                                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.darkGreen),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    _MetaLine(icon: Icons.location_on_outlined, text: crop.location),
                    _MetaLine(icon: Icons.calendar_today_outlined, text: 'Sowing: ${fmt.format(crop.sowingDate)}'),
                    _MetaLine(icon: Icons.eco_outlined, text: 'Est. Stage: ${crop.estimatedGrowthStage}'),
                    _MetaLine(icon: Icons.flag_outlined, text: 'Est. Harvest: ${fmt.format(crop.expectedHarvestDate)}'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: onViewAnalytics,
              style: TextButton.styleFrom(
                backgroundColor: AppColors.lightGreen,
                foregroundColor: AppColors.darkGreen,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(vertical: 10),
              ),
              child: const Text(
                'View Analytics →',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaLine extends StatelessWidget {
  final IconData icon;
  final String text;
  const _MetaLine({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        children: [
          Icon(icon, size: 13, color: AppColors.primaryGreen),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: AppColors.primaryText),
            ),
          ),
        ],
      ),
    );
  }
}
