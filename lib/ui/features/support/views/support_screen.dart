import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../../domain/models/referral_service.dart';
import '../../../core/theme/ukweli_theme.dart';
import '../view_models/support_view_model.dart';

/// Offline directory of verified Ugandan women's support services, helplines,
/// legal aid clinics, shelters, probation officers, and Police Gender Desks.
class SupportScreen extends StatelessWidget {
  const SupportScreen({
    super.key,
    required this.viewModel,
    required this.onCallNumber,
    required this.onSmsNumber,
    this.emergencyStripKey,
    this.filterKey,
  });

  final SupportViewModel viewModel;
  final Future<void> Function(String phone) onCallNumber;
  final Future<void> Function(String phone) onSmsNumber;
  final GlobalKey? emergencyStripKey;
  final GlobalKey? filterKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(
            UkweliSpacing.lg,
            UkweliSpacing.lg,
            UkweliSpacing.lg,
            UkweliSpacing.xxl,
          ),
          children: [
            // Warm editorial community advice-centre illustration
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
                border: Border.all(color: colors.outlineVariant),
              ),
              clipBehavior: Clip.antiAlias,
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Image.asset(
                  'assets/images/support_header.jpg',
                  fit: BoxFit.cover,
                  semanticLabel:
                      'Two Ugandan women talking warmly at a sunlit community advice centre table.',
                ),
              ),
            ),
            const SizedBox(height: UkweliSpacing.lg),
            Text(
              'Trusted Support in Uganda',
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: UkweliSpacing.xs),
            Text(
              'Stored on your phone so you can call or reach legal aid, shelters, and counsellors even without mobile data.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: UkweliSpacing.lg),

            // Immediate 24/7 emergency strip
            Container(
              key: emergencyStripKey,
              padding: const EdgeInsets.all(UkweliSpacing.lg),
              decoration: BoxDecoration(
                color: context.palette.quickExitTint,
                borderRadius: BorderRadius.circular(UkweliSpacing.cardRadius),
                border: Border.all(
                  color: context.palette.quickExit.withValues(alpha: 0.28),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'IN IMMEDIATE DANGER RIGHT NOW?',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: context.palette.quickExit,
                    ),
                  ),
                  const SizedBox(height: UkweliSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => onCallNumber('116'),
                          icon: const Icon(Icons.call_rounded, size: 18),
                          label: const Text(
                            'Call 116',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: UkweliSpacing.sm),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => onCallNumber('999'),
                          icon: const Icon(
                            Icons.local_police_outlined,
                            size: 18,
                          ),
                          label: const Text(
                            'Police 999',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: UkweliSpacing.lg),

            // Search & category filter area
            Column(
              key: filterKey,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  onChanged: viewModel.updateSearch,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search_rounded),
                    hintText: 'Search district, service, or language…',
                  ),
                ),
                const SizedBox(height: UkweliSpacing.md),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: UkweliSpacing.sm),
                        child: ChoiceChip(
                          label: const Text('All'),
                          selected: viewModel.selectedCategory == null,
                          onSelected: (_) => viewModel.selectCategory(null),
                        ),
                      ),
                      for (final cat in ReferralCategory.values)
                        Padding(
                          padding: const EdgeInsets.only(right: UkweliSpacing.sm),
                          child: ChoiceChip(
                            label: Text(cat.label),
                            selected: viewModel.selectedCategory == cat,
                            onSelected: (_) => viewModel.selectCategory(cat),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: UkweliSpacing.lg),

            if (viewModel.isLoading)
              const Padding(
                padding: EdgeInsets.all(UkweliSpacing.xl),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (viewModel.referrals.isEmpty)
              Padding(
                padding: const EdgeInsets.all(UkweliSpacing.xl),
                child: Text(
                  'No matching support contacts found. Clear the filter or call Sauti 116 nationwide.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              )
            else
              for (final service in viewModel.referrals) ...[
                _ReferralCard(
                  service: service,
                  onCall: () => onCallNumber(service.phone),
                  onSms: service.smsNumber.isNotEmpty
                      ? () => onSmsNumber(service.smsNumber)
                      : null,
                ),
                const SizedBox(height: UkweliSpacing.md),
              ],
          ],
        );
      },
    );
  }
}

class _ReferralCard extends StatelessWidget {
  const _ReferralCard({
    required this.service,
    required this.onCall,
    required this.onSms,
  });

  final ReferralService service;
  final VoidCallback onCall;
  final VoidCallback? onSms;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(UkweliSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: UkweliSpacing.sm,
              runSpacing: UkweliSpacing.xs,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colors.secondaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    service.category.label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSecondaryContainer,
                    ),
                  ),
                ),
                if (service.isFree)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: context.palette.successTint,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Free service',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: context.palette.success,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: UkweliSpacing.sm),
            Text(service.name, style: theme.textTheme.titleLarge),
            const SizedBox(height: UkweliSpacing.xs),
            Text(
              '${service.district} • ${service.hours}',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: UkweliSpacing.sm),
            Text(service.notes, style: theme.textTheme.bodyMedium),
            if (service.address.isNotEmpty) ...[
              const SizedBox(height: UkweliSpacing.sm),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: 16,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      service.address,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: UkweliSpacing.md),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onCall,
                    icon: const Icon(Icons.call_rounded, size: 18),
                    label: Text('Call ${service.phone}'),
                  ),
                ),
                const SizedBox(width: UkweliSpacing.sm),
                if (onSms != null)
                  OutlinedButton(
                    onPressed: onSms,
                    child: const Icon(Icons.sms_outlined, size: 20),
                  )
                else
                  OutlinedButton(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: service.phone));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Copied ${service.phone}'),
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    },
                    child: const Icon(Icons.copy_rounded, size: 18),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
