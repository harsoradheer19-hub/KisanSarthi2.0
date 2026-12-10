import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../models/expert_request_model.dart';

/// Card showing live expert request status, progress explanation, and any expert message.
class ExpertRequestSummaryCard extends StatelessWidget {
  final ExpertRequestModel request;
  final VoidCallback onTap;

  const ExpertRequestSummaryCard({
    super.key,
    required this.request,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasMessage = request.expertNotes.trim().isNotEmpty;
    final dateText = (request.updatedAt.isNotEmpty ? request.updatedAt : request.createdAt)
        .split('T')
        .first;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: hasMessage ? AppColors.primaryGreen : AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${request.requestCode} • ${request.cropName}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: AppColors.primaryText,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${request.problemCategory}${dateText.isNotEmpty ? ' • $dateText' : ''}',
                        style: const TextStyle(fontSize: 12, color: AppColors.secondaryText),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _StatusBadge(status: request.status),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              request.statusDetail,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.primaryText,
                height: 1.35,
              ),
            ),
            if (hasMessage) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.lightGreen,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.primaryGreen.withValues(alpha: 0.35)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.mark_chat_read_rounded, size: 15, color: AppColors.darkGreen),
                        const SizedBox(width: 6),
                        Text(
                          request.assignedExpertName.isNotEmpty
                              ? 'Message from ${request.assignedExpertName}'
                              : 'Expert Message',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkGreen,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      request.expertNotes,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.primaryText,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    request.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: AppColors.secondaryText),
                  ),
                ),
                const SizedBox(width: 6),
                const Text(
                  'View details',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryGreen,
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, size: 16, color: AppColors.primaryGreen),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens a detailed bottom sheet displaying timeline progress, expert message, and submitted details.
Future<void> showExpertRequestDetailSheet(BuildContext context, ExpertRequestModel req) {
  final steps = ['Submitted', 'Assigned', 'In Review', 'Responded'];
  final currentStep = req.stepIndex;
  final hasMessage = req.expertNotes.trim().isNotEmpty;
  final createdDate = req.createdAt.split('T').first;
  final updatedDate = req.updatedAt.split('T').first;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      maxChildSize: 0.92,
      minChildSize: 0.45,
      builder: (_, scrollCtrl) => SingleChildScrollView(
        controller: scrollCtrl,
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${req.requestCode} • ${req.cropName}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryText,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        req.problemCategory,
                        style: const TextStyle(fontSize: 13, color: AppColors.secondaryText),
                      ),
                    ],
                  ),
                ),
                _StatusBadge(status: req.status),
              ],
            ),
            const SizedBox(height: 16),

            // Detailed Progress Box
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.secondaryBackground,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Current Progress',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppColors.primaryText),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: List.generate(steps.length, (i) {
                      final done = i <= currentStep;
                      return Expanded(
                        child: Column(
                          children: [
                            Row(
                              children: [
                                if (i > 0)
                                  Expanded(
                                    child: Container(
                                      height: 2,
                                      color: done ? AppColors.primaryGreen : AppColors.border,
                                    ),
                                  ),
                                Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: done ? AppColors.primaryGreen : AppColors.background,
                                    border: Border.all(
                                      color: done ? AppColors.primaryGreen : AppColors.border,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Icon(
                                    done ? Icons.check_rounded : Icons.circle,
                                    size: done ? 13 : 6,
                                    color: done ? Colors.white : AppColors.secondaryText,
                                  ),
                                ),
                                if (i < steps.length - 1)
                                  Expanded(
                                    child: Container(
                                      height: 2,
                                      color: i < currentStep ? AppColors.primaryGreen : AppColors.border,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              steps[i],
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: done ? FontWeight.w700 : FontWeight.w500,
                                color: done ? AppColors.darkGreen : AppColors.secondaryText,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    req.statusDetail,
                    style: const TextStyle(fontSize: 13, color: AppColors.primaryText, height: 1.4),
                  ),
                  if (req.assignedExpertName.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Assigned Expert: ${req.assignedExpertName}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.darkGreen),
                    ),
                  ],
                  if (createdDate.isNotEmpty || updatedDate.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      [
                        if (createdDate.isNotEmpty) 'Submitted: $createdDate',
                        if (updatedDate.isNotEmpty) 'Last updated: $updatedDate',
                      ].join('  •  '),
                      style: const TextStyle(fontSize: 11.5, color: AppColors.secondaryText),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Expert Message Section
            const Text(
              'Expert Response & Guidance',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.primaryText),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: hasMessage ? AppColors.lightGreen : AppColors.secondaryBackground,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: hasMessage ? AppColors.primaryGreen : AppColors.border,
                ),
              ),
              child: hasMessage
                  ? Text(
                      req.expertNotes,
                      style: const TextStyle(fontSize: 13.5, color: AppColors.primaryText, height: 1.45),
                    )
                  : const Text(
                      'No message from the expert yet. Once an expert adds notes or responds to your request, their message will appear here.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.secondaryText, height: 1.4),
                    ),
            ),
            const SizedBox(height: 14),

            // Submitted Problem Description
            const Text(
              'Your Submitted Details',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.primaryText),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    req.description,
                    style: const TextStyle(fontSize: 13, color: AppColors.primaryText, height: 1.4),
                  ),
                  if (req.district.isNotEmpty || req.state.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Location: ${[req.village, req.district, req.state].where((e) => e.trim().isNotEmpty).join(', ')}',
                      style: const TextStyle(fontSize: 12, color: AppColors.secondaryText),
                    ),
                  ],
                ],
              ),
            ),
            if (req.imageUrls.isNotEmpty) ...[
              const SizedBox(height: 14),
              const Text(
                'Uploaded Crop Images',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.primaryText),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: req.imageUrls
                    .map(
                      (url) => ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(
                          url,
                          width: 92,
                          height: 92,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            width: 92,
                            height: 92,
                            color: AppColors.secondaryBackground,
                            child: const Icon(Icons.broken_image_outlined, color: AppColors.secondaryText),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

class _StatusBadge extends StatelessWidget {
  final String status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final s = status.toLowerCase();
    final isResponded = s.contains('responded') || s.contains('resolved');
    final bg = isResponded ? AppColors.primaryGreen : AppColors.lightGreen;
    final fg = isResponded ? Colors.white : AppColors.darkGreen;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        status,
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}
