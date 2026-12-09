import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_top_bar.dart';
import '../../core/widgets/section_heading.dart';
import '../../providers/app_state.dart';

class ProfileScreen extends StatefulWidget {
  final AppState appState;
  const ProfileScreen({super.key, required this.appState});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _updating = false;

  Future<void> _toggleNotifications(bool value) async {
    setState(() => _updating = true);
    try {
      final updated = await widget.appState.api.updateProfile({'notifications_enabled': value});
      await widget.appState.updateLocalProfile(updated);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  Future<void> _changeLanguage() async {
    final current = widget.appState.profile?.preferredLanguage ?? 'English';
    final selected = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Preferred Language'),
        children: AppConstants.languages
            .map(
              (lang) => RadioListTile<String>(
                value: lang,
                groupValue: current,
                activeColor: AppColors.primaryGreen,
                title: Text(lang),
                onChanged: (v) => Navigator.pop(ctx, v),
              ),
            )
            .toList(),
      ),
    );
    if (selected == null || selected == current) return;
    setState(() => _updating = true);
    try {
      final updated = await widget.appState.api.updateProfile({'preferred_language': selected});
      await widget.appState.updateLocalProfile(updated);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Language updated to $selected')),
        );
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  Future<void> _openEditProfileSheet() async {
    final p = widget.appState.profile;
    if (p == null) return;
    final nameCtrl = TextEditingController(text: p.fullName);
    final phoneCtrl = TextEditingController(text: p.phone);
    final emailCtrl = TextEditingController(text: p.email);
    final villageCtrl = TextEditingController(text: p.village);

    String state = AppConstants.statesAndDistricts.containsKey(p.state) ? p.state : 'Maharashtra';
    String district = AppConstants.statesAndDistricts[state]!.contains(p.district)
        ? p.district
        : AppConstants.statesAndDistricts[state]!.first;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final districts = AppConstants.statesAndDistricts[state] ?? ['Other'];
          if (!districts.contains(district)) district = districts.first;

          return Padding(
            padding: EdgeInsets.fromLTRB(18, 18, 18, MediaQuery.of(ctx).viewInsets.bottom + 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Edit Profile', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name')),
                  const SizedBox(height: 10),
                  TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Mobile Number')),
                  const SizedBox(height: 10),
                  TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Email Address')),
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
                  TextField(controller: villageCtrl, decoration: const InputDecoration(labelText: 'Village / City')),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: saving
                        ? null
                        : () async {
                            setSheetState(() => saving = true);
                            try {
                              final updated = await widget.appState.api.updateProfile({
                                'full_name': nameCtrl.text.trim(),
                                'phone': phoneCtrl.text.trim(),
                                'email': emailCtrl.text.trim(),
                                'state': state,
                                'district': district,
                                'village': villageCtrl.text.trim(),
                              });
                              await widget.appState.updateLocalProfile(updated);
                              await widget.appState.refreshDashboardData();
                              if (ctx.mounted) Navigator.pop(ctx);
                            } catch (e) {
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                              }
                            } finally {
                              if (ctx.mounted) setSheetState(() => saving = false);
                            }
                          },
                    child: Text(saving ? 'Saving...' : 'Save Changes'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openHelpDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Help & Support'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Kisan Sarthi provides AI-assisted crop guidance and weather insights for planning support.',
              style: TextStyle(fontSize: 13.5, height: 1.4),
            ),
            SizedBox(height: 12),
            Text('Kisan Call Centre (Govt. of India):', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            Text('1800-180-1551 (Toll-Free)', style: TextStyle(fontSize: 13.5, color: AppColors.darkGreen)),
            SizedBox(height: 10),
            Text('For field diagnosis, contact your nearest Krishi Vigyan Kendra (KVK) or submit a request in Ask Expert.',
                style: TextStyle(fontSize: 12.5, color: AppColors.secondaryText)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.appState.profile;
    final crops = widget.appState.crops;

    return Scaffold(
      backgroundColor: AppColors.secondaryBackground,
      body: SafeArea(
        child: Column(
          children: [
            SubPageAppBar(
              title: 'Farmer Profile',
              trailing: TextButton.icon(
                onPressed: _openEditProfileSheet,
                icon: const Icon(Icons.edit_outlined, size: 17),
                label: const Text('Edit'),
                style: TextButton.styleFrom(foregroundColor: AppColors.darkGreen),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Farmer Header Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.lightGreen,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 30,
                            backgroundColor: AppColors.darkGreen,
                            child: Text(
                              (profile?.firstName.isNotEmpty == true)
                                  ? profile!.firstName[0].toUpperCase()
                                  : 'F',
                              style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  profile?.fullName ?? 'Farmer',
                                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 3),
                                Row(
                                  children: [
                                    const Icon(Icons.location_on_outlined, size: 15, color: AppColors.darkGreen),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        profile?.displayLocation ?? 'India',
                                        style: const TextStyle(fontSize: 13, color: AppColors.primaryText),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    const SectionHeading(title: 'Contact & Location Details'),
                    const SizedBox(height: 10),
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        children: [
                          _ProfileInfoTile(
                            icon: Icons.phone_rounded,
                            label: 'Mobile Number',
                            value: profile?.phone.isNotEmpty == true ? profile!.phone : 'Not provided',
                          ),
                          const Divider(),
                          _ProfileInfoTile(
                            icon: Icons.email_outlined,
                            label: 'Email Address',
                            value: profile?.email.isNotEmpty == true ? profile!.email : 'Not provided',
                          ),
                          const Divider(),
                          _ProfileInfoTile(
                            icon: Icons.home_outlined,
                            label: 'Village / Location',
                            value: [
                              profile?.village,
                              profile?.district,
                              profile?.state,
                            ].where((e) => e != null && e.trim().isNotEmpty).join(', '),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    const SectionHeading(title: 'Registered Crops'),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (crops.isEmpty)
                            const Text('No crops registered yet.',
                                style: TextStyle(fontSize: 13, color: AppColors.secondaryText))
                          else
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: crops
                                  .map(
                                    (c) => Chip(
                                      backgroundColor: AppColors.lightGreen,
                                      side: const BorderSide(color: AppColors.border),
                                      label: Text(
                                        '${c.cropName} (${c.estimatedGrowthStage})',
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () {
                                widget.appState.setTab(3);
                                Navigator.of(context).pop();
                              },
                              child: const Text('Manage Crops →',
                                  style: TextStyle(color: AppColors.darkGreen, fontWeight: FontWeight.w700)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    const SectionHeading(title: 'Preferences & Support'),
                    const SizedBox(height: 10),
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.language_rounded, color: AppColors.primaryGreen),
                            title: const Text('Language Preference', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                            subtitle: Text(profile?.preferredLanguage ?? 'English'),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: _updating ? null : _changeLanguage,
                          ),
                          const Divider(),
                          SwitchListTile(
                            secondary: const Icon(Icons.notifications_outlined, color: AppColors.primaryGreen),
                            title: const Text('Notifications', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                            subtitle: const Text('Weather alerts and expert updates', style: TextStyle(fontSize: 12)),
                            value: profile?.notificationsEnabled ?? true,
                            activeColor: AppColors.primaryGreen,
                            onChanged: _updating ? null : _toggleNotifications,
                          ),
                          const Divider(),
                          ListTile(
                            leading: const Icon(Icons.help_outline_rounded, color: AppColors.primaryGreen),
                            title: const Text('Help and Support', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: _openHelpDialog,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),

                    OutlinedButton.icon(
                      onPressed: () async {
                        await widget.appState.logout();
                        if (context.mounted) {
                          Navigator.of(context).popUntil((route) => route.isFirst);
                        }
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.errorRed,
                        side: const BorderSide(color: AppColors.errorRed),
                      ),
                      icon: const Icon(Icons.logout_rounded, size: 18),
                      label: const Text('Logout'),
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
}

class _ProfileInfoTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _ProfileInfoTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: AppColors.primaryGreen, size: 21),
      title: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.secondaryText)),
      subtitle: Text(
        value.isEmpty ? 'Not provided' : value,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.primaryText),
      ),
    );
  }
}
