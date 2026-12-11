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
    final rationale = type == 'network'
        ? tr(s, 'networkPermissionRationale')
        : tr(s, 'notificationPermissionRationale');
    if (!await confirm(context, rationale, s)) return;
    final ok = await s.requestPermission(type);
    if (!ok && mounted) notice(context, tr(s, 'permissionNotGranted'));
    await _check();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final colors = Theme.of(context).colorScheme;
    final totalSteps = needsLocalNetworkPermission ? 2 : 1;
    final doneSteps =
        (needsLocalNetworkPermission ? (networkOK ? 1 : 0) : 0) + (s.uploadFolder != null ? 1 : 0);

    return Scaffold(
      appBar: AppBar(
        title: Text(tr(s, 'setup'), style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: pageList([
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                colors.primaryContainer.withValues(alpha: 0.75),
                colors.secondaryContainer.withValues(alpha: 0.55),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.primary.withValues(alpha: 0.2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr(s, 'setup'),
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 2),
              Text(
                '$doneSteps / $totalSteps ${tr(s, 'required').toLowerCase()}',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: LinearProgressIndicator(
                  value: totalSteps == 0 ? 1 : doneSteps / totalSteps,
                  minHeight: 7,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        section(context, tr(s, 'permissions'), [
          if (needsLocalNetworkPermission)
            ListTile(
              leading: Icon(
                networkOK ? Icons.check_circle_rounded : Icons.wifi_tethering_rounded,
                color: networkOK ? AppTheme.successColor : colors.primary,
              ),
              title: Text(
                tr(s, 'networkAccess'),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(tr(s, 'required')),
              trailing: networkOK
                  ? const Icon(Icons.check_rounded, color: AppTheme.successColor)
                  : FilledButton.tonal(
                      onPressed: () => _grant('network'),
                      child: Text(tr(s, 'grant')),
                    ),
            ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                leading: Icon(
                  notificationsOK
                      ? Icons.check_circle_rounded
                      : notificationsSkipped
                      ? Icons.notifications_off_outlined
                      : Icons.notifications_outlined,
                  color: notificationsOK ? AppTheme.successColor : colors.primary,
                ),
                title: Text(
                  tr(s, 'notification'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  notificationsOK
                      ? tr(s, 'done')
                      : notificationsSkipped
                      ? tr(s, 'skipped')
                      : tr(s, 'notificationOptional'),
                ),
                trailing: notificationsOK
                    ? const Icon(Icons.check_rounded, color: AppTheme.successColor)
                    : null,
              ),
              if (!notificationsOK)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (!notificationsSkipped) ...[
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
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(
              '${tr(s, 'share')} (${tr(s, 'optional')})',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
          ...s.shares.asMap().entries.map((entry) {
            final idx = entry.key;
            final e = entry.value;
            final isLast = idx == s.shares.length - 1;
            return Container(
              decoration: BoxDecoration(
                border: Border(
                  bottom: isLast
                      ? BorderSide.none
                      : BorderSide(color: colors.outlineVariant.withValues(alpha: 0.5)),
                ),
              ),
              child: ListTile(
                leading: Icon(
                  e.tree ? Icons.folder_outlined : Icons.insert_drive_file_outlined,
                  color: colors.primary,
                ),
                title: Text(e.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(e.tree ? tr(s, 'folder') : tr(s, 'file')),
                trailing: IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () async {
                    await s.removeShare(e.uri);
                    if (mounted) setState(() {});
                  },
                ),
              ),
            );
          }),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.create_new_folder_outlined, size: 18),
                  label: Text(tr(s, 'addFolder')),
                  onPressed: () async {
                    await s.addShares(true);
                    if (mounted) setState(() {});
                  },
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.note_add_outlined, size: 18),
                  label: Text(tr(s, 'addFiles')),
                  onPressed: () async {
                    await s.addShares(false);
                    if (mounted) setState(() {});
                  },
                ),
              ],
            ),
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

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final colors = Theme.of(context).colorScheme;
    const brightGreen = Color(0xFF22C55E);
    return pageList([
      section(context, tr(s, 'networkAndPorts'), [
        ListTile(
          title: Text(tr(s, 'port'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text('${s.port}'),
          trailing: editBadge(context),
          onTap: () => _editNumber(context, tr(s, 'port'), 'port', s.port),
        ),
        ListTile(
          title: Text(tr(s, 'passiveFrom'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text('${s.passiveFrom}'),
          trailing: editBadge(context),
          onTap: () =>
              _editNumber(context, tr(s, 'passiveRangeStart'), 'passiveFrom', s.passiveFrom),
        ),
        ListTile(
          title: Text(tr(s, 'passiveTo'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text('${s.passiveTo}'),
          trailing: editBadge(context),
          onTap: () => _editNumber(context, tr(s, 'passiveRangeEnd'), 'passiveTo', s.passiveTo),
        ),
        ListTile(
          title: Text(tr(s, 'maxClients'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text('${s.maxClients}'),
          trailing: editBadge(context),
          onTap: () => _editNumber(
            context,
            tr(s, 'maxClients'),
            'maxClients',
            s.maxClients,
            min: 1,
            max: 20,
          ),
        ),
      ], showHeaderIcon: false),
      section(context, tr(s, 'authentication'), [
        ListTile(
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
        ListTile(
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(tr(s, 'password'), style: const TextStyle(fontWeight: FontWeight.w600)),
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
        SwitchListTile(
          title: Text(tr(s, 'anonymous'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(tr(s, 'readOnly')),
          value: s.anonymous,
          onChanged: (v) async {
            await s.saveBool('anonymous', v);
            if (context.mounted && s.running) notice(context, tr(s, 'restart'));
          },
        ),
        if (s.anonymous)
          ListTile(
            title: Text(
              tr(s, 'changeGuestPermissions'),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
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
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Material(
            color: brightGreen.withValues(alpha: 0.12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: brightGreen.withValues(alpha: 0.45)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                SwitchListTile(
                  activeThumbColor: brightGreen,
                  activeTrackColor: brightGreen.withValues(alpha: 0.45),
                  title: Text(
                    tr(s, 'ftps'),
                    style: const TextStyle(fontWeight: FontWeight.w700, color: brightGreen),
                  ),
                  subtitle: Text(tr(s, 'encrypted')),
                  value: s.ftps,
                  onChanged: (v) async {
                    await s.saveBool('ftps', v);
                    if (context.mounted && s.running) notice(context, tr(s, 'restart'));
                  },
                ),
                if (s.ftps) ...[
                  ListTile(
                    title: Text(
                      tr(s, 'cert'),
                      style: const TextStyle(fontWeight: FontWeight.w600, color: brightGreen),
                    ),
                    subtitle: Text(
                      s.certificateUri.isNotEmpty
                          ? tr(s, 'customCertSelected')
                          : tr(s, 'builtinCertHint'),
                    ),
                    trailing: s.certificateUri.isNotEmpty
                        ? IconButton(
                            tooltip: tr(s, 'useBuiltinCert'),
                            icon: const Icon(Icons.restore_rounded, color: brightGreen),
                            onPressed: () async {
                              await s.clearCertificate();
                              if (context.mounted && s.running) notice(context, tr(s, 'restart'));
                            },
                          )
                        : Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: brightGreen.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.upload_file_rounded,
                              color: brightGreen,
                              size: 17,
                            ),
                          ),
                    onTap: () async {
                      await s.pickCertificate();
                    },
                  ),
                  if (s.certificateUri.isNotEmpty)
                    ListTile(
                      title: Text(
                        tr(s, 'certPassword'),
                        style: const TextStyle(fontWeight: FontWeight.w600, color: brightGreen),
                      ),
                      trailing: editBadge(context),
                      onTap: () async {
                        final p = await askText(context, s, tr(s, 'certPassword'), secret: true);
                        if (p != null) await s.setCertPassword(p);
                      },
                    ),
                ],
              ],
            ),
          ),
        ),
        ListTile(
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
            size: s.isPro ? 24 : 18,
          ),
          onTap: () {
            if (!s.isPro) {
              showProRequired(context, s);
              return;
            }
            Navigator.push(context, MaterialPageRoute(builder: (_) => ExtraUsersPage(s)));
          },
        ),
      ], showHeaderIcon: false),
      section(context, tr(s, 'uploadFolder'), [
        ListTile(
          title: Text(tr(s, 'uploadFolder'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(s.uploadFolder == null ? tr(s, 'notSet') : s.uploadFolder!.name),
          trailing: editBadge(context),
          onTap: () async {
            try {
              await s.chooseUploadFolder();
            } catch (e) {
              if (context.mounted) notice(context, e.toString());
            }
          },
        ),
        if (s.uploadFolder != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    try {
                      await s.openUploadFolder();
                    } catch (e) {
                      if (context.mounted) notice(context, tr(s, 'fileManagerUnavailable'));
                    }
                  },
                  icon: const Icon(Icons.folder_open_rounded, size: 18),
                  label: Text(tr(s, 'showInExplorer')),
                ),
                TextButton.icon(
                  onPressed: () async {
                    if (await confirm(context, tr(s, 'confirmRemoveUploadFolder'), s))
                      await s.clearUploadFolder();
                  },
                  icon: const Icon(Icons.remove_circle_outline, size: 18),
                  label: Text(tr(s, 'removeUploadFolder')),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Text(tr(s, 'uploadFolderHelp'), style: Theme.of(context).textTheme.bodySmall),
        ),
      ], showHeaderIcon: false),
      section(
        context,
        tr(s, 'share'),
        [
          if (s.shares.isEmpty) ListTile(title: Text(tr(s, 'noShares'))),
          ...s.shares.asMap().entries.map((entry) {
            final idx = entry.key;
            final e = entry.value;
            final isLast = idx == s.shares.length - 1;
            final checked = selectedShareUris.contains(e.uri);
            final isSelected = selectingShares && checked;
            return Container(
              decoration: BoxDecoration(
                border: Border(
                  bottom: isLast
                      ? BorderSide.none
                      : BorderSide(
                          color: isSelected
                              ? colors.primary.withValues(alpha: 0.4)
                              : colors.outlineVariant.withValues(alpha: 0.5),
                        ),
                ),
              ),
              child: Material(
                color: isSelected ? colors.primaryContainer.withValues(alpha: 0.35) : Colors.transparent,
                child: ListTile(
                leading: selectingShares
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Checkbox(
                            value: checked,
                            onChanged: (v) {
                              setState(() {
                                if (v == true) {
                                  selectedShareUris.add(e.uri);
                                } else {
                                  selectedShareUris.remove(e.uri);
                                }
                              });
                            },
                          ),
                          Icon(
                            e.tree ? Icons.folder_outlined : Icons.insert_drive_file_outlined,
                            color: isSelected ? colors.primary : colors.onSurfaceVariant,
                          ),
                        ],
                      )
                    : Icon(
                        e.tree ? Icons.folder_outlined : Icons.insert_drive_file_outlined,
                        color: colors.primary,
                      ),
                title: Text(
                  e.name,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: isSelected ? colors.primary : null,
                  ),
                ),
                subtitle: Text(
                  e.tree ? tr(s, 'folder') : tr(s, 'file'),
                  style: TextStyle(
                    color: isSelected
                        ? colors.primary.withValues(alpha: 0.8)
                        : colors.onSurfaceVariant,
                  ),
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
                    ? null
                    : IconButton(
                        tooltip: tr(s, 'remove'),
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: () async {
                          if (await confirm(
                            context,
                            trf(s, 'confirmRemoveShare', {'name': e.name}),
                            s,
                          ))
                            await s.removeShare(e.uri);
                        },
                      ),
                ),
              ),
            );
          }),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            child: selectingShares
                ? Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: AppTheme.errorColor),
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
                      TextButton(
                        onPressed: () {
                          setState(() {
                            if (selectedShareUris.length == s.shares.length) {
                              selectedShareUris.clear();
                            } else {
                              selectedShareUris.addAll(s.shares.map((e) => e.uri));
                            }
                          });
                        },
                        child: Text(
                          selectedShareUris.length == s.shares.length
                              ? tr(s, 'deselectAll')
                              : tr(s, 'selectAll'),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            selectingShares = false;
                            selectedShareUris.clear();
                          });
                        },
                        child: Text(tr(s, 'cancel')),
                      ),
                    ],
                  )
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          await s.addShares(true);
                        },
                        icon: const Icon(Icons.create_new_folder_outlined, size: 18),
                        label: Text(tr(s, 'addFolder')),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          await s.addShares(false);
                        },
                        icon: const Icon(Icons.note_add_outlined, size: 18),
                        label: Text(tr(s, 'addFiles')),
                      ),
                    ],
                  ),
          ),
        ],
        showHeaderIcon: false,
        trailing: s.shares.isNotEmpty
            ? TextButton(
                onPressed: () {
                  setState(() {
                    selectingShares = !selectingShares;
                    if (!selectingShares) selectedShareUris.clear();
                  });
                },
                child: Text(selectingShares ? tr(s, 'done') : tr(s, 'select')),
              )
            : null,
      ),
      section(context, tr(s, 'permissions'), [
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
            value: s.effectiveOperationAllowed(name),
            onChanged: (v) async {
              if (locked) {
                showProRequired(context, s);
                return;
              }
              await s.saveOperation(name, v);
              if (context.mounted && s.running) notice(context, tr(s, 'restart'));
            },
          );
        }),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            tr(s, 'permissionsEnforcedNote'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ], showHeaderIcon: false),
      section(context, tr(s, 'advanced'), [
        ListTile(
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
          subtitle: Text(s.allowCidrs.isEmpty ? tr(s, 'allLocalClients') : s.allowCidrs),
          trailing: Icon(
            s.isPro ? Icons.chevron_right_rounded : Icons.lock_outline,
            size: s.isPro ? 24 : 18,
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
        ListTile(
          title: Text(tr(s, 'blockedCidrs'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(s.blockCidrs.isEmpty ? tr(s, 'none') : s.blockCidrs),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => IpRulesPage(s, isAllow: false)),
          ),
        ),
        ListTile(
          title: Text(tr(s, 'uploadLimit'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(trf(s, 'uploadLimitValue', {'value': s.maxUploadMb})),
          trailing: editBadge(context),
          onTap: () =>
              _editNonNegative(context, tr(s, 'uploadLimit'), 'maxUploadMb', s.maxUploadMb),
        ),
        ListTile(
          title: Text(tr(s, 'uploadSpeed'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(trf(s, 'speedLimitValue', {'value': s.uploadLimitKbps})),
          trailing: editBadge(context),
          onTap: () =>
              _editNonNegative(context, tr(s, 'uploadSpeed'), 'uploadLimitKbps', s.uploadLimitKbps),
        ),
        ListTile(
          title: Text(tr(s, 'downloadSpeed'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(trf(s, 'speedLimitValue', {'value': s.downloadLimitKbps})),
          trailing: editBadge(context),
          onTap: () => _editNonNegative(
            context,
            tr(s, 'downloadSpeed'),
            'downloadLimitKbps',
            s.downloadLimitKbps,
          ),
        ),
        ListTile(
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  tr(s, 'overwrite'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 6),
              proBadge(context, s),
            ],
          ),
          trailing: s.isPro
              ? DropdownButton<String>(
                  value: s.overwrite,
                  items: [
                    'reject',
                    'overwrite',
                    'rename',
                  ].map((m) => DropdownMenuItem(value: m, child: Text(tr(s, m)))).toList(),
                  onChanged: (v) async {
                    if (v != null) {
                      await s.saveString('overwrite', v);
                      if (context.mounted && s.running) notice(context, tr(s, 'restart'));
                    }
                  },
                )
              : const Icon(Icons.lock_outline, size: 18),
          onTap: s.isPro ? null : () => showProRequired(context, s),
        ),
        ListTile(
          title: Text(tr(s, 'profiles'), style: const TextStyle(fontWeight: FontWeight.w600)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfilesPage(s))),
        ),
      ], showHeaderIcon: false),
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

class DevicesPage extends StatefulWidget {
  final AppState s;

  const DevicesPage(this.s, {super.key});

  @override
  State<DevicesPage> createState() => _DevicesPageState();
}

class _DevicesPageState extends State<DevicesPage> {
  late Future<List<Map<String, dynamic>>> history;

  @override
  void initState() {
    super.initState();
    reload();
  }

  void reload() {
    setState(() {
      history = widget.s.history('sessions', limit: 30);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final colors = Theme.of(context).colorScheme;
    return RefreshIndicator(
      onRefresh: () async {
        await s.refresh();
        reload();
      },
      child: pageList([
        Row(
          children: [
            iconBadge(context, Icons.devices_rounded, size: 18),
            const SizedBox(width: 10),
            Text(
              '${tr(s, 'connected')} · ${s.clients.length}',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (s.clients.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHigh,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.devices_other_rounded, size: 32, color: colors.outline),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    tr(s, 'noClients'),
                    style: TextStyle(color: colors.onSurfaceVariant, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ),
        ...s.clients.map(
          (d) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              child: ExpansionTile(
                shape: const Border(),
                collapsedShape: const Border(),
                leading: iconBadge(context, Icons.computer_rounded),
                title: Text(
                  '${d.ip}:${d.port}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text('${d.username} · ${moment(s, d.connectedAt)}'),
                children: [
                  ListTile(
                    title: Text('${tr(s, 'uploaded')}: ${sizeText(d.uploaded)}'),
                    subtitle: Text('${tr(s, 'downloaded')}: ${sizeText(d.downloaded)}'),
                  ),
                  if (d.transferFile.isNotEmpty)
                    ListTile(
                      title: Text(d.transferFile),
                      subtitle: Text('${d.transferDirection} ${sizeText(d.transferBytes)}'),
                    ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton.icon(
                        icon: const Icon(Icons.link_off_rounded),
                        label: Text(tr(s, 'disconnect')),
                        onPressed: () async {
                          if (await confirm(context, trf(s, 'confirmDisconnect', {'ip': d.ip}), s))
                            await s.disconnect(d.id);
                        },
                      ),
                      const SizedBox(width: 12),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            iconBadge(context, Icons.history_rounded, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                tr(s, 'history'),
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            IconButton(onPressed: reload, icon: const Icon(Icons.refresh_rounded)),
          ],
        ),
        const SizedBox(height: 8),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: history,
          builder: (context, snap) {
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            if (snap.data!.isEmpty)
              return Card(child: ListTile(title: Text(tr(s, 'noPreviousSessions'))));
            return Column(
              children: snap.data!.map((e) {
                final active = e['ended'] == null;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      leading: iconBadge(
                        context,
                        Icons.history_rounded,
                        color: active ? AppTheme.successColor : colors.outline,
                      ),
                      title: Text(
                        '${e['ip'] ?? ''} · ${e['username'] ?? tr(s, 'guest')}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(moment(s, (e['started'] as num?)?.toInt() ?? 0)),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: (active ? AppTheme.successColor : colors.outline).withValues(
                            alpha: 0.12,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          active ? tr(s, 'running') : tr(s, 'stopped'),
                          style: TextStyle(
                            fontSize: 12,
                            color: active ? AppTheme.successColor : colors.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ]),
    );
  }
}

class LogsPage extends StatefulWidget {
  final AppState s;

  const LogsPage(this.s, {super.key});

  @override
  State<LogsPage> createState() => _LogsPageState();
}

class _LogsPageState extends State<LogsPage> {
  final searchController = TextEditingController();
  late Future<List<Map<String, dynamic>>> logs;
  int offset = 0;
  String eventType = "", resultStatus = "";
  DateTimeRange? dateRange;

  int get since => dateRange?.start.millisecondsSinceEpoch ?? 0;

  int get until => dateRange == null
      ? 0
      : dateRange!.end.add(const Duration(days: 1)).millisecondsSinceEpoch - 1;

  @override
  void initState() {
    super.initState();
    reload();
  }

  void reload() {
    setState(() {
      logs = widget.s.history(
        'logs',
        limit: 50,
        offset: offset,
        search: searchController.text,
        type: eventType,
        status: resultStatus,
        from: since,
        to: until,
      );
    });
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final colors = Theme.of(context).colorScheme;
    return pageList([
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: searchController,
              decoration: InputDecoration(
                hintText: tr(s, 'search'),
                prefixIcon: const Icon(Icons.search_rounded),
              ),
              onSubmitted: (_) {
                offset = 0;
                reload();
              },
            ),
          ),
          const SizedBox(width: 6),
          IconButton.filledTonal(
            tooltip: tr(s, 'refresh'),
            onPressed: reload,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 4),
          IconButton.filledTonal(
            tooltip: tr(s, 'clear'),
            onPressed: () async {
              if (await confirm(context, tr(s, 'confirmClearLogs'), s)) {
                await s.clearLogs();
                offset = 0;
                reload();
              }
            },
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          OutlinedButton.icon(
            icon: const Icon(Icons.date_range_outlined, size: 18),
            label: Text(
              dateRange == null
                  ? tr(s, 'dateFilter')
                  : '${DateFormat('yyyy-MM-dd').format(dateRange!.start)} – ${DateFormat('yyyy-MM-dd').format(dateRange!.end)}',
            ),
            onPressed: () async {
              final selection = await showDateRangePicker(
                context: context,
                firstDate: DateTime(2020),
                lastDate: DateTime.now(),
              );
              if (selection != null) {
                setState(() => dateRange = selection);
                offset = 0;
                reload();
              }
            },
          ),
          if (dateRange != null)
            TextButton(
              onPressed: () {
                setState(() => dateRange = null);
                offset = 0;
                reload();
              },
              child: Text(tr(s, 'clear')),
            ),
          DropdownButton<String>(
            value: resultStatus,
            items: ['', 'ok', 'error', 'denied', 'info']
                .map(
                  (v) =>
                      DropdownMenuItem(value: v, child: Text(v.isEmpty ? tr(s, 'allStatuses') : tr(s, 'status_$v'))),
                )
                .toList(),
            onChanged: (v) {
              resultStatus = v ?? '';
              offset = 0;
              reload();
            },
          ),
          SizedBox(
            width: 165,
            child: TextField(
              decoration: InputDecoration(hintText: tr(s, 'eventType'), isDense: true),
              onSubmitted: (v) {
                eventType = v.trim();
                offset = 0;
                reload();
              },
            ),
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.file_download_outlined, size: 18),
            label: Text(tr(s, 'exportCsv')),
            onPressed: () async {
              try {
                final uri = await s.exportLogs(
                  'csv',
                  search: searchController.text,
                  type: eventType,
                  status: resultStatus,
                  from: since,
                  to: until,
                );
                if (context.mounted && uri.isNotEmpty) notice(context, tr(s, 'exportSaved'));
              } catch (e) {
                if (context.mounted) notice(context, e.toString());
              }
            },
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.code_rounded, size: 18),
            label: Text(tr(s, 'exportJson')),
            onPressed: () async {
              try {
                final uri = await s.exportLogs(
                  'json',
                  search: searchController.text,
                  type: eventType,
                  status: resultStatus,
                  from: since,
                  to: until,
                );
                if (context.mounted && uri.isNotEmpty) notice(context, tr(s, 'exportSaved'));
              } catch (e) {
                if (context.mounted) notice(context, e.toString());
              }
            },
          ),
        ],
      ),
      const SizedBox(height: 14),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: logs,
        builder: (context, snap) {
          if (!snap.hasData) {
            if (snap.hasError) return Text('${snap.error}');
            return const Center(child: CircularProgressIndicator());
          }
          final entries = snap.data!;
          if (entries.isEmpty) {
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerHigh,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.receipt_long_rounded, size: 32, color: colors.outline),
                    ),
                    const SizedBox(height: 10),
                    Text(tr(s, 'noLogs'), style: TextStyle(color: colors.onSurfaceVariant)),
                  ],
                ),
              ),
            );
          }
          return Column(
            children: [
              ...entries.map((e) {
                final res = (e['result'] ?? '').toString();
                final isErr = res == 'error' || res == 'denied';
                final isOk = res == 'ok';
                final badgeColor = isErr
                    ? AppTheme.errorColor
                    : isOk
                    ? AppTheme.successColor
                    : colors.primary;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      leading: iconBadge(
                        context,
                        isErr ? Icons.error_outline_rounded : Icons.info_outline_rounded,
                        color: badgeColor,
                      ),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${e['type'] ?? tr(s, 'event')}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          if (res.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: badgeColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                res.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: badgeColor,
                                ),
                              ),
                            ),
                        ],
                      ),
                      subtitle: Text(
                        [
                          '${moment(s, (e['time'] as num?)?.toInt() ?? 0)}${(e['ip'] ?? '').toString().isNotEmpty ? ' · ${e['ip']}' : ''}${(e['username'] ?? '').toString().isNotEmpty ? ' · ${e['username']}' : ''}',
                          if ((e['path'] ?? '').toString().isNotEmpty)
                            trf(s, 'filePathLine', {'path': e['path']}),
                          if ((e['message'] ?? '').toString().isNotEmpty) e['message'].toString(),
                        ].join('\n'),
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                      ),
                      isThreeLine: true,
                    ),
                  ),
                );
              }),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: offset >= 50
                        ? () {
                            offset -= 50;
                            reload();
                          }
                        : null,
                    child: Text(tr(s, 'previous')),
                  ),
                  TextButton(
                    onPressed: entries.length == 50
                        ? () {
                            offset += 50;
                            reload();
                          }
                        : null,
                    child: Text(tr(s, 'next')),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    ]);
  }
}

class SettingsPage extends StatelessWidget {
  final AppState s;

  const SettingsPage(this.s, {super.key});

  @override
  Widget build(BuildContext context) {
    return pageList([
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
      section(context, tr(s, 'general'), [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              title: Text(
                tr(s, 'notification'),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(s.notificationGranted ? tr(s, 'done') : tr(s, 'notificationOptional')),
              trailing: s.notificationGranted
                  ? Text(
                      tr(s, 'done'),
                      style: const TextStyle(
                        color: AppTheme.successColor,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  : null,
            ),
            if (!s.notificationGranted)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    FilledButton.tonal(
                      onPressed: () async {
                        final ok = await s.requestPermission('notification');
                        if (!ok && context.mounted) {
                          notice(context, tr(s, 'enableNotificationsInSettings'));
                        }
                      },
                      child: Text(tr(s, 'grant')),
                    ),
                  ],
                ),
              ),
          ],
        ),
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
      ], showHeaderIcon: false),
      section(context, tr(s, 'security'), [
        ListTile(
          title: Text(tr(s, 'pro'), style: const TextStyle(fontWeight: FontWeight.w600)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProPage(s))),
        ),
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
      'overwrite': s.overwrite,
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
