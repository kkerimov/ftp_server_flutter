import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'app_state.dart';
import 'app_theme.dart';
import 'settings.dart';
import 'strings.dart';

export 'devices.dart';
export 'history.dart';

String sizeText(num n) {
  var v = n.toDouble();
  for (final unit in ['B', 'KB', 'MB', 'GB', 'TB']) {
    if (v < 1024 || unit == 'TB') return '${v.toStringAsFixed(unit == 'B' ? 0 : 1)} $unit';
    v /= 1024;
  }
  return '$n B';
}

String moment(AppState s, int timestamp) {
  if (timestamp <= 0) return '—';
  try {
    return DateFormat(
      '${s.dateFormat} ${s.timeFormat == '12' ? 'hh:mm a' : 'HH:mm'}',
    ).format(DateTime.fromMillisecondsSinceEpoch(timestamp));
  } catch (_) {
    return DateTime.fromMillisecondsSinceEpoch(timestamp).toLocal().toString();
  }
}

void notice(
  BuildContext context,
  String message, {
  IconData icon = Icons.info_outline_rounded,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  messenger.clearSnackBars();

  final colors = Theme.of(context).colorScheme;
  final isDark = Theme.of(context).brightness == Brightness.dark;

  final accent = colors.primary;
  final bg = isDark ? const Color(0xFF1E2533) : const Color(0xFF0F172A);

  messenger.showSnackBar(
    SnackBar(
      duration: const Duration(seconds: 4),
      behavior: SnackBarBehavior.floating,
      backgroundColor: Colors.transparent,
      elevation: 0,
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      padding: EdgeInsets.zero,
      content: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: accent.withValues(alpha: 0.35),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.25),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
            BoxShadow(
              color: accent.withValues(alpha: 0.15),
              blurRadius: 12,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: accent.withValues(alpha: 0.3)),
              ),
              child: Icon(icon, color: accent, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                ),
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(width: 10),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    messenger.hideCurrentSnackBar();
                    onAction();
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.35),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Text(
                      actionLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ] else ...[
              const SizedBox(width: 8),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => messenger.hideCurrentSnackBar(),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.close_rounded,
                      size: 16,
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

Widget iconBadge(
  BuildContext context,
  IconData icon, {
  Color? color,
  double size = 20,
  double radius = 12,
}) {
  final c = color ?? Theme.of(context).colorScheme.primary;
  return Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      color: c.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: c.withValues(alpha: 0.2)),
    ),
    child: Icon(icon, color: c, size: size),
  );
}

Widget editBadge(BuildContext context) {
  final colors = Theme.of(context).colorScheme;
  return Container(
    padding: const EdgeInsets.all(8),
    decoration: BoxDecoration(
      color: colors.primary.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: colors.primary.withValues(alpha: 0.22)),
    ),
    child: Icon(Icons.edit_outlined, color: colors.primary, size: 17),
  );
}

Widget proBadge(BuildContext context, [AppState? s]) {
  if (isAppActive) return const SizedBox.shrink();
  final colors = Theme.of(context).colorScheme;
  final label = s != null ? tr(s, 'proTag') : '(pro feature)';
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: colors.surfaceContainerHigh.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(6),
      border: Border.all(
        color: colors.outlineVariant.withValues(alpha: 0.4),
        width: 0.8,
      ),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: colors.onSurfaceVariant.withValues(alpha: 0.65),
        fontSize: 11,
        fontWeight: FontWeight.w500,
        fontStyle: FontStyle.italic,
      ),
    ),
  );
}

void showProRequired(BuildContext context, AppState s) {
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  messenger.clearSnackBars();

  final isDark = Theme.of(context).brightness == Brightness.dark;
  const gold = Color(0xFFF59E0B);
  const goldDark = Color(0xFFD97706);
  final bg = isDark ? const Color(0xFF1E2533) : const Color(0xFF0F172A);

  messenger.showSnackBar(
    SnackBar(
      duration: const Duration(seconds: 4),
      behavior: SnackBarBehavior.floating,
      backgroundColor: Colors.transparent,
      elevation: 0,
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      padding: EdgeInsets.zero,
      content: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: gold.withValues(alpha: 0.4),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.25),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
            BoxShadow(
              color: gold.withValues(alpha: 0.18),
              blurRadius: 12,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [gold.withValues(alpha: 0.25), goldDark.withValues(alpha: 0.15)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: gold.withValues(alpha: 0.4)),
              ),
              child: const Icon(Icons.workspace_premium_rounded, color: gold, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                tr(s, 'proFeature'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  messenger.hideCurrentSnackBar();
                  Navigator.push(context, MaterialPageRoute(builder: (_) => ProPage(s)));
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: gold.withValues(alpha: 0.35),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        tr(s, 'pro'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 14),
                    ],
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

Future<bool> confirm(BuildContext ctx, String message, AppState s) async =>
    await showDialog<bool>(
      context: ctx,
      builder: (c) => AlertDialog(
        title: Text(tr(s, 'confirm')),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr(s, 'cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr(s, 'confirm'))),
        ],
      ),
    ) ??
    false;

/// No external TextEditingController: avoids disposal during reverse dialog animations.
Future<String?> askText(
  BuildContext ctx,
  AppState s,
  String title, {
  String initial = '',
  bool secret = false,
  bool number = false,
}) async {
  var value = initial;
  return showDialog<String>(
    context: ctx,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: TextFormField(
          initialValue: initial,
          autofocus: true,
          obscureText: secret,
          keyboardType: number ? TextInputType.number : TextInputType.text,
          onChanged: (v) => value = v,
          onFieldSubmitted: (v) => Navigator.of(dialogContext).pop(v.trim()),
          decoration: InputDecoration(labelText: title),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(tr(s, 'cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(value.trim()),
          child: Text(tr(s, 'save')),
        ),
      ],
    ),
  );
}

Widget section(
  BuildContext context,
  String title,
  List<Widget> children, {
  IconData icon = Icons.tune_rounded,
  Color? accentColor,
  Widget? trailing,
  bool showHeaderIcon = true,
}) {
  final colors = Theme.of(context).colorScheme;
  final accent = accentColor ?? colors.primary;
  return Container(
    margin: const EdgeInsets.only(bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
          child: Row(
            children: [
              if (showHeaderIcon) ...[
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: accent, size: 17),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(
                    context,
                  ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: Theme.of(context).brightness == Brightness.dark ? 0.18 : 0.03,
                ),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: colors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: colors.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
            ),
          ),
        ),
      ],
    ),
  );
}

Widget pageList(List<Widget> children) =>
    ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: children);

class PrivacyPage extends StatelessWidget {
  final AppState s;
  final bool initial;

  const PrivacyPage(this.s, {this.initial = false, super.key});

  @override
  Widget build(BuildContext context) {
    final lines = [
      tr(s, 'privacyInfo1'),
      tr(s, 'privacyInfo2'),
      tr(s, 'privacyInfo3'),
      tr(s, 'privacyInfo4'),
      tr(s, 'privacyInfo5'),
    ];
    final icons = [
      Icons.devices_rounded,
      Icons.folder_shared_outlined,
      Icons.warning_amber_rounded,
      Icons.shield_outlined,
      Icons.battery_saver_outlined,
    ];
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(tr(s, 'privacy'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(22),
          children: [
            Center(
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [colors.primaryContainer, colors.secondaryContainer],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.verified_user_rounded, size: 52, color: colors.primary),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              tr(s, 'privacy'),
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 18),
            ...List.generate(
              lines.length,
              (i) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        iconBadge(context, icons[i]),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(lines[i], style: Theme.of(context).textTheme.bodyMedium),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (initial) ...[
              const SizedBox(height: 20),
              FilledButton.icon(
                icon: const Icon(Icons.check_circle_outline_rounded),
                onPressed: s.acceptPrivacy,
                label: Text(tr(s, 'accept')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class SetupPage extends StatefulWidget {
  final AppState s;

  const SetupPage(this.s, {super.key});

  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> {
  bool networkOK = false;
  bool notificationsOK = false;
  bool notificationsSkipped = false;
  int sdkInt = 0;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final s = widget.s;
    final perms = await s.permissions();
    if (mounted) {
      setState(() {
        sdkInt = s.sdkInt;
        networkOK = perms['network'] ?? false;
        notificationsOK = perms['notifications'] ?? false;
      });
      await _maybeAutoFinish();
    }
  }

  bool get needsLocalNetworkPermission => sdkInt >= 37;

  Future<void> _maybeAutoFinish() async {
    final s = widget.s;
    if (!s.setupComplete && (!needsLocalNetworkPermission || networkOK) && s.uploadFolder != null) {
      await s.finishSetup();
    }
  }

  Future<void> _grant(String type) async {
    final s = widget.s;
    final ok = await s.requestPermission(type);
    if (!ok && mounted) {
      notice(
        context,
        type == 'notification'
            ? tr(s, 'notificationRejected')
            : tr(s, 'permissionNotGranted'),
      );
    }
    await _check();
  }

  Widget _buildStepIndicator(
    BuildContext context, {
    required int stepNumber,
    required String label,
    required bool done,
    required bool active,
  }) {
    final colors = Theme.of(context).colorScheme;
    final bg = done
        ? AppTheme.successColor
        : active
        ? colors.primary.withValues(alpha: 0.12)
        : colors.surfaceContainerHighest;
    final border = done
        ? AppTheme.successColor
        : active
        ? colors.primary
        : colors.outlineVariant;
    final textColor = done
        ? colors.onSurface
        : active
        ? colors.onSurface
        : colors.onSurfaceVariant;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            shape: BoxShape.circle,
            border: Border.all(color: border, width: active ? 1.8 : 1.2),
          ),
          child: done
              ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
              : Text(
                  '$stepNumber',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: active ? colors.primary : colors.onSurfaceVariant,
                  ),
                ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: textColor,
              fontWeight: done || active ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final colors = Theme.of(context).colorScheme;
    final totalSteps = needsLocalNetworkPermission ? 2 : 1;
    final step1Done = needsLocalNetworkPermission ? networkOK : s.uploadFolder != null;
    final step2Done = s.uploadFolder != null;
    final doneSteps =
        (needsLocalNetworkPermission ? (networkOK ? 1 : 0) : 0) + (s.uploadFolder != null ? 1 : 0);
    final allDone = doneSteps == totalSteps;

    return Scaffold(
      appBar: AppBar(
        title: Text(tr(s, 'setup'), style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: pageList([
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.outlineVariant, width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tr(s, 'setup'),
                      style: Theme.of(
                        context,
                      ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: allDone
                          ? AppTheme.successColor.withValues(alpha: 0.14)
                          : colors.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: allDone
                            ? AppTheme.successColor.withValues(alpha: 0.4)
                            : colors.outlineVariant,
                      ),
                    ),
                    child: Text(
                      '$doneSteps / $totalSteps ${tr(s, 'required').toLowerCase()}',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: allDone ? AppTheme.successColor : colors.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _buildStepIndicator(
                      context,
                      stepNumber: 1,
                      label: needsLocalNetworkPermission
                          ? tr(s, 'stepNearby')
                          : tr(s, 'uploadFolder'),
                      done: step1Done,
                      active: !step1Done,
                    ),
                  ),
                  if (needsLocalNetworkPermission) ...[
                    Container(
                      width: 22,
                      height: 2,
                      margin: const EdgeInsets.symmetric(horizontal: 6),
                      color: step1Done ? AppTheme.successColor : colors.outlineVariant,
                    ),
                    Expanded(
                      child: _buildStepIndicator(
                        context,
                        stepNumber: 2,
                        label: tr(s, 'uploadFolder'),
                        done: step2Done,
                        active: step1Done && !step2Done,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: totalSteps == 0 ? 1 : doneSteps / totalSteps,
                  minHeight: 6,
                  backgroundColor: colors.surfaceContainerHighest,
                  color: allDone ? AppTheme.successColor : colors.primary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (needsLocalNetworkPermission)
          if (!s.anonymous)
        section(context, tr(s, 'permissions'), [
            ListTile(
              leading: Icon(
                networkOK ? Icons.check_circle_rounded : Icons.wifi_tethering_rounded,
                color: networkOK ? AppTheme.successColor : colors.primary,
              ),
              title: Text(
                tr(s, 'networkAccess'),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                networkOK ? tr(s, 'done') : tr(s, 'networkAccessHelp'),
              ),
              trailing: networkOK
                  ? const Icon(Icons.check_rounded, color: AppTheme.successColor)
                  : FilledButton.tonal(
                      onPressed: () => _grant('network'),
                      child: Text(tr(s, 'grant')),
                    ),
            ),
          ], showHeaderIcon: false),
        section(context, tr(s, 'storage'), [
          ListTile(
            leading: Icon(
              s.uploadFolder != null
                  ? Icons.check_circle_rounded
                  : Icons.drive_folder_upload_rounded,
              color: s.uploadFolder != null ? AppTheme.successColor : colors.primary,
            ),
            title: Text(
              '${tr(s, 'uploadFolder')} (${tr(s, 'required')})',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(s.uploadFolder?.name ?? tr(s, 'notSet')),
            trailing: FilledButton.tonal(
              onPressed: () async {
                await s.chooseUploadFolder();
                if (mounted) {
                  setState(() {});
                  await _maybeAutoFinish();
                }
              },
              child: Text(tr(s, 'choose')),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Text(tr(s, 'uploadFolderHelp'), style: Theme.of(context).textTheme.bodySmall),
          ),
        ], showHeaderIcon: false),
        section(context, tr(s, 'network'), [
          ListTile(
            title: Text(
              s.effectiveIp == 'Unavailable' ? tr(s, 'notAvailable') : s.effectiveIp,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(tr(s, 'connectWifi')),
            trailing: IconButton(onPressed: s.refresh, icon: const Icon(Icons.refresh_rounded)),
          ),
        ], showHeaderIcon: false),
        section(context, '${tr(s, 'notification')} (${tr(s, 'optional')})', [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                leading: Icon(
                  notificationsOK
                      ? Icons.check_circle_rounded
                      : (s.notificationRejected || notificationsSkipped)
                      ? Icons.notifications_off_outlined
                      : Icons.notifications_outlined,
                  color: notificationsOK
                      ? AppTheme.successColor
                      : s.notificationRejected
                      ? colors.error
                      : colors.primary,
                ),
                title: Text(
                  tr(s, 'notification'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  notificationsOK
                      ? tr(s, 'done')
                      : s.notificationRejected
                      ? tr(s, 'notificationRejected')
                      : notificationsSkipped
                      ? tr(s, 'skipped')
                      : tr(s, 'notificationOptional'),
                  style: !notificationsOK && s.notificationRejected
                      ? TextStyle(color: colors.error)
                      : null,
                ),
                trailing: notificationsOK
                    ? const Icon(Icons.check_rounded, color: AppTheme.successColor)
                    : null,
              ),
              if (!notificationsOK)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (!notificationsSkipped && !s.notificationRejected) ...[
                        TextButton(
                          onPressed: () => setState(() => notificationsSkipped = true),
                          child: Text(tr(s, 'skip')),
                        ),
                        const SizedBox(width: 8),
                      ],
                      FilledButton.tonal(
                        onPressed: () => _grant('notification'),
                        child: Text(tr(s, 'grant')),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ], showHeaderIcon: false),
      ]),
    );
  }
}

class DashboardPage extends StatefulWidget {
  final AppState s;

  const DashboardPage(this.s, {super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  int _mode = 0; // 0 = Connect, 1 = Live Monitor
  bool showPassword = false;

  Future<void> _toggleServer() async {
    final s = widget.s;
    try {
      if (s.running) {
        await s.stop();
      } else {
        await s.refresh();
        if (s.availableIps.isEmpty) {
          if (mounted) notice(context, tr(s, 'wifiRequired'));
          return;
        }
        if (!s.ftps && await confirm(context, tr(s, 'unencryptedFtpWarning'), s)) {
          await s.start();
        } else if (s.ftps) {
          await s.start();
        }
      }
    } catch (e) {
      if (mounted) notice(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final colors = Theme.of(context).colorScheme;
    final status = s.starting
        ? tr(s, 'starting')
        : s.running
        ? tr(s, 'running')
        : tr(s, 'stopped');
    final statusColor = s.running
        ? AppTheme.successColor
        : s.starting
        ? AppTheme.infoColor
        : colors.outline;
    final elapsedMinutes = Duration(milliseconds: s.sessionElapsedMs).inMinutes;

    return Column(
      children: [
        // Top Compact Telemetry Strip
        Container(
          margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.outlineVariant),
          ),
          child: Row(
            children: [
              _miniMetric(
                context,
                Icons.devices_rounded,
                '${s.clientsCount}/${s.maxClients}',
                colors.primary,
              ),
              _stripDivider(colors),
              _miniMetric(
                context,
                Icons.arrow_upward_rounded,
                sizeText(s.totalUploaded),
                AppTheme.successColor,
              ),
              _stripDivider(colors),
              _miniMetric(
                context,
                Icons.arrow_downward_rounded,
                sizeText(s.totalDownloaded),
                colors.secondary,
              ),
              _stripDivider(colors),
              _miniMetric(
                context,
                Icons.timer_outlined,
                trf(s, 'minutesShort', {'count': elapsedMinutes}),
                colors.onSurfaceVariant,
              ),
            ],
          ),
        ),

        // Segmented Mode Switcher
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment<int>(
                  value: 0,
                  icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                  label: Text(tr(s, 'address'), maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                ButtonSegment<int>(
                  value: 1,
                  icon: const Icon(Icons.speed_rounded, size: 18),
                  label: Text(
                    '${tr(s, 'transfers')} (${s.liveTransfers.length})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (selection) => setState(() => _mode = selection.first),
            ),
          ),
        ),

        // Scrollable Workspace Stage
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
            children: [
              if (s.revokedNames.isNotEmpty) ...[
                _alertBanner(
                  context,
                  icon: Icons.folder_off_rounded,
                  title: tr(s, 'accessRevoked'),
                  body: s.revokedNames.join(', '),
                  action: FilledButton.tonal(
                    onPressed: () async {
                      await s.chooseUploadFolder();
                      await s.checkPersistedAccess();
                    },
                    child: Text(tr(s, 'reselectFolder')),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (s.lastError.isNotEmpty) ...[
                _alertBanner(
                  context,
                  icon: Icons.error_outline_rounded,
                  title: tr(s, 'error'),
                  body: s.lastError,
                ),
                const SizedBox(height: 10),
              ],
              if (_mode == 0) _buildConnectStage(context, s) else _buildMonitorStage(context, s),
            ],
          ),
        ),

        // Docked Bottom Control Bar (Thumb-Zone)
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border(top: BorderSide(color: colors.outlineVariant)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: statusColor),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            status,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(
                              context,
                            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: isAppActive
                                ? colors.primaryContainer
                                : colors.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isAppActive ? tr(s, 'proEdition') : tr(s, 'free'),
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: isAppActive
                                  ? colors.onPrimaryContainer
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.ftps ? tr(s, 'encrypted') : tr(s, 'plaintext'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: s.running ? AppTheme.errorColor : colors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: s.starting ? null : _toggleServer,
                icon: Icon(s.running ? Icons.stop_rounded : Icons.play_arrow_rounded, size: 20),
                label: Text(s.running ? tr(s, 'stop') : tr(s, 'start')),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildConnectStage(BuildContext context, AppState s) {
    final colors = Theme.of(context).colorScheme;
    final hasAddress = s.running && s.address.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Network Interface Chips
        Row(
          children: [
            Text(
              tr(s, 'networkInterface'),
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        if (s.availableIps.isNotEmpty) ...[
          const SizedBox(height: 4),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: s.availableIps.map((item) {
                final ip = item['ip'] ?? '';
                final selected = ip == s.effectiveIp;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    selected: selected,
                    label: Text('${item['label']} · $ip'),
                    onSelected: (_) => s.selectIp(ip),
                  ),
                );
              }).toList(),
            ),
          ),
        ] else ...[
          const SizedBox(height: 4),
          ChoiceChip(
            selected: s.effectiveIp != 'Unavailable',
            label: Text(s.effectiveIp == 'Unavailable' ? tr(s, 'notAvailable') : s.effectiveIp),
            onSelected: null,
          ),
        ],
        const SizedBox(height: 12),

        // QR & Address Focus Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: hasAddress
                  ? AppTheme.successColor.withValues(alpha: 0.45)
                  : colors.outlineVariant,
            ),
          ),
          child: hasAddress
              ? Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: colors.outlineVariant),
                      ),
                      child: QrImageView(data: s.address, size: 164, backgroundColor: Colors.white),
                    ),
                    const SizedBox(height: 14),
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: s.address));
                        notice(context, tr(s, 'copy'));
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: colors.outlineVariant),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: SelectableText(
                                s.address,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(Icons.copy_rounded, size: 18, color: colors.primary),
                          ],
                        ),
                      ),
                    ),
                  ],
                )
              : Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerHigh,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.qr_code_2_rounded, size: 36, color: colors.outline),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      tr(s, 'stopped'),
                      textAlign: TextAlign.center,
                      style: Theme.of(
                        context,
                      ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      s.effectiveIp == 'Unavailable' ? tr(s, 'notAvailable') : s.effectiveIp,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),
        ),

        const SizedBox(height: 12),

        // Credentials Strip
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.outlineVariant),
          ),
          child: s.anonymous
              ? Row(
                  children: [
                    iconBadge(context, Icons.no_accounts_outlined, size: 18),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        tr(s, 'readOnly'),
                        style: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
                      ),
                    ),
                  ],
                )
              : Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr(s, 'user'),
                                style: Theme.of(
                                  context,
                                ).textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                s.username,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: tr(s, 'copy'),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: s.username));
                            notice(context, tr(s, 'copy'));
                          },
                          icon: const Icon(Icons.copy_rounded, size: 18),
                        ),
                      ],
                    ),
                    const Divider(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr(s, 'password'),
                                style: Theme.of(
                                  context,
                                ).textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                showPassword ? s.activePassword : '••••••••',
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: showPassword ? tr(s, 'hide') : tr(s, 'show'),
                          onPressed: () => setState(() => showPassword = !showPassword),
                          icon: Icon(
                            showPassword ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                            size: 18,
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: tr(s, 'copy'),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: s.activePassword));
                            notice(context, tr(s, 'copy'));
                          },
                          icon: const Icon(Icons.copy_rounded, size: 18),
                        ),
                      ],
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildMonitorStage(BuildContext context, AppState s) {
    final colors = Theme.of(context).colorScheme;
    final totalTraffic = s.totalUploaded + s.totalDownloaded;
    final uploadRatio = totalTraffic > 0 ? s.totalUploaded / totalTraffic : 0.5;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Live Throughput & Traffic Ratio Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr(s, 'uploaded'),
                          style: Theme.of(
                            context,
                          ).textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${sizeText(s.uploadRate)}/s ↑',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppTheme.successColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          tr(s, 'downloaded'),
                          style: Theme.of(
                            context,
                          ).textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${sizeText(s.downloadRate)}/s ↓',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: colors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 8,
                  child: Row(
                    children: [
                      Expanded(
                        flex: (uploadRatio * 100).round().clamp(1, 99),
                        child: Container(color: AppTheme.successColor),
                      ),
                      const SizedBox(width: 2),
                      Expanded(
                        flex: ((1 - uploadRatio) * 100).round().clamp(1, 99),
                        child: Container(color: colors.primary),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        if (s.liveTransfers.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: colors.outlineVariant),
            ),
            child: Column(
              children: [
                Icon(Icons.swap_horiz_rounded, size: 32, color: colors.outline),
                const SizedBox(height: 8),
                Text(
                  tr(s, 'none'),
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
                ),
              ],
            ),
          ),

        ...s.liveTransfers.entries.map((item) {
          final e = item.value;
          final bytes = (e['bytes'] as num?)?.toDouble() ?? 0;
          final size = (e['size'] as num?)?.toDouble() ?? 0;
          final progress = size > 0 ? (bytes / size).clamp(0.0, 1.0) : null;
          final isUpload = (e['direction'] ?? '').toString().toLowerCase().contains('up');
          final accent = isUpload ? AppTheme.successColor : colors.primary;

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        isUpload ? Icons.upload_rounded : Icons.download_rounded,
                        color: accent,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          (e['filename'] ?? '').toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: tr(s, 'cancelTransfer'),
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () => s.cancel(item.key),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      color: accent,
                      backgroundColor: colors.surfaceContainerHigh,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${e['direction']} · ${sizeText(bytes)}${size > 0 ? ' / ${sizeText(size)}' : ''} · ${sizeText((e['speedBytesPerSecond'] as num?) ?? 0)}/s',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _miniMetric(BuildContext context, IconData icon, String value, Color color) {
    return Expanded(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stripDivider(ColorScheme colors) => Container(
    width: 1,
    height: 16,
    margin: const EdgeInsets.symmetric(horizontal: 4),
    color: colors.outlineVariant,
  );

  Widget _alertBanner(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String body,
    Widget? action,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: colors.onErrorContainer, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: colors.onErrorContainer,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(body, style: TextStyle(color: colors.onErrorContainer, fontSize: 12)),
                if (action != null) ...[const SizedBox(height: 8), action],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ServerPage extends StatefulWidget {
  final AppState s;

  const ServerPage(this.s, {super.key});

  @override
  State<ServerPage> createState() => _ServerPageState();
}

class _ServerPageState extends State<ServerPage> {
  int _tab = 0; // 0: Storage, 1: Access, 2: Network, 3: Rules
  bool selectingShares = false;
  final Set<String> selectedShareUris = {};

  Future<void> _editNumber(
    BuildContext c,
    String title,
    String key,
    int current, {
    int min = 1024,
    int max = 65535,
  }) async {
    final s = widget.s;
    final text = await askText(c, s, title, initial: '$current', number: true);
    if (text == null) return;
    final n = int.tryParse(text);
    if (n == null || n < min || n > max) {
      if (c.mounted) notice(c, trf(s, 'enterNumberBetween', {'min': min, 'max': max}));
      return;
    }
    await s.saveInt(key, n);
    if (s.running && c.mounted) notice(c, tr(s, 'restart'));
  }

  Future<void> _editNonNegative(BuildContext c, String title, String key, int current) async {
    final s = widget.s;
    final raw = await askText(c, s, title, initial: '$current', number: true);
    if (raw == null) return;
    final v = int.tryParse(raw);
    if (v == null || v < 0 || v > 100000000) {
      if (c.mounted) notice(c, tr(s, 'enterNumberFromZero'));
      return;
    }
    await s.saveInt(key, v);
    if (s.running && c.mounted) notice(c, tr(s, 'restart'));
  }

  Future<void> _editString(BuildContext c, String title, String key, String current) async {
    final s = widget.s;
    final v = await askText(c, s, title, initial: current);
    if (v != null && v.isNotEmpty) {
      await s.saveString(key, v);
      if (s.running && c.mounted) notice(c, tr(s, 'restart'));
    }
  }

  Widget _cardShell(BuildContext context, {required Widget child, Color? borderColor, Color? color}) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: color ?? colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: borderColor ?? colors.outlineVariant,
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }

  Widget _miniStatusChip(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Color color,
    bool filled = false,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: filled ? color.withValues(alpha: 0.14) : colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: filled ? color.withValues(alpha: 0.35) : colors.outlineVariant,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: filled ? color : colors.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(BuildContext context, String text, {Widget? trailing}) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text.toUpperCase(),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  Widget _buildOverviewBanner(BuildContext context, AppState s) {
    final colors = Theme.of(context).colorScheme;
    return _cardShell(
      context,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(Icons.dns_rounded, color: colors.primary, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr(s, 'serverConfig'),
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        s.ftps ? tr(s, 'encrypted') : tr(s, 'plaintext'),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: s.ftps ? AppTheme.successColor : colors.onSurfaceVariant,
                          fontWeight: s.ftps ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: s.running
                        ? AppTheme.successColor.withValues(alpha: 0.14)
                        : colors.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: s.running ? AppTheme.successColor : colors.outline,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        s.running ? tr(s, 'running') : tr(s, 'stopped'),
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: s.running ? AppTheme.successColor : colors.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _miniStatusChip(
                  context,
                  icon: s.ftps ? Icons.verified_user_rounded : Icons.lock_open_rounded,
                  label: s.ftps ? 'FTPS' : 'FTP',
                  color: s.ftps ? AppTheme.successColor : colors.onSurfaceVariant,
                  filled: s.ftps,
                ),
                _miniStatusChip(
                  context,
                  icon: Icons.lan_outlined,
                  label: ':${s.port}',
                  color: colors.primary,
                ),
                _miniStatusChip(
                  context,
                  icon: Icons.group_outlined,
                  label: '${s.maxClients} max',
                  color: colors.onSurfaceVariant,
                ),
                _miniStatusChip(
                  context,
                  icon: s.uploadFolder != null
                      ? Icons.folder_rounded
                      : Icons.folder_off_outlined,
                  label: s.uploadFolder != null ? s.uploadFolder!.name : tr(s, 'notSet'),
                  color: s.uploadFolder != null ? AppTheme.successColor : colors.error,
                  filled: s.uploadFolder == null,
                ),
              ],
            ),
            if (s.running) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: AppTheme.infoColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.infoColor.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline_rounded, size: 15, color: AppTheme.infoColor),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        tr(s, 'restart'),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCategorySwitcher(BuildContext context, AppState s) {
    final colors = Theme.of(context).colorScheme;
    final items = [
      (Icons.folder_outlined, tr(s, 'tabStorage')),
      (Icons.shield_outlined, tr(s, 'tabAccess')),
      (Icons.hub_outlined, tr(s, 'tabNetwork')),
      (Icons.tune_rounded, tr(s, 'tabRules')),
    ];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        children: List.generate(items.length, (idx) {
          final selected = _tab == idx;
          final item = items[idx];
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _tab = idx),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
                decoration: BoxDecoration(
                  color: selected ? colors.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      item.$1,
                      size: 18,
                      color: selected ? colors.onPrimary : colors.onSurfaceVariant,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontSize: 11,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                        color: selected ? colors.onPrimary : colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildStorageView(BuildContext context, AppState s) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionLabel(context, tr(s, 'uploadFolder')),
        _cardShell(
          context,
          borderColor: s.uploadFolder != null
              ? colors.outlineVariant
              : colors.error.withValues(alpha: 0.45),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: (s.uploadFolder != null ? AppTheme.successColor : colors.error)
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        s.uploadFolder != null
                            ? Icons.drive_folder_upload_rounded
                            : Icons.folder_off_outlined,
                        color: s.uploadFolder != null ? AppTheme.successColor : colors.error,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.uploadFolder?.name ?? tr(s, 'notSet'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            tr(s, 'uploadFolderShortHelp'),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.all(6),
                          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                          tooltip: tr(s, 'choose'),
                          icon: Icon(Icons.edit_outlined, size: 19, color: colors.primary),
                          onPressed: () async {
                            try {
                              await s.chooseUploadFolder();
                            } catch (e) {
                              if (context.mounted) notice(context, e.toString());
                            }
                          },
                        ),
                        if (s.uploadFolder != null) ...[
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.all(6),
                            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                            tooltip: tr(s, 'showInExplorer'),
                            icon: Icon(Icons.visibility_outlined, size: 19, color: colors.primary),
                            onPressed: () async {
                              try {
                                await s.openUploadFolder();
                              } catch (e) {
                                if (context.mounted) notice(context, tr(s, 'fileManagerUnavailable'));
                              }
                            },
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.all(6),
                            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                            tooltip: tr(s, 'removeUploadFolder'),
                            icon: Icon(Icons.delete_outline_rounded, size: 19, color: colors.error),
                            onPressed: () async {
                              if (await confirm(context, tr(s, 'confirmRemoveUploadFolder'), s)) {
                                await s.clearUploadFolder();
                              }
                            },
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    tr(s, 'uploadFolderHelp'),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      height: 1.35,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                const Divider(height: 1),
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 2),
                  title: Text(
                    tr(s, 'includePreviousFiles'),
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  subtitle: Text(
                    tr(s, 'includePreviousFilesHelp'),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      height: 1.3,
                    ),
                  ),
                  value: s.includePreviousUploadFiles,
                  onChanged: (v) async {
                    await s.saveBool('includePreviousUploadFiles', v);
                    if (s.running && context.mounted) notice(context, tr(s, 'restart'));
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        _sectionLabel(
          context,
          tr(s, 'share'),
          trailing: s.shares.isNotEmpty
              ? TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () {
                    setState(() {
                      selectingShares = !selectingShares;
                      if (!selectingShares) selectedShareUris.clear();
                    });
                  },
                  icon: Icon(
                    selectingShares ? Icons.check_rounded : Icons.checklist_rounded,
                    size: 16,
                  ),
                  label: Text(selectingShares ? tr(s, 'done') : tr(s, 'select')),
                )
              : null,
        ),
        _cardShell(
          context,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (s.shares.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
                    child: Column(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            Icons.folder_copy_outlined,
                            color: colors.onSurfaceVariant,
                            size: 24,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          tr(s, 'noShares'),
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          tr(s, 'sharedHelp'),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  )
                else ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                    child: Text(
                      trf(s, 'itemsCount', {'count': s.shares.length}),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  ...s.shares.map((e) {
                    final checked = selectedShareUris.contains(e.uri);
                    final isSelected = selectingShares && checked;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: colors.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: isSelected ? colors.primary : colors.outlineVariant,
                            width: isSelected ? 1.8 : 1.0,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.fromLTRB(12, 2, 6, 2),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        leading: Icon(
                          e.tree ? Icons.folder_outlined : Icons.insert_drive_file_outlined,
                          color: colors.onSurfaceVariant,
                          size: 22,
                        ),
                        title: Text(
                          e.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          e.tree ? tr(s, 'folder') : tr(s, 'file'),
                          style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
                        ),
                        onLongPress: () {
                          setState(() {
                            selectingShares = true;
                            selectedShareUris.add(e.uri);
                          });
                        },
                        onTap: selectingShares
                            ? () {
                                setState(() {
                                  if (checked) {
                                    selectedShareUris.remove(e.uri);
                                  } else {
                                    selectedShareUris.add(e.uri);
                                  }
                                });
                              }
                            : null,
                        trailing: selectingShares
                            ? Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: isSelected ? colors.primary : Colors.transparent,
                                    border: Border.all(
                                      color: isSelected ? colors.primary : colors.outline,
                                      width: 1.8,
                                    ),
                                  ),
                                  child: isSelected
                                      ? Icon(Icons.check_rounded, size: 14, color: colors.onPrimary)
                                      : null,
                                ),
                              )
                            : IconButton(
                                tooltip: tr(s, 'remove'),
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  size: 19,
                                  color: colors.error,
                                ),
                                onPressed: () async {
                                  if (await confirm(
                                    context,
                                    trf(s, 'confirmRemoveShare', {'name': e.name}),
                                    s,
                                  )) {
                                    await s.removeShare(e.uri);
                                  }
                                },
                              ),
                        ),
                      ),
                    );
                  }),
                ],
                const SizedBox(height: 4),
                if (selectingShares)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                setState(() {
                                  if (selectedShareUris.length == s.shares.length) {
                                    selectedShareUris.clear();
                                  } else {
                                    selectedShareUris.addAll(s.shares.map((e) => e.uri));
                                  }
                                });
                              },
                              icon: Icon(
                                selectedShareUris.length == s.shares.length
                                    ? Icons.remove_done_rounded
                                    : Icons.done_all_rounded,
                                size: 18,
                              ),
                              label: Text(
                                selectedShareUris.length == s.shares.length
                                    ? tr(s, 'deselectAll')
                                    : tr(s, 'selectAll'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: () {
                              setState(() {
                                selectingShares = false;
                                selectedShareUris.clear();
                              });
                            },
                            child: Text(tr(s, 'cancel')),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.errorColor,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: selectedShareUris.isEmpty
                            ? null
                            : () async {
                                if (await confirm(
                                  context,
                                  trf(s, 'confirmRemoveSelectedShares', {
                                    'count': selectedShareUris.length,
                                  }),
                                  s,
                                )) {
                                  await s.removeShares(Set<String>.from(selectedShareUris));
                                  setState(() {
                                    selectedShareUris.clear();
                                    selectingShares = false;
                                  });
                                }
                              },
                        icon: const Icon(Icons.delete_outline_rounded, size: 18),
                        label: Text('${tr(s, 'removeSelected')} (${selectedShareUris.length})'),
                      ),
                    ],
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: () async => s.addShares(true),
                          icon: const Icon(Icons.create_new_folder_outlined, size: 18),
                          label: Text(
                            tr(s, 'addFolder'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: () async => s.addShares(false),
                          icon: const Icon(Icons.note_add_outlined, size: 18),
                          label: Text(
                            tr(s, 'addFiles'),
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
        ),
      ],
    );
  }

  Widget _buildAccessView(BuildContext context, AppState s) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionLabel(context, tr(s, 'security')),
        _cardShell(
          context,
          borderColor: s.ftps
              ? AppTheme.successColor.withValues(alpha: 0.5)
              : colors.outlineVariant,
          color: s.ftps ? AppTheme.successColor.withValues(alpha: 0.06) : colors.surface,
          child: Column(
            children: [
              SwitchListTile(
                secondary: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: (s.ftps ? AppTheme.successColor : colors.primary)
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    s.ftps ? Icons.verified_user_rounded : Icons.lock_outline_rounded,
                    color: s.ftps ? AppTheme.successColor : colors.primary,
                    size: 20,
                  ),
                ),
                title: Text(
                  tr(s, 'ftps'),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: s.ftps ? AppTheme.successColor : colors.onSurface,
                  ),
                ),
                subtitle: Text(
                  s.ftps ? tr(s, 'encrypted') : tr(s, 'plaintext'),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                activeThumbColor: Colors.white,
                activeTrackColor: AppTheme.successColor,
                value: s.ftps,
                onChanged: (v) async {
                  await s.saveBool('ftps', v);
                  if (context.mounted && s.running) notice(context, tr(s, 'restart'));
                },
              ),
              if (s.ftps) ...[
                Divider(color: AppTheme.successColor.withValues(alpha: 0.25), height: 1),
                ListTile(
                  leading: const Icon(Icons.workspace_premium_outlined, color: AppTheme.successColor),
                  title: Text(
                    tr(s, 'cert'),
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  subtitle: Text(
                    s.certificateUri.isNotEmpty
                        ? tr(s, 'customCertSelected')
                        : tr(s, 'builtinCertHint'),
                  ),
                  trailing: s.certificateUri.isNotEmpty
                      ? IconButton(
                          tooltip: tr(s, 'useBuiltinCert'),
                          icon: const Icon(Icons.restore_rounded, color: AppTheme.successColor),
                          onPressed: () async {
                            await s.clearCertificate();
                            if (context.mounted && s.running) notice(context, tr(s, 'restart'));
                          },
                        )
                      : const Icon(Icons.upload_file_rounded, color: AppTheme.successColor),
                  onTap: () async => s.pickCertificate(),
                ),
                if (s.certificateUri.isNotEmpty) ...[
                  Divider(color: AppTheme.successColor.withValues(alpha: 0.25), height: 1),
                  ListTile(
                    leading: const Icon(Icons.key_rounded, color: AppTheme.successColor),
                    title: Text(
                      tr(s, 'certPassword'),
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                    ),
                    trailing: editBadge(context),
                    onTap: () async {
                      final p = await askText(context, s, tr(s, 'certPassword'), secret: true);
                      if (p != null) await s.setCertPassword(p);
                    },
                  ),
                ],
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
        _sectionLabel(context, tr(s, 'credentials')),
        _cardShell(
          context,
          child: Column(
            children: [
              ListTile(
                leading: iconBadge(context, Icons.person_outline_rounded),
                title: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(tr(s, 'user'), style: const TextStyle(fontWeight: FontWeight.w600)),
                    ),
                    const SizedBox(width: 6),
                    proBadge(context, s),
                  ],
                ),
                subtitle: Text(s.username),
                trailing: s.isPro ? editBadge(context) : const Icon(Icons.lock_outline, size: 18),
                onTap: () {
                  if (!s.isPro) {
                    showProRequired(context, s);
                    return;
                  }
                  _editString(context, tr(s, 'user'), 'username', s.username);
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: iconBadge(context, Icons.password_rounded),
                title: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        tr(s, 'password'),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 6),
                    proBadge(context, s),
                  ],
                ),
                subtitle: Text(s.isPro ? '••••••••' : AppState.defaultPassword),
                trailing: s.isPro ? editBadge(context) : const Icon(Icons.lock_outline, size: 18),
                onTap: () async {
                  if (!s.isPro) {
                    showProRequired(context, s);
                    return;
                  }
                  final text = await askText(context, s, tr(s, 'password'), secret: true);
                  if (text != null && text.isNotEmpty) {
                    await s.setPassword(text);
                    if (context.mounted) notice(context, tr(s, 'restart'));
                  }
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: iconBadge(context, Icons.group_add_outlined),
                title: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        tr(s, 'extraUsers'),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 6),
                    proBadge(context, s),
                  ],
                ),
                subtitle: Text(trf(s, 'accountsCount', {'count': s.extraUsers.length})),
                trailing: Icon(
                  s.isPro ? Icons.chevron_right_rounded : Icons.lock_outline,
                  size: s.isPro ? 22 : 18,
                ),
                onTap: () {
                  if (!s.isPro) {
                    showProRequired(context, s);
                    return;
                  }
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => ExtraUsersPage(s)),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _sectionLabel(context, tr(s, 'guest')),
        _cardShell(
          context,
          child: Column(
            children: [
              SwitchListTile(
                secondary: iconBadge(
                  context,
                  Icons.no_accounts_outlined,
                  color: s.anonymous ? colors.primary : colors.onSurfaceVariant,
                ),
                title: Text(
                  tr(s, 'anonymous'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(tr(s, 'readOnly')),
                value: s.anonymous,
                onChanged: (v) async {
                  await s.saveBool('anonymous', v);
                  if (context.mounted && s.running) notice(context, tr(s, 'restart'));
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: iconBadge(context, Icons.admin_panel_settings_outlined),
                title: Text(
                  tr(s, 'changeGuestPermissions'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(tr(s, 'guestPermsHelp')),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  if (s.running) {
                    notice(context, tr(s, 'stopServerFirst'));
                    return;
                  }
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => AnonymousPermissionsPage(s)),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _metricTile(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
    required String helper,
    required VoidCallback onTap,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Expanded(
      child: _cardShell(
        context,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 18, color: colors.primary),
                    const Spacer(),
                    Icon(Icons.edit_outlined, size: 15, color: colors.onSurfaceVariant),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  helper,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNetworkView(BuildContext context, AppState s) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionLabel(context, tr(s, 'networkAndPorts')),
        Row(
          children: [
            _metricTile(
              context,
              icon: Icons.tag_rounded,
              label: tr(s, 'port'),
              value: '${s.port}',
              helper: tr(s, 'portHelp'),
              onTap: () => _editNumber(context, tr(s, 'port'), 'port', s.port),
            ),
            const SizedBox(width: 10),
            _metricTile(
              context,
              icon: Icons.devices_rounded,
              label: tr(s, 'maxClients'),
              value: '${s.maxClients}',
              helper: tr(s, 'maxClientsHelp'),
              onTap: () => _editNumber(
                context,
                tr(s, 'maxClients'),
                'maxClients',
                s.maxClients,
                min: 1,
                max: 20,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _cardShell(
          context,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.swap_horiz_rounded, size: 18, color: colors.primary),
                    const SizedBox(width: 8),
                    Text(
                      tr(s, 'passive'),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  tr(s, 'passiveHelp'),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _editNumber(
                          context,
                          tr(s, 'passiveRangeStart'),
                          'passiveFrom',
                          s.passiveFrom,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: colors.outlineVariant),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${s.passiveFrom}',
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              Icon(Icons.edit_outlined, size: 16, color: colors.primary),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        '–',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _editNumber(
                          context,
                          tr(s, 'passiveRangeEnd'),
                          'passiveTo',
                          s.passiveTo,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: colors.outlineVariant),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${s.passiveTo}',
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              Icon(Icons.edit_outlined, size: 16, color: colors.primary),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _limitTile(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Expanded(
      child: _cardShell(
        context,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(11),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 17, color: colors.primary),
                const SizedBox(height: 8),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRulesView(BuildContext context, AppState s) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionLabel(context, tr(s, 'permissions')),
        if (s.anonymous)
          _cardShell(
            context,
            borderColor: colors.primary.withValues(alpha: 0.35),
            color: colors.primary.withValues(alpha: 0.06),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded, color: colors.primary, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      tr(s, 'guestPermsActiveNotice'),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      if (s.running) {
                        notice(context, tr(s, 'stopServerFirst'));
                        return;
                      }
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => AnonymousPermissionsPage(s)),
                      );
                    },
                    child: Text(tr(s, 'tabAccess')),
                  ),
                ],
              ),
            ),
          )
        else
          _cardShell(
            context,
            child: Column(
              children: [
                ...AppState.permissionNames.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final name = entry.value;
                  final isBasic = name == 'upload' || name == 'download';
                  final locked = !isBasic && !s.isPro;
                  return Column(
                    children: [
                      if (idx > 0) const Divider(height: 1),
                      SwitchListTile(
                        dense: true,
                        title: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                tr(s, 'op_$name'),
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                            if (!isBasic) ...[
                              const SizedBox(width: 6),
                              proBadge(context, s),
                            ],
                          ],
                        ),
                        value: s.effectiveOperationAllowed(name),
                        onChanged: (v) async {
                          if (locked) {
                            showProRequired(context, s);
                            return;
                          }
                          await s.saveOperation(name, v);
                          if (context.mounted && s.running) notice(context, tr(s, 'restart'));
                        },
                      ),
                    ],
                  );
                }),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  color: colors.surfaceContainerLow,
                  child: Text(
                    tr(s, 'permissionsEnforcedNote'),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 20),
        _sectionLabel(context, tr(s, 'limitsTitle')),
        Row(
          children: [
            _limitTile(
              context,
              icon: Icons.data_usage_rounded,
              label: tr(s, 'uploadLimit'),
              value: s.maxUploadMb == 0 ? tr(s, 'unlimited') : '${s.maxUploadMb} MiB',
              onTap: () => _editNonNegative(
                context,
                tr(s, 'uploadLimit'),
                'maxUploadMb',
                s.maxUploadMb,
              ),
            ),
            const SizedBox(width: 8),
            _limitTile(
              context,
              icon: Icons.upload_rounded,
              label: tr(s, 'uploadSpeed'),
              value: s.uploadLimitKbps == 0 ? tr(s, 'unlimited') : '${s.uploadLimitKbps} KiB/s',
              onTap: () => _editNonNegative(
                context,
                tr(s, 'uploadSpeed'),
                'uploadLimitKbps',
                s.uploadLimitKbps,
              ),
            ),
            const SizedBox(width: 8),
            _limitTile(
              context,
              icon: Icons.download_rounded,
              label: tr(s, 'downloadSpeed'),
              value: s.downloadLimitKbps == 0 ? tr(s, 'unlimited') : '${s.downloadLimitKbps} KiB/s',
              onTap: () => _editNonNegative(
                context,
                tr(s, 'downloadSpeed'),
                'downloadLimitKbps',
                s.downloadLimitKbps,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _sectionLabel(context, tr(s, 'rulesIpTitle')),
        _cardShell(
          context,
          child: Column(
            children: [
              ListTile(
                leading: iconBadge(context, Icons.verified_outlined, color: AppTheme.successColor),
                title: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        tr(s, 'allowedCidrs'),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 6),
                    proBadge(context, s),
                  ],
                ),
                subtitle: Text(
                  s.allowCidrs.isEmpty ? tr(s, 'allLocalClients') : s.allowCidrs,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Icon(
                  s.isPro ? Icons.chevron_right_rounded : Icons.lock_outline,
                  size: s.isPro ? 22 : 18,
                ),
                onTap: () {
                  if (!s.isPro) {
                    showProRequired(context, s);
                    return;
                  }
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => IpRulesPage(s, isAllow: true)),
                  );
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: iconBadge(context, Icons.block_rounded, color: colors.error),
                title: Text(
                  tr(s, 'blockedCidrs'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  s.blockCidrs.isEmpty ? tr(s, 'none') : s.blockCidrs,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => IpRulesPage(s, isAllow: false)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _cardShell(
          context,
          child: ListTile(
            leading: iconBadge(context, Icons.bookmarks_outlined),
            title: Text(
              tr(s, 'profiles'),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(tr(s, 'profilesShortHelp')),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => ProfilesPage(s)),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final body = switch (_tab) {
      0 => _buildStorageView(context, s),
      1 => _buildAccessView(context, s),
      2 => _buildNetworkView(context, s),
      _ => _buildRulesView(context, s),
    };
    return pageList([
      _buildOverviewBanner(context, s),
      const SizedBox(height: 14),
      _buildCategorySwitcher(context, s),
      const SizedBox(height: 18),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        child: KeyedSubtree(
          key: ValueKey(_tab),
          child: body,
        ),
      ),
    ]);
  }
}

class AnonymousPermissionsPage extends StatelessWidget {
  final AppState s;

  const AnonymousPermissionsPage(this.s, {super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: s,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: Text(tr(s, 'anonymousPermissions'))),
        body: pageList([
          section(context, tr(s, 'anonymousPermissions'), [
            ...AppState.permissionNames.map((name) {
              final isBasic = name == 'upload' || name == 'download';
              final locked = !isBasic && !s.isPro;
              return SwitchListTile(
                title: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        tr(s, 'op_$name'),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    if (!isBasic) ...[
                      const SizedBox(width: 6),
                      proBadge(context, s),
                    ],
                  ],
                ),
                value: s.effectiveAnonymousOperationAllowed(name),
                onChanged: (v) async {
                  if (locked) {
                    showProRequired(context, s);
                    return;
                  }
                  await s.saveAnonymousOperation(name, v);
                },
              );
            }),
          ], showHeaderIcon: false),
        ]),
      ),
    );
  }
}

class SettingsPage extends StatelessWidget {
  final AppState s;

  const SettingsPage(this.s, {super.key});

  Widget _buildProCard(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gradientColors = isDark
        ? const [Color(0xFF0F172A), Color(0xFF1E3A8A), Color(0xFF1D4ED8)]
        : const [Color(0xFF1E3A8A), Color(0xFF1E40AF), Color(0xFF2563EB)];
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: gradientColors,
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: const Color(0xFF60A5FA).withValues(alpha: isDark ? 0.35 : 0.45),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF1E40AF).withValues(alpha: isDark ? 0.35 : 0.28),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProPage(s))),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
                        ),
                        child: const Icon(
                          Icons.workspace_premium_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          tr(s, 'pro'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.32)),
                        ),
                        child: const Text(
                          'PRO',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    tr(s, 'proCardSubtitle'),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.90),
                      fontSize: 13.5,
                      height: 1.38,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: ['FTPS', 'Users & IP', 'Profiles'].map((label) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.check_rounded, size: 13, color: Colors.white),
                            const SizedBox(width: 4),
                            Text(
                              label,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF1E3A8A),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProPage(s))),
                      icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                      label: Text(
                        tr(s, 'upgradeNow'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return pageList([
      _buildProCard(context),
      section(context, tr(s, 'appearance'), [
        ListTile(
          title: Text(tr(s, 'theme'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(tr(s, s.themeMode)),
          trailing: DropdownButton<String>(
            value: s.themeMode,
            items: [
              'system',
              'light',
              'dark',
            ].map((e) => DropdownMenuItem(value: e, child: Text(tr(s, e)))).toList(),
            onChanged: (v) {
              if (v != null) s.saveString('theme', v);
            },
          ),
        ),
        ListTile(
          title: Text(tr(s, 'language'), style: const TextStyle(fontWeight: FontWeight.w600)),
          trailing: DropdownButton<String>(
            value: s.language,
            items: [
              DropdownMenuItem(value: 'en', child: Text(tr(s, 'lang_en'))),
              DropdownMenuItem(value: 'az', child: Text(tr(s, 'lang_az'))),
              DropdownMenuItem(value: 'tr', child: Text(tr(s, 'lang_tr'))),
              DropdownMenuItem(value: 'ru', child: Text(tr(s, 'lang_ru'))),
            ],
            onChanged: (v) {
              if (v != null) s.saveString('language', v);
            },
          ),
        ),
        ListTile(
          title: Text(tr(s, 'date'), style: const TextStyle(fontWeight: FontWeight.w600)),
          trailing: DropdownButton<String>(
            value: s.dateFormat,
            items: const [
              'yyyy-MM-dd',
              'dd.MM.yyyy',
              'MM/dd/yyyy',
            ].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
            onChanged: (v) {
              if (v != null) s.saveString('date', v);
            },
          ),
        ),
        ListTile(
          title: Text(tr(s, 'clock'), style: const TextStyle(fontWeight: FontWeight.w600)),
          trailing: DropdownButton<String>(
            value: s.timeFormat,
            items: [
              DropdownMenuItem(value: '24', child: Text(tr(s, 'clock24'))),
              DropdownMenuItem(value: '12', child: Text(tr(s, 'clock12'))),
            ],
            onChanged: (v) {
              if (v != null) s.saveString('clock', v);
            },
          ),
        ),
      ], showHeaderIcon: false),
      section(context, tr(s, 'lock'), [
        ListTile(
          title: Text(
            tr(s, s.hasPin ? 'changePin' : 'setPin'),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PinPadPage(s, mode: s.hasPin ? PinMode.changePin : PinMode.setPin),
            ),
          ),
        ),
        if (s.hasPin)
          ListTile(
            title: Text(tr(s, 'deletePin'), style: const TextStyle(fontWeight: FontWeight.w600)),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => PinPadPage(s, mode: PinMode.deletePin)),
            ),
          ),
      ], showHeaderIcon: false),
      section(context, tr(s, 'notification'), [
        SwitchListTile(
          title: Text(
            tr(s, 'notification'),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            s.notificationsEnabled
                ? tr(s, 'notificationsOnHelp')
                : s.notificationGranted
                ? tr(s, 'notificationsOffHelp')
                : tr(s, 'notificationOptional'),
          ),
          value: s.notificationsEnabled,
          onChanged: (v) async {
            final ok = await s.setNotificationsEnabled(v);
            if (v && !ok && context.mounted) {
              notice(context, tr(s, 'enableNotificationsInSettings'));
            }
          },
        ),
        SwitchListTile(
          title: Text(tr(s, 'hourlyReminder'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(
            tr(
              s,
              s.notificationsEnabled ? 'hourlyReminderHelp' : 'hourlyReminderNeedsPermission',
            ),
          ),
          value: s.hourlyReminder,
          onChanged: s.notificationsEnabled
              ? (v) async {
                  try {
                    await s.setHourlyReminder(v);
                  } catch (e) {
                    if (context.mounted) notice(context, e.toString());
                  }
                }
              : null,
        ),
      ], showHeaderIcon: false),
      section(context, tr(s, 'general'), [
        ListTile(
          title: Text(tr(s, 'retention'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(trf(s, 'daysCount', {'count': s.retention})),
          trailing: DropdownButton<int>(
            value: s.retention,
            items: const [7, 30, 90]
                .map(
                  (e) => DropdownMenuItem(value: e, child: Text(trf(s, 'daysCount', {'count': e}))),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) s.setRetention(v);
            },
          ),
        ),
        ...['start', 'stop'].map(
          (operation) => Column(
            children: [
              ListTile(
                title: Text(
                  operation == 'start' ? tr(s, 'scheduledStart') : tr(s, 'scheduledStop'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(s.scheduleTime(operation)),
                trailing: Switch(
                  value: s.scheduleEnabled(operation),
                  onChanged: (enabled) async {
                    final time = s.scheduleTime(operation).split(':');
                    await s.setDailySchedule(
                      operation,
                      int.parse(time[0]),
                      int.parse(time[1]),
                      enabled,
                    );
                    if (context.mounted) notice(context, tr(s, 'scheduleNotice'));
                  },
                ),
                onTap: () async {
                  final parts = s.scheduleTime(operation).split(':');
                  final choice = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])),
                  );
                  if (choice != null) {
                    await s.setDailySchedule(operation, choice.hour, choice.minute, true);
                    if (context.mounted) notice(context, tr(s, 'scheduleNotice'));
                  }
                },
              ),
            ],
          ),
        ),
        SwitchListTile(
          title: Text(tr(s, 'autoStart'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(tr(s, 'autoStartHelp')),
          value: s.autoStart,
          onChanged: (v) async {
            try {
              await s.setBootStart(v);
            } catch (e) {
              if (context.mounted) notice(context, e.toString());
            }
          },
        ),
        SwitchListTile(
          title: Text(tr(s, 'autoReconnect'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(tr(s, 'autoReconnectHelp')),
          value: s.autoReconnect,
          onChanged: (v) async {
            try {
              await s.setAutoReconnect(v);
            } catch (e) {
              if (context.mounted) notice(context, e.toString());
            }
          },
        ),
      ], showHeaderIcon: false),
      section(context, tr(s, 'security'), [
        ListTile(
          title: Text(tr(s, 'privacy'), style: const TextStyle(fontWeight: FontWeight.w600)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PrivacyPage(s))),
        ),
        ListTile(
          title: Text(tr(s, 'about'), style: const TextStyle(fontWeight: FontWeight.w600)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AboutPage(s))),
        ),
      ], showHeaderIcon: false),
    ]);
  }
}

enum PinMode { unlock, setPin, changePin, deletePin }

class PinPadPage extends StatefulWidget {
  final AppState s;
  final PinMode mode;

  const PinPadPage(this.s, {required this.mode, super.key});

  @override
  State<PinPadPage> createState() => _PinPadPageState();
}

class _PinPadPageState extends State<PinPadPage> {
  String entered = '';
  String firstPin = '';
  int step = 0;
  bool busy = false;
  bool error = false;

  int get targetLength =>
      (widget.mode == PinMode.unlock ||
          widget.mode == PinMode.deletePin ||
          (widget.mode == PinMode.changePin && step == 0))
      ? widget.s.pinLength
      : 4;

  String get heading {
    final s = widget.s;
    switch (widget.mode) {
      case PinMode.unlock:
        return tr(s, 'unlock');
      case PinMode.deletePin:
        return tr(s, 'deletePin');
      case PinMode.setPin:
        return step == 0 ? tr(s, 'setPin') : tr(s, 'confirmPin');
      case PinMode.changePin:
        if (step == 0) return tr(s, 'currentPin');
        if (step == 1) return tr(s, 'changePin');
        return tr(s, 'confirmPin');
    }
  }

  String get subheading {
    final s = widget.s;
    switch (widget.mode) {
      case PinMode.unlock:
        return tr(s, 'pinUnlockSubheading');
      case PinMode.deletePin:
        return tr(s, 'pinDeleteSubheading');
      case PinMode.setPin:
        return step == 0 ? tr(s, 'pinSetEnter') : tr(s, 'pinSetReenter');
      case PinMode.changePin:
        if (step == 0) return tr(s, 'pinCurrentEnter');
        if (step == 1) return tr(s, 'pinNewEnter');
        return tr(s, 'pinNewReenter');
    }
  }

  Future<void> _tapDigit(String d) async {
    if (busy || entered.length >= targetLength) return;
    setState(() {
      entered += d;
      error = false;
    });
    if (entered.length == targetLength) {
      await _autoAccept();
    }
  }

  void _backspace() {
    if (busy || entered.isEmpty) return;
    setState(() {
      entered = entered.substring(0, entered.length - 1);
      error = false;
    });
  }

  void _clear() {
    if (busy || entered.isEmpty) return;
    setState(() {
      entered = '';
      error = false;
    });
  }

  Future<void> _autoAccept() async {
    final s = widget.s;
    final code = entered;
    setState(() => busy = true);

    if (widget.mode == PinMode.unlock) {
      final ok = await s.verifyPin(code);
      if (mounted) {
        setState(() {
          busy = false;
          if (!ok) {
            error = true;
            entered = '';
          }
        });
        if (!ok) notice(context, tr(s, 'invalidPin'));
      }
      return;
    }

    if (widget.mode == PinMode.deletePin) {
      final ok = await s.verifyPin(code);
      if (ok) {
        await s.deletePin();
        if (mounted) Navigator.pop(context);
      } else if (mounted) {
        setState(() {
          busy = false;
          error = true;
          entered = '';
        });
        notice(context, tr(s, 'invalidPin'));
      }
      return;
    }

    if (widget.mode == PinMode.setPin) {
      if (step == 0) {
        if (mounted) {
          setState(() {
            firstPin = code;
            entered = '';
            step = 1;
            busy = false;
          });
        }
      } else {
        if (code == firstPin) {
          await s.setPin(code);
          if (mounted) Navigator.pop(context);
        } else if (mounted) {
          setState(() {
            entered = '';
            firstPin = '';
            step = 0;
            busy = false;
            error = true;
          });
          notice(context, tr(s, 'pinsDoNotMatch'));
        }
      }
      return;
    }

    if (step == 0) {
      final ok = await s.verifyPin(code);
      if (mounted) {
        if (ok) {
          setState(() {
            entered = '';
            step = 1;
            busy = false;
          });
        } else {
          setState(() {
            entered = '';
            busy = false;
            error = true;
          });
          notice(context, tr(s, 'invalidPin'));
        }
      }
    } else if (step == 1) {
      if (mounted) {
        setState(() {
          firstPin = code;
          entered = '';
          step = 2;
          busy = false;
        });
      }
    } else {
      if (code == firstPin) {
        await s.setPin(code);
        if (mounted) Navigator.pop(context);
      } else if (mounted) {
        setState(() {
          entered = '';
          firstPin = '';
          step = 1;
          busy = false;
          error = true;
        });
        notice(context, tr(s, 'pinsDoNotMatch'));
      }
    }
  }

  Widget _keyButton(BuildContext context, {String? label, IconData? icon, VoidCallback? onTap}) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 62,
          alignment: Alignment.center,
          child: icon != null
              ? Icon(icon, color: colors.onSurface, size: 22)
              : Text(
                  label ?? '',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: widget.mode == PinMode.unlock ? null : AppBar(title: Text(heading)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  iconBadge(context, Icons.lock_outline_rounded, size: 28),
                  const SizedBox(height: 14),
                  Text(
                    heading,
                    style: Theme.of(
                      context,
                    ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subheading,
                    textAlign: TextAlign.center,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(targetLength, (i) {
                      final filled = i < entered.length;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        margin: const EdgeInsets.symmetric(horizontal: 7),
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: error
                              ? colors.error
                              : filled
                              ? colors.primary
                              : Colors.transparent,
                          border: Border.all(
                            color: error
                                ? colors.error
                                : filled
                                ? colors.primary
                                : colors.outline,
                            width: 2,
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 28),
                  for (final row in [
                    ['1', '2', '3'],
                    ['4', '5', '6'],
                    ['7', '8', '9'],
                  ]) ...[
                    Row(
                      children: [
                        for (var i = 0; i < 3; i++) ...[
                          if (i > 0) const SizedBox(width: 12),
                          Expanded(
                            child: _keyButton(
                              context,
                              label: row[i],
                              onTap: () => _tapDigit(row[i]),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: _keyButton(
                          context,
                          icon: Icons.clear_rounded,
                          onTap: entered.isEmpty ? null : _clear,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _keyButton(context, label: '0', onTap: () => _tapDigit('0')),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _keyButton(
                          context,
                          icon: Icons.backspace_outlined,
                          onTap: entered.isEmpty ? null : _backspace,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ProPage extends StatelessWidget {
  final AppState s;

  const ProPage(this.s, {super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr(s, 'pro'))),
    body: pageList([
      const SizedBox(height: 22),
      Icon(Icons.workspace_premium_rounded, size: 78, color: Theme.of(context).colorScheme.primary),
      const SizedBox(height: 12),
      Center(child: Text(tr(s, 'proTitle'), style: Theme.of(context).textTheme.headlineMedium)),
      const SizedBox(height: 12),
      Text(tr(s, 'proDescription'), textAlign: TextAlign.center),
      const SizedBox(height: 20),
      _plan(context, tr(s, 'monthly'), tr(s, 'monthlyPrice')),
      const SizedBox(height: 10),
      _plan(context, tr(s, 'lifetime'), tr(s, 'lifetimePrice')),
      const SizedBox(height: 10),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(trf(s, 'proBillingNotice', {'buyLater': tr(s, 'buyLater')})),
        ),
      ),
    ]),
  );

  Widget _plan(BuildContext context, String title, String price) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          Text(price, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: null, child: Text(tr(s, 'buyLater'))),
          ),
        ],
      ),
    ),
  );
}

class AboutPage extends StatelessWidget {
  final AppState s;

  const AboutPage(this.s, {super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr(s, 'about'))),
    body: pageList([
      const SizedBox(height: 50),
      Icon(Icons.hub_rounded, size: 88, color: Theme.of(context).colorScheme.primary),
      const SizedBox(height: 20),
      Center(child: Text('${tr(s, 'app')} · 0.1.0')),
      const SizedBox(height: 8),
      Center(child: Text(tr(s, 'aboutTechStack'))),
      const SizedBox(height: 22),
      Text(tr(s, 'aboutDisclaimer'), textAlign: TextAlign.center),
    ]),
  );
}

/// Named profiles contain non-secret server preferences only.
/// Passwords remain in secure storage and are never copied into profile JSON.
class ProfilesPage extends StatefulWidget {
  final AppState state;

  const ProfilesPage(this.state, {super.key});

  @override
  State<ProfilesPage> createState() => _ProfilesPageState();
}

class _ProfilesPageState extends State<ProfilesPage> {
  late Map<String, dynamic> profiles;

  @override
  void initState() {
    super.initState();
    try {
      profiles = Map<String, dynamic>.from(
        jsonDecode(widget.state.preferences.getString('profiles') ?? '{}') as Map,
      );
    } catch (_) {
      profiles = {};
    }
  }

  Future<void> persist() async {
    await widget.state.preferences.setString('profiles', jsonEncode(profiles));
    if (mounted) setState(() {});
  }

  Map<String, dynamic> snapshot() {
    final s = widget.state;
    return {
      'port': s.port,
      'passiveFrom': s.passiveFrom,
      'passiveTo': s.passiveTo,
      'maxClients': s.maxClients,
      'username': s.username,
      'upload': s.upload,
      'download': s.download,
      for (final name in AppState.permissionNames) 'perm_$name': s.operationAllowed(name),
      for (final name in AppState.permissionNames)
        'anon_perm_$name': s.anonymousOperationAllowed(name),
      'anonymous': s.anonymous,
      'ftps': s.ftps,
      'maxUploadMb': s.maxUploadMb,
      'uploadLimitKbps': s.uploadLimitKbps,
      'downloadLimitKbps': s.downloadLimitKbps,
      'allowCidrs': s.allowCidrs,
      'blockCidrs': s.blockCidrs,
      'shares': s.preferences.getString('shares') ?? '[]',
      'uploadFolder': s.preferences.getString('uploadFolder') ?? 'null',
    };
  }

  Future<void> load(String name) async {
    final s = widget.state;
    if (s.running) {
      notice(context, tr(s, 'restart'));
      return;
    }
    final data = Map<String, dynamic>.from(profiles[name] as Map);
    for (final entry in data.entries) {
      if (entry.value is int) await s.preferences.setInt(entry.key, entry.value as int);
      if (entry.value is bool) await s.preferences.setBool(entry.key, entry.value as bool);
      if (entry.value is String) await s.preferences.setString(entry.key, entry.value as String);
    }
    // Reload typed share references without touching encrypted credentials.
    try {
      s.shares = (jsonDecode(s.preferences.getString('shares') ?? '[]') as List)
          .map((e) => ShareEntry.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      s.shares = [];
    }
    try {
      final x = jsonDecode(s.preferences.getString('uploadFolder') ?? 'null');
      s.uploadFolder = x == null ? null : ShareEntry.fromJson(Map<String, dynamic>.from(x as Map));
    } catch (_) {
      s.uploadFolder = null;
    }
    s.profileLoaded();
    await s.checkPersistedAccess();
    if (mounted) notice(context, trf(s, 'loadedProfile', {'name': name}));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(tr(s, 'profiles'))),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: profiles.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Text(
                          tr(s, 'noProfilesFound'),
                          textAlign: TextAlign.center,
                          style: Theme.of(
                            context,
                          ).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
                        ),
                      ),
                    )
                  : pageList(
                      profiles.keys
                          .map(
                            (name) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Card(
                                child: ListTile(
                                  title: Text(
                                    name,
                                    style: const TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                  subtitle: Text(tr(s, 'passwordNotIncluded')),
                                  onTap: () => load(name),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.delete_outline),
                                    onPressed: () async {
                                      if (await confirm(
                                        context,
                                        trf(s, 'confirmDeleteName', {'name': name}),
                                        s,
                                      )) {
                                        profiles.remove(name);
                                        await persist();
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.save_outlined),
                  label: Text(tr(s, 'save')),
                  onPressed: () async {
                    final name = await askText(context, s, tr(s, 'profileName'));
                    if (name == null || name.isEmpty) return;
                    profiles[name] = snapshot();
                    await persist();
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ExtraUsersPage extends StatefulWidget {
  final AppState state;

  const ExtraUsersPage(this.state, {super.key});

  @override
  State<ExtraUsersPage> createState() => _ExtraUsersPageState();
}

class _ExtraUsersPageState extends State<ExtraUsersPage> {
  Future<void> add() async {
    final s = widget.state;
    if (s.extraUsers.length >= 10) {
      notice(context, tr(s, 'maxExtraUsers'));
      return;
    }
    final username = await askText(context, s, tr(s, 'user'));
    if (username == null ||
        username.trim().isEmpty ||
        username == 'anonymous' ||
        username == s.username ||
        s.extraUsers.any((u) => u['username'] == username)) {
      if (mounted) notice(context, tr(s, 'chooseUniqueUsername'));
      return;
    }
    if (!mounted) return;
    final password = await askText(context, s, tr(s, 'password'), secret: true);
    if (password == null || password.isEmpty) return;
    s.extraUsers.add({
      'username': username,
      'password': password,
      'permissions': {
        'upload': false,
        'download': true,
        'delete': false,
        'rename': false,
        'mkdir': false,
        'rmdir': false,
        'list': true,
        'cwd': true,
        'resume': true,
        'overwrite': false,
      },
    });
    await s.saveExtraUsers();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return Scaffold(
      appBar: AppBar(title: Text(tr(s, 'extraUsers'))),
      body: pageList([
        FilledButton.icon(
          icon: const Icon(Icons.person_add_alt_1),
          label: Text(tr(s, 'addUser')),
          onPressed: add,
        ),
        const SizedBox(height: 12),
        ...s.extraUsers.map(
          (account) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              child: ExpansionTile(
                shape: const Border(),
                collapsedShape: const Border(),
                leading: iconBadge(context, Icons.person_outline_rounded),
                title: Text(
                  account['username'].toString(),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(tr(s, 'extraUserSubtitle')),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (await confirm(
                      context,
                      trf(s, 'confirmRemoveName', {'name': account['username']}),
                      s,
                    )) {
                      s.extraUsers.remove(account);
                      await s.saveExtraUsers();
                      if (mounted) setState(() {});
                    }
                  },
                ),
                children: [
                  ListTile(
                    title: Text(tr(s, 'password')),
                    trailing: const Icon(Icons.edit),
                    onTap: () async {
                      final pass = await askText(context, s, tr(s, 'password'), secret: true);
                      if (pass != null && pass.isNotEmpty) {
                        account['password'] = pass;
                        await s.saveExtraUsers();
                      }
                    },
                  ),
                  ...AppState.permissionNames.map(
                    (key) => SwitchListTile(
                      title: Text(tr(s, 'op_$key')),
                      value: Map<String, dynamic>.from(account['permissions'] as Map)[key] == true,
                      onChanged: (v) async {
                        final perms = Map<String, dynamic>.from(account['permissions'] as Map);
                        perms[key] = v;
                        account['permissions'] = perms;
                        await s.saveExtraUsers();
                        if (mounted) setState(() {});
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(padding: const EdgeInsets.all(12), child: Text(tr(s, 'changesRequireRestart'))),
      ]),
    );
  }
}

class IpRulesPage extends StatefulWidget {
  final AppState s;
  final bool isAllow;

  const IpRulesPage(this.s, {required this.isAllow, super.key});

  @override
  State<IpRulesPage> createState() => _IpRulesPageState();
}

class _IpRulesPageState extends State<IpRulesPage> {
  final controller = TextEditingController();
  late List<String> rules;

  String get prefKey => widget.isAllow ? 'allowCidrs' : 'blockCidrs';

  @override
  void initState() {
    super.initState();
    final raw = widget.isAllow ? widget.s.allowCidrs : widget.s.blockCidrs;
    rules = raw.split(RegExp(r'[,\n]')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _saveList() async {
    final joined = rules.join(', ');
    await FtpNative.call<bool>('validateCidrs', {'rules': joined});
    await widget.s.saveString(prefKey, joined);
    if (widget.s.running && mounted) notice(context, tr(widget.s, 'restart'));
  }

  Future<void> _add() async {
    final entry = controller.text.trim();
    if (entry.isEmpty) return;
    if (rules.contains(entry)) {
      notice(context, tr(widget.s, 'alreadyInList'));
      return;
    }
    try {
      await FtpNative.call<bool>('validateCidrs', {'rules': entry});
      rules.add(entry);
      await _saveList();
      controller.clear();
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) notice(context, tr(widget.s, 'invalidIpOrSubnet'));
    }
  }

  Future<void> _remove(String item) async {
    final backup = List<String>.from(rules);
    rules.remove(item);
    try {
      await _saveList();
      if (mounted) setState(() {});
    } catch (e) {
      rules = backup;
      if (mounted) notice(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(tr(s, widget.isAllow ? 'allowedCidrs' : 'blockedCidrs'))),
      body: pageList([
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                decoration: InputDecoration(hintText: tr(s, 'ipRuleHint')),
                onSubmitted: (_) => _add(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: _add,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(tr(s, 'add')),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (rules.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: Text(
                  widget.isAllow ? tr(s, 'allLocalClients') : tr(s, 'none'),
                  style: TextStyle(color: colors.onSurfaceVariant),
                ),
              ),
            ),
          ),
        ...rules.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              child: ListTile(
                title: Text(
                  item,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontFamily: 'monospace'),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () => _remove(item),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
