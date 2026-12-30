import 'package:flutter/material.dart';

import '../localization/app_translations.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

enum _PlanType { lifetime, monthly }

class ProPage extends StatefulWidget {
  final AppState s;

  const ProPage(this.s, {super.key});

  @override
  State<ProPage> createState() => _ProPageState();
}

class _ProPageState extends State<ProPage> {
  _PlanType _selectedPlan = _PlanType.lifetime;

  // Plan pricing
  static const String _lifetimePrice = r'$7.99';
  static const String _monthlyPrice = r'$0.99';

  static const List<_ProFeature> _features = [
    _ProFeature(
      icon: Icons.badge_outlined,
      title: 'Custom FTP Credentials',
      subtitle: 'Set your own username and strong password for server access.',
    ),
    _ProFeature(
      icon: Icons.verified_user_outlined,
      title: 'FTPS Encryption (TLS/SSL)',
      subtitle: 'Protect every transfer with encrypted connections and custom certificates.',
    ),
    _ProFeature(
      icon: Icons.group_add_outlined,
      title: 'Additional FTP Users',
      subtitle: 'Create up to 10 separate accounts with individual permissions.',
    ),
    _ProFeature(
      icon: Icons.security_rounded,
      title: 'IP Allow & Block Rules',
      subtitle: 'Restrict connections by specific IP addresses or CIDR ranges.',
    ),
    _ProFeature(
      icon: Icons.layers_outlined,
      title: 'Server Profiles',
      subtitle: 'Save and switch between complete server configurations in one tap.',
    ),
    _ProFeature(
      icon: Icons.tune_rounded,
      title: 'Granular File Permissions',
      subtitle: 'Full control over delete, rename, create folder, and overwrite rules.',
    ),
  ];

  void _onContinue() {
    final planLabel = _selectedPlan == _PlanType.lifetime
        ? 'Lifetime ($_lifetimePrice one-time)'
        : 'Monthly ($_monthlyPrice/month)';
    notice(
      context,
      'Selected $planLabel.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(translate.pro),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: colors.primary,
                backgroundColor: colors.primary.withValues(alpha: isDark ? 0.14 : 0.08),
                side: BorderSide(
                  color: colors.primary.withValues(alpha: isDark ? 0.55 : 0.45),
                  width: 1.2,
                ),
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              onPressed: () => notice(
                context,
                'No previous purchases found.',
              ),
              icon: const Icon(Icons.restore_rounded, size: 17),
              label: const Text('Restore'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          _buildHeroCard(context, isDark),
          const SizedBox(height: 22),
          _sectionHeader(context, 'Choose your plan'),
          const SizedBox(height: 10),
          _buildPlanCard(
            context,
            type: _PlanType.lifetime,
            title: translate.lifetime,
            price: _lifetimePrice,
            billingNote: 'One-time payment · Own forever',
            badgeText: 'BEST VALUE',
            accentHint: 'Pays for itself in 8 months',
          ),
          const SizedBox(height: 10),
          _buildPlanCard(
            context,
            type: _PlanType.monthly,
            title: translate.monthly,
            price: _monthlyPrice,
            billingNote: 'Per month · Cancel anytime',
            accentHint: 'Flexible month-to-month access',
          ),
          const SizedBox(height: 24),
          _sectionHeader(context, 'Everything included in Pro'),
          const SizedBox(height: 10),
          _buildFeaturesCard(context, colors),
        ],
      ),
      bottomNavigationBar: _buildBottomBar(context, colors, isDark),
    );
  }

  Widget _sectionHeader(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
            ),
      ),
    );
  }

  Widget _buildHeroCard(BuildContext context, bool isDark) {
    final colors = Theme.of(context).colorScheme;
    final cardBg = isDark ? const Color(0xFF0F172A) : colors.surface;
    final borderColor = colors.primary.withValues(alpha: isDark ? 0.55 : 0.45);
    final accentTint = colors.primary.withValues(alpha: isDark ? 0.16 : 0.08);

    return Material(
      color: cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: borderColor, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
        child: Column(
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accentTint,
                border: Border.all(
                  color: AppTheme.proGold.withValues(alpha: 0.75),
                  width: 1.8,
                ),
              ),
              child: const Icon(
                Icons.workspace_premium_rounded,
                color: AppTheme.proGold,
                size: 34,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.proGold.withValues(alpha: isDark ? 0.16 : 0.12),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: AppTheme.proGold.withValues(alpha: 0.65),
                  width: 1.1,
                ),
              ),
              child: Text(
                'PRO LICENSE',
                style: TextStyle(
                  color: isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              translate.proTitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              translate.proDescription,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                    height: 1.4,
                  ),
            ),
            const SizedBox(height: 16),
            const Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                _HeroPill(icon: Icons.bolt_rounded, label: 'Instant Unlock'),
                _HeroPill(icon: Icons.lock_outline_rounded, label: 'Secure FTPS'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlanCard(
    BuildContext context, {
    required _PlanType type,
    required String title,
    required String price,
    required String billingNote,
    required String accentHint,
    String? badgeText,
  }) {
    final colors = Theme.of(context).colorScheme;
    final isSelected = _selectedPlan == type;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final cardColor = isDark ? const Color(0xFF0F172A) : colors.surface;
    final borderColor = isSelected
        ? colors.primary.withValues(alpha: isDark ? 0.85 : 0.90)
        : colors.outlineVariant;

    return Material(
      color: cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: borderColor,
          width: isSelected ? 1.8 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
          onTap: () => setState(() => _selectedPlan = type),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(
                        isSelected
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        color: isSelected ? colors.primary : colors.outline,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  title,
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.w800,
                                      ),
                                ),
                              ),
                              if (badgeText != null) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppTheme.proGold.withValues(alpha: isDark ? 0.24 : 0.16),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: AppTheme.proGold.withValues(alpha: 0.55),
                                    ),
                                  ),
                                  child: Text(
                                    badgeText,
                                    style: TextStyle(
                                      color: isDark
                                          ? const Color(0xFFFCD34D)
                                          : const Color(0xFFB45309),
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            billingNote,
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          price,
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w900,
                                color: isSelected ? colors.primary : colors.onSurface,
                                letterSpacing: -0.5,
                              ),
                        ),
                        Text(
                          type == _PlanType.lifetime ? 'once' : '/ mo',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: colors.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.only(left: 36),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? colors.primary.withValues(alpha: isDark ? 0.14 : 0.08)
                          : colors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected
                            ? colors.primary.withValues(alpha: isDark ? 0.45 : 0.30)
                            : colors.outlineVariant,
                        width: 1,
                      ),
                    ),
                    child: Text(
                      accentHint,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: isSelected ? colors.primary : colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
    );
  }

  Widget _buildFeaturesCard(BuildContext context, ColorScheme colors) {
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < _features.length; i++) ...[
            if (i > 0) Divider(height: 1, indent: 64, color: colors.outlineVariant),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(_features[i].icon, color: colors.primary, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _features[i].title,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _features[i].subtitle,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                                height: 1.32,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.check_circle_rounded,
                      color: AppTheme.successColor,
                      size: 18,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context, ColorScheme colors, bool isDark) {
    final isLifetime = _selectedPlan == _PlanType.lifetime;
    final summary = isLifetime
        ? 'Lifetime · $_lifetimePrice one-time payment'
        : 'Monthly · $_monthlyPrice billed monthly';
    final ctaLabel = isLifetime
        ? 'Get Lifetime — $_lifetimePrice'
        : 'Start Monthly — $_monthlyPrice/mo';

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.outlineVariant)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.06),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                summary,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    textStyle: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.1,
                    ),
                  ),
                  onPressed: _onContinue,
                  child: Text(ctaLabel),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                isLifetime
                    ? 'One-time purchase · Own forever'
                    : 'Billed monthly · Cancel anytime',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontSize: 11,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _HeroPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: isDark ? 0.12 : 0.06),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: colors.primary.withValues(alpha: isDark ? 0.40 : 0.28),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: colors.primary),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: colors.onSurface,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProFeature {
  final IconData icon;
  final String title;
  final String subtitle;

  const _ProFeature({
    required this.icon,
    required this.title,
    required this.subtitle,
  });
}
