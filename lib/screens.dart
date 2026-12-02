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

void notice(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

Widget iconBadge(BuildContext context, IconData icon, {Color? color, double size = 20, double radius = 12}) {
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

Widget proBadge(BuildContext context) {
  if (isAppActive) return const SizedBox.shrink();
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(12),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.28),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: const Text(
      'PRO',
      style: TextStyle(
        color: Colors.white,
        fontSize: 10,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.6,
      ),
    ),
  );
}

void showProRequired(BuildContext context, AppState s) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(tr(s, 'proFeature')),
      action: SnackBarAction(
        label: tr(s, 'pro'),
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProPage(s))),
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
        TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: Text(tr(s, 'cancel'))),
        FilledButton(onPressed: () => Navigator.of(dialogContext).pop(value.trim()), child: Text(tr(s, 'save'))),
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
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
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
                color: Colors.black.withValues(alpha: Theme.of(context).brightness == Brightness.dark ? 0.18 : 0.03),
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
    const info = {
      'en': [
        'Your phone runs an FTP server that other devices on your local network can connect to.',
        'You choose each shared file or folder using Android’s file picker. Session history and activity logs stay in local SQLite storage.',
        'Standard FTP sends usernames, passwords and files without encryption. Do not use it on untrusted networks.',
        'Explicit FTPS encrypts transfers with the built-in certificate or your own PKCS#12 certificate. Keep credentials private.',
        'Android may stop background services under battery, network or foreground-service restrictions. This app only requests permissions needed for its features.',
      ],
      'az': [
        'Telefonunuz lokal şəbəkədəki cihazlar üçün FTP serveri işlədir.',
        'Paylaşılan faylları Android fayl seçicisindən seçirsiniz. Bağlantı və fəaliyyət tarixçəsi lokal SQLite bazasında qalır.',
        'Adi FTP istifadəçi adı, şifrə və faylları şifrələmədən ötürür. Etibarsız şəbəkələrdə istifadə etməyin.',
        'Açıq FTPS daxili və ya öz PKCS#12 sertifikatınızla ötürmələri şifrələyir. Giriş məlumatlarını qoruyun.',
        'Android enerji və fon məhdudiyyətlərinə görə xidməti dayandıra bilər. Yalnız zəruri icazələr istənilir.',
      ],
      'tr': [
        'Telefonunuz yerel ağdaki cihazlar için FTP sunucusu çalıştırır.',
        'Paylaşılacak dosyaları Android dosya seçicisiyle belirlersiniz. Etkinlik kayıtları cihazda SQLite içinde kalır.',
        'Standart FTP kullanıcı adı, şifre ve dosyaları şifrelemeden aktarır. Güvenilmeyen ağlarda kullanmayın.',
        'Açık FTPS yerleşik veya kendi PKCS#12 sertifikanızla aktarımları şifreler.',
        'Android pil ve arka plan kısıtlamaları sunucuyu durdurabilir. Yalnızca gerekli izinler istenir.',
      ],
      'ru': [
        'Телефон запускает FTP-сервер для устройств в локальной сети.',
        'Общие файлы выбираются через системный проводник Android. История подключений и журнал хранятся локально в SQLite.',
        'Обычный FTP передаёт логины, пароли и файлы без шифрования. Не используйте его в ненадёжных сетях.',
        'Явный FTPS шифрует соединение встроенным или вашим сертификатом PKCS#12.',
        'Android может остановить фоновую службу из-за ограничений батареи. Запрашиваются только нужные разрешения.',
      ],
    };
    final lines = info[s.language] ?? info['en']!;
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
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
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
                        Expanded(child: Text(lines[i], style: Theme.of(context).textTheme.bodyMedium)),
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
  bool passwordOK = false;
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
    final p = await s.hasPassword;
    final perms = await s.permissions();
    if (mounted) {
      setState(() {
        passwordOK = p;
        sdkInt = s.sdkInt;
        networkOK = perms['network'] ?? false;
        notificationsOK = perms['notifications'] ?? false;
      });
    }
  }

  bool get needsLocalNetworkPermission => sdkInt >= 37;

  Future<void> _grant(String type) async {
    final s = widget.s;
    final rationale = type == 'network'
        ? 'FTP clients require access to your local network.'
        : 'Notifications display an ongoing server status and a Stop Server action. You can skip this if you prefer.';
    if (!await confirm(context, rationale, s)) return;
    final ok = await s.requestPermission(type);
    if (!ok && mounted) notice(context, 'Permission was not granted');
    await _check();
  }

  Future<void> _finish() async {
    final s = widget.s;
    await s.refresh();
    await _check();
    if (s.port < 1024 || s.port > 65535) {
      if (mounted) notice(context, 'Select a valid port');
      return;
    }
    if (s.isPro && !s.anonymous && !passwordOK) {
      if (mounted) notice(context, 'Set a password');
      return;
    }
    if (needsLocalNetworkPermission && !networkOK) {
      if (mounted) notice(context, 'Local network permission required');
      return;
    }
    if (s.uploadFolder == null) {
      if (mounted) notice(context, 'Choose an Upload folder');
      return;
    }
    await s.finishSetup();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final colors = Theme.of(context).colorScheme;
    final totalSteps = needsLocalNetworkPermission ? 3 : 2;
    final doneSteps = (needsLocalNetworkPermission ? (networkOK ? 1 : 0) : 0) +
        ((notificationsOK || notificationsSkipped) ? 1 : 0) +
        (s.uploadFolder != null ? 1 : 0);

    return Scaffold(
      appBar: AppBar(title: Text(tr(s, 'setup'), style: const TextStyle(fontWeight: FontWeight.w800))),
      body: pageList([
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [colors.primaryContainer.withValues(alpha: 0.75), colors.secondaryContainer.withValues(alpha: 0.55)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.primary.withValues(alpha: 0.2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  iconBadge(context, Icons.rocket_launch_rounded),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr(s, 'setup'),
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          '$doneSteps / $totalSteps ${tr(s, 'required').toLowerCase()}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: LinearProgressIndicator(value: totalSteps == 0 ? 1 : doneSteps / totalSteps, minHeight: 8),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        section(context, tr(s, 'permissions'), [
          if (needsLocalNetworkPermission) ...[
            ListTile(
              leading: iconBadge(
                context,
                networkOK ? Icons.check_circle_rounded : Icons.wifi_tethering_rounded,
                color: networkOK ? AppTheme.successColor : colors.primary,
              ),
              title: Text(tr(s, 'networkAccess'), style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(tr(s, 'required')),
              trailing: networkOK
                  ? const Icon(Icons.check_rounded, color: AppTheme.successColor)
                  : FilledButton.tonal(onPressed: () => _grant('network'), child: Text(tr(s, 'grant'))),
            ),
            const Divider(indent: 66, endIndent: 12),
          ],
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                leading: iconBadge(
                  context,
                  notificationsOK
                      ? Icons.check_circle_rounded
                      : notificationsSkipped
                      ? Icons.notifications_off_outlined
                      : Icons.notifications_outlined,
                  color: notificationsOK ? AppTheme.successColor : colors.primary,
                ),
                title: Text(tr(s, 'notification'), style: const TextStyle(fontWeight: FontWeight.w600)),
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
        ], icon: Icons.verified_user_outlined),
        section(context, tr(s, 'storage'), [
          ListTile(
            leading: iconBadge(
              context,
              s.uploadFolder != null ? Icons.check_circle_rounded : Icons.drive_folder_upload_rounded,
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
                if (mounted) setState(() {});
              },
              child: Text(tr(s, 'choose')),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Text(tr(s, 'uploadFolderHelp'), style: Theme.of(context).textTheme.bodySmall),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Text(
              '${tr(s, 'share')} (${tr(s, 'optional')})',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
          ...s.shares.map(
            (e) => ListTile(
              leading: iconBadge(context, e.tree ? Icons.folder_outlined : Icons.insert_drive_file_outlined),
              title: Text(e.name),
              trailing: IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () async {
                  await s.removeShare(e.uri);
                  if (mounted) setState(() {});
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.create_new_folder_outlined),
                  label: Text(tr(s, 'addFolder')),
                  onPressed: () async {
                    await s.addShares(true);
                    if (mounted) setState(() {});
                  },
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.note_add_outlined),
                  label: Text(tr(s, 'addFiles')),
                  onPressed: () async {
                    await s.addShares(false);
                    if (mounted) setState(() {});
                  },
                ),
              ],
            ),
          ),
        ], icon: Icons.folder_copy_outlined),
        section(context, tr(s, 'serverConfig'), [
          ListTile(
            leading: iconBadge(context, Icons.numbers_rounded),
            title: Text(tr(s, 'port'), style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('${s.port}'),
            trailing: const Icon(Icons.edit_outlined),
            onTap: () async {
              final v = await askText(context, s, tr(s, 'port'), initial: '${s.port}', number: true);
              final n = int.tryParse(v ?? '');
              if (n != null && n >= 1024 && n <= 65535) await s.saveInt('port', n);
            },
          ),
          const Divider(indent: 66, endIndent: 12),
          ListTile(
            leading: iconBadge(context, Icons.person_outline_rounded),
            title: Row(
              children: [
                Expanded(child: Text(tr(s, 'user'), style: const TextStyle(fontWeight: FontWeight.w600))),
                proBadge(context),
              ],
            ),
            subtitle: Text(s.username),
            trailing: s.isPro ? const Icon(Icons.edit_outlined) : const Icon(Icons.lock_outline, size: 18),
            onTap: () async {
              if (!s.isPro) {
                showProRequired(context, s);
                return;
              }
              final v = await askText(context, s, tr(s, 'user'), initial: s.username);
              if (v != null && v.isNotEmpty) await s.saveString('username', v);
            },
          ),
          const Divider(indent: 66, endIndent: 12),
          ListTile(
            leading: iconBadge(context, Icons.password_rounded),
            title: Row(
              children: [
                Expanded(child: Text(tr(s, 'password'), style: const TextStyle(fontWeight: FontWeight.w600))),
                proBadge(context),
              ],
            ),
            subtitle: Text(
              s.isPro ? (passwordOK ? '••••••••' : tr(s, 'required')) : AppState.defaultPassword,
            ),
            trailing: s.isPro ? const Icon(Icons.edit_outlined) : const Icon(Icons.lock_outline, size: 18),
            onTap: () async {
              if (!s.isPro) {
                showProRequired(context, s);
                return;
              }
              final v = await askText(context, s, tr(s, 'password'), secret: true);
              if (v != null && v.isNotEmpty) {
                await s.setPassword(v);
                await _check();
              }
            },
          ),
          const Divider(indent: 66, endIndent: 12),
          SwitchListTile(
            secondary: iconBadge(context, Icons.no_accounts_outlined),
            title: Text(tr(s, 'anonymous'), style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(tr(s, 'readOnly')),
            value: s.anonymous,
            onChanged: (v) => s.saveBool('anonymous', v),
          ),
        ], icon: Icons.dns_outlined),
        section(context, tr(s, 'network'), [
          ListTile(
            leading: iconBadge(context, Icons.wifi_rounded),
            title: Text(s.ip, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(tr(s, 'connectWifi')),
            trailing: IconButton(onPressed: s.refresh, icon: const Icon(Icons.refresh_rounded)),
          ),
        ], icon: Icons.wifi_rounded),
        FilledButton.icon(
          icon: const Icon(Icons.check_rounded),
          label: Text(tr(s, 'continue')),
          onPressed: _finish,
        ),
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
  bool showQr = false;
  bool showPassword = false;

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

    return pageList([
      if (s.revokedNames.isNotEmpty) ...[
        Card(
          color: colors.errorContainer,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: colors.onErrorContainer, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tr(s, 'accessRevoked'),
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: colors.onErrorContainer,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(s.revokedNames.join(', '), style: TextStyle(color: colors.onErrorContainer, fontSize: 12)),
                const SizedBox(height: 8),
                FilledButton.tonal(
                  onPressed: () async {
                    await s.chooseUploadFolder();
                    await s.checkPersistedAccess();
                  },
                  child: Text(tr(s, 'reselectFolder')),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
      ],
      Container(
        decoration: BoxDecoration(
          gradient: s.running
              ? LinearGradient(
                  colors: [
                    AppTheme.successColor.withValues(alpha: 0.12),
                    colors.surface,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: s.running ? null : colors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: s.running ? AppTheme.successColor.withValues(alpha: 0.45) : colors.outlineVariant,
            width: s.running ? 1.5 : 1,
          ),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    s.running ? Icons.wifi_tethering_rounded : Icons.portable_wifi_off_rounded,
                    color: statusColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(shape: BoxShape.circle, color: statusColor),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            status,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                      Text(
                        s.running
                            ? (s.ftpsStatus ? tr(s, 'encrypted') : tr(s, 'plaintext'))
                            : '${tr(s, 'user')}: ${s.username}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isAppActive ? colors.primaryContainer : colors.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    isAppActive ? tr(s, 'proEdition') : tr(s, 'free'),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: isAppActive ? colors.onPrimaryContainer : colors.onSurfaceVariant,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (s.availableIps.isNotEmpty) ...[
                    Row(
                      children: [
                        Icon(Icons.lan_outlined, size: 15, color: colors.onSurfaceVariant),
                        const SizedBox(width: 6),
                        Text(
                          tr(s, 'networkInterface'),
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              isExpanded: true,
                              isDense: true,
                              alignment: AlignmentDirectional.centerEnd,
                              value: s.effectiveIp,
                              items: s.availableIps
                                  .map(
                                    (item) => DropdownMenuItem<String>(
                                      value: item['ip'],
                                      child: Text(
                                        '${item['label']} · ${item['ip']}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) s.selectIp(v);
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Divider(height: 1),
                    ),
                  ],
                  Text(
                    tr(s, 'address'),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 2),
                  SelectableText(
                    s.running ? (s.address.isNotEmpty ? s.address : s.effectiveIp) : '—',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'monospace',
                    ),
                  ),
                  if (s.running && s.address.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.tonalIcon(
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: s.address));
                              notice(context, tr(s, 'copy'));
                            },
                            icon: const Icon(Icons.copy_rounded, size: 16),
                            label: Text(tr(s, 'copy'), style: const TextStyle(fontSize: 13)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.tonalIcon(
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                              visualDensity: VisualDensity.compact,
                              backgroundColor: showQr ? colors.primary : null,
                              foregroundColor: showQr ? colors.onPrimary : null,
                            ),
                            onPressed: () => setState(() => showQr = !showQr),
                            icon: const Icon(Icons.qr_code_2_rounded, size: 17),
                            label: const Text('QR', style: TextStyle(fontSize: 13)),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (showQr && s.running && s.address.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: colors.outlineVariant),
                        ),
                        child: QrImageView(data: s.address, size: 140, backgroundColor: Colors.white),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (s.running) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: s.anonymous
                    ? Row(
                        children: [
                          Icon(Icons.no_accounts_outlined, size: 16, color: colors.onSurfaceVariant),
                          const SizedBox(width: 8),
                          Text(
                            tr(s, 'readOnly'),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          Icon(Icons.key_rounded, size: 16, color: colors.primary),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${tr(s, 'user')}: ${s.username}',
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                Row(
                                  children: [
                                    Text(
                                      '${tr(s, 'password')}: ',
                                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                    Flexible(
                                      child: Text(
                                        showPassword ? s.activePassword : '••••••••',
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                          color: colors.onSurfaceVariant,
                                          fontWeight: showPassword ? FontWeight.w600 : FontWeight.normal,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: showPassword ? 'Hide' : 'Show',
                            onPressed: () => setState(() => showPassword = !showPassword),
                            icon: Icon(showPassword ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 18),
                          ),
                        ],
                      ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  s.ftps ? Icons.enhanced_encryption_rounded : Icons.lock_open_rounded,
                  size: 14,
                  color: s.ftps ? AppTheme.successColor : colors.onSurfaceVariant,
                ),
                const SizedBox(width: 5),
                Text(
                  s.ftps ? tr(s, 'encrypted') : tr(s, 'plaintext'),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                ),
                const Spacer(),
                Icon(Icons.group_outlined, size: 14, color: colors.onSurfaceVariant),
                const SizedBox(width: 4),
                Text(
                  '${tr(s, 'maxClients')}: ${s.maxClients}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: s.running ? AppTheme.errorColor : colors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                icon: Icon(s.running ? Icons.stop_rounded : Icons.play_arrow_rounded),
                onPressed: s.starting
                    ? null
                    : () async {
                        try {
                          if (s.running) {
                            await s.stop();
                          } else {
                            if (!s.ftps &&
                                await confirm(
                                  context,
                                  'Standard FTP is unencrypted. Only use it on a trusted local network.',
                                  s,
                                )) {
                              await s.start();
                            } else if (s.ftps) {
                              await s.start();
                            }
                          }
                        } catch (e) {
                          if (context.mounted) notice(context, e.toString());
                        }
                      },
                label: Text(s.running ? tr(s, 'stop') : tr(s, 'start')),
              ),
            ),
            if (s.lastError.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline_rounded, color: colors.onErrorContainer, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(s.lastError, style: TextStyle(color: colors.onErrorContainer, fontSize: 12)),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(child: _statCard(context, Icons.devices_rounded, tr(s, 'connected'), '${s.clientsCount}', colors.primary)),
          const SizedBox(width: 8),
          Expanded(child: _statCard(context, Icons.swap_vert_rounded, tr(s, 'transfers'), '${s.liveTransfers.length}', colors.secondary)),
        ],
      ),
      const SizedBox(height: 8),
      Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: _statTile(context, Icons.upload_rounded, tr(s, 'uploaded'), sizeText(s.totalUploaded), AppTheme.successColor),
              ),
              Container(
                width: 1,
                height: 32,
                margin: const EdgeInsets.symmetric(horizontal: 10),
                color: colors.outlineVariant,
              ),
              Expanded(
                child: _statTile(context, Icons.download_rounded, tr(s, 'downloaded'), sizeText(s.totalDownloaded), const Color(0xFF8B5CF6)),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Icon(Icons.speed_rounded, color: colors.secondary, size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${sizeText(s.uploadRate)}/s ↑  ·  ${sizeText(s.downloadRate)}/s ↓',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                '${Duration(milliseconds: s.sessionElapsedMs).inMinutes} min',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 14),
      Text(tr(s, 'transfers'), style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      if (s.liveTransfers.isEmpty)
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Center(
              child: Text('—', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
            ),
          ),
        ),
      ...s.liveTransfers.entries.map((item) {
        final e = item.value;
        final bytes = (e['bytes'] as num?)?.toDouble() ?? 0, size = (e['size'] as num?)?.toDouble() ?? 0;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        e['direction'] == 'upload' ? Icons.upload_rounded : Icons.download_rounded,
                        color: e['direction'] == 'upload' ? AppTheme.successColor : colors.primary,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          (e['filename'] ?? '').toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: tr(s, 'cancelTransfer'),
                        icon: const Icon(Icons.cancel_outlined, size: 18),
                        onPressed: () => s.cancel(item.key),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: LinearProgressIndicator(value: size > 0 ? (bytes / size).clamp(0, 1) : null, minHeight: 5),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${e['direction']} · ${sizeText(bytes)}${size > 0 ? ' / ${sizeText(size)}' : ''} · '
                    '${sizeText((e['speedBytesPerSecond'] as num?) ?? 0)}/s',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    ]);
  }

  Widget _statTile(BuildContext c, IconData icon, String title, String value, Color accent) {
    final colors = Theme.of(c).colorScheme;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: accent, size: 18),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(c).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(c).textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _statCard(BuildContext c, IconData icon, String title, String value, Color accent) {
    final colors = Theme.of(c).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: accent, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(c).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(c).textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ServerPage extends StatelessWidget {
  final AppState s;

  const ServerPage(this.s, {super.key});

  Future<void> _editNumber(
    BuildContext c,
    String title,
    String key,
    int current, {
    int min = 1024,
    int max = 65535,
  }) async {
    final text = await askText(c, s, title, initial: '$current', number: true);
    if (text == null) return;
    final n = int.tryParse(text);
    if (n == null || n < min || n > max) {
      if (c.mounted) notice(c, 'Enter a number between $min and $max');
      return;
    }
    await s.saveInt(key, n);
    if (s.running && c.mounted) notice(c, tr(s, 'restart'));
  }

  Future<void> _editNonNegative(BuildContext c, String title, String key, int current) async {
    final raw = await askText(c, s, title, initial: '$current', number: true);
    if (raw == null) return;
    final v = int.tryParse(raw);
    if (v == null || v < 0 || v > 100000000) {
      if (c.mounted) notice(c, 'Enter a number from 0 to 100000000');
      return;
    }
    await s.saveInt(key, v);
    if (s.running && c.mounted) notice(c, tr(s, 'restart'));
  }

  Future<void> _editString(BuildContext c, String title, String key, String current) async {
    final v = await askText(c, s, title, initial: current);
    if (v != null) {
      try {
        if (key == 'allowCidrs' || key == 'blockCidrs') {
          await FtpNative.call<bool>('validateCidrs', {'rules': v});
        }
        if (v.isEmpty && key != 'allowCidrs' && key != 'blockCidrs') return;
        await s.saveString(key, v);
        if (s.running && c.mounted) notice(c, tr(s, 'restart'));
      } catch (e) {
        if (c.mounted) notice(c, e.toString());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return pageList([
      section(context, tr(s, 'networkAndPorts'), [
        ListTile(
          leading: iconBadge(context, Icons.numbers_rounded),
          title: Text(tr(s, 'port'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text('${s.port}'),
          trailing: const Icon(Icons.edit_outlined),
          onTap: () => _editNumber(context, tr(s, 'port'), 'port', s.port),
        ),
        const Divider(indent: 66, endIndent: 12),
        ListTile(
          leading: iconBadge(context, Icons.swap_horiz_rounded),
          title: Text('${tr(s, 'passive')} · from', style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text('${s.passiveFrom}'),
          trailing: const Icon(Icons.edit_outlined),
          onTap: () => _editNumber(context, 'Passive range start', 'passiveFrom', s.passiveFrom),
        ),
        const Divider(indent: 66, endIndent: 12),
        ListTile(
          leading: iconBadge(context, Icons.swap_horiz_rounded),
          title: Text('${tr(s, 'passive')} · to', style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text('${s.passiveTo}'),
          trailing: const Icon(Icons.edit_outlined),
          onTap: () => _editNumber(context, 'Passive range end', 'passiveTo', s.passiveTo),
        ),
        const Divider(indent: 66, endIndent: 12),
        ListTile(
          leading: iconBadge(context, Icons.group_outlined),
          title: Text(tr(s, 'maxClients'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text('${s.maxClients}'),
          trailing: const Icon(Icons.edit_outlined),
          onTap: () => _editNumber(context, tr(s, 'maxClients'), 'maxClients', s.maxClients, min: 1, max: 20),
        ),
      ], icon: Icons.router_outlined),
      section(context, tr(s, 'authentication'), [
        ListTile(
          leading: iconBadge(context, Icons.account_circle_outlined),
          title: Row(
            children: [
              Expanded(child: Text(tr(s, 'user'), style: const TextStyle(fontWeight: FontWeight.w600))),
              proBadge(context),
            ],
          ),
          subtitle: Text(s.username),
          trailing: s.isPro ? const Icon(Icons.edit_outlined) : const Icon(Icons.lock_outline, size: 18),
          onTap: () {
            if (!s.isPro) {
              showProRequired(context, s);
              return;
            }
            _editString(context, tr(s, 'user'), 'username', s.username);
          },
        ),
        const Divider(indent: 66, endIndent: 12),
        ListTile(
          leading: iconBadge(context, Icons.key_rounded),
          title: Row(
            children: [
              Expanded(child: Text(tr(s, 'password'), style: const TextStyle(fontWeight: FontWeight.w600))),
              proBadge(context),
            ],
          ),
          subtitle: Text(s.isPro ? '••••••••' : AppState.defaultPassword),
          trailing: s.isPro ? const Icon(Icons.edit_outlined) : const Icon(Icons.lock_outline, size: 18),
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
        const Divider(indent: 66, endIndent: 12),
        SwitchListTile(
          secondary: iconBadge(context, Icons.no_accounts_outlined),
          title: Text(tr(s, 'anonymous'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(tr(s, 'readOnly')),
          value: s.anonymous,
          onChanged: (v) async {
            await s.saveBool('anonymous', v);
            if (context.mounted && s.running) notice(context, tr(s, 'restart'));
          },
        ),
        const Divider(indent: 66, endIndent: 12),
        SwitchListTile(
          secondary: iconBadge(context, Icons.enhanced_encryption_rounded, color: AppTheme.successColor),
          title: Text(tr(s, 'ftps'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(tr(s, 'encrypted')),
          value: s.ftps,
          onChanged: (v) async {
            await s.saveBool('ftps', v);
            if (context.mounted && s.running) notice(context, tr(s, 'restart'));
          },
        ),
        if (s.ftps) ...[
          const Divider(indent: 66, endIndent: 12),
          ListTile(
            leading: iconBadge(context, Icons.security_rounded, color: AppTheme.successColor),
            title: Text(tr(s, 'cert'), style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(
              s.certificateUri.isNotEmpty
                  ? 'Custom certificate selected'
                  : 'Using built-in default certificate (tap to import custom)',
            ),
            trailing: s.certificateUri.isNotEmpty
                ? IconButton(
                    tooltip: 'Use default certificate',
                    icon: const Icon(Icons.restore_rounded),
                    onPressed: () async {
                      await s.clearCertificate();
                      if (context.mounted && s.running) notice(context, tr(s, 'restart'));
                    },
                  )
                : const Icon(Icons.upload_file_rounded),
            onTap: () async {
              await s.pickCertificate();
            },
          ),
          if (s.certificateUri.isNotEmpty) ...[
            const Divider(indent: 66, endIndent: 12),
            ListTile(
              leading: iconBadge(context, Icons.password_rounded),
              title: Text(tr(s, 'certPassword'), style: const TextStyle(fontWeight: FontWeight.w600)),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () async {
                final p = await askText(context, s, tr(s, 'certPassword'), secret: true);
                if (p != null) await s.setCertPassword(p);
              },
            ),
          ],
        ],
        const Divider(indent: 66, endIndent: 12),
        ListTile(
          leading: iconBadge(context, Icons.people_outline_rounded),
          title: Row(
            children: [
              Expanded(child: Text(tr(s, 'extraUsers'), style: const TextStyle(fontWeight: FontWeight.w600))),
              proBadge(context),
            ],
          ),
          subtitle: Text('${s.extraUsers.length} accounts'),
          trailing: Icon(s.isPro ? Icons.chevron_right_rounded : Icons.lock_outline, size: s.isPro ? 24 : 18),
          onTap: () {
            if (!s.isPro) {
              showProRequired(context, s);
              return;
            }
            Navigator.push(context, MaterialPageRoute(builder: (_) => ExtraUsersPage(s)));
          },
        ),
      ], icon: Icons.shield_outlined),
      section(context, tr(s, 'uploadFolder'), [
        ListTile(
          leading: iconBadge(context, Icons.drive_folder_upload_rounded),
          title: Text(tr(s, 'uploadFolder'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(s.uploadFolder == null ? tr(s, 'notSet') : s.uploadFolder!.name),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () async {
            try {
              await s.chooseUploadFolder();
            } catch (e) {
              if (context.mounted) notice(context, e.toString());
            }
          },
        ),
        if (s.uploadFolder != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () async {
                if (await confirm(context, 'Remove the selected upload destination?', s)) await s.clearUploadFolder();
              },
              icon: const Icon(Icons.remove_circle_outline),
              label: Text(tr(s, 'removeUploadFolder')),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Text(tr(s, 'uploadFolderHelp'), style: Theme.of(context).textTheme.bodySmall),
        ),
      ], icon: Icons.drive_folder_upload_rounded),
      section(context, tr(s, 'share'), [
        if (s.shares.isEmpty)
          ListTile(
            leading: iconBadge(context, Icons.folder_off_outlined),
            title: Text(tr(s, 'noShares')),
          ),
        ...s.shares.map(
          (e) => ListTile(
            leading: iconBadge(context, e.tree ? Icons.folder_rounded : Icons.insert_drive_file_rounded),
            title: Text(e.name, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(e.tree ? 'Folder' : 'File'),
            trailing: IconButton(
              tooltip: 'Remove',
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: () async {
                if (await confirm(context, 'Remove ${e.name} from FTP sharing?', s)) await s.removeShare(e.uri);
              },
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () async {
                  await s.addShares(true);
                },
                icon: const Icon(Icons.create_new_folder_outlined),
                label: Text(tr(s, 'addFolder')),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  await s.addShares(false);
                },
                icon: const Icon(Icons.note_add_outlined),
                label: Text(tr(s, 'addFiles')),
              ),
            ],
          ),
        ),
      ], icon: Icons.folder_shared_outlined),
      section(context, tr(s, 'permissions'), [
        ...AppState.permissionNames.map((name) {
          final isBasic = name == 'upload' || name == 'download';
          final locked = !isBasic && !s.isPro;
          return SwitchListTile(
            secondary: iconBadge(
              context,
              name == 'upload'
                  ? Icons.upload_rounded
                  : name == 'download'
                  ? Icons.download_rounded
                  : Icons.admin_panel_settings_outlined,
              color: name == 'upload'
                  ? AppTheme.successColor
                  : name == 'download'
                  ? Theme.of(context).colorScheme.primary
                  : null,
            ),
            title: Row(
              children: [
                Expanded(child: Text(tr(s, 'op_$name'), style: const TextStyle(fontWeight: FontWeight.w600))),
                if (!isBasic) proBadge(context),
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
            'Anonymous accounts remain read-only. Java enforces every operation, including direct FTP commands.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ], icon: Icons.rule_folder_outlined),
      section(context, tr(s, 'advanced'), [
        ListTile(
          leading: iconBadge(context, Icons.verified_outlined),
          title: Row(
            children: [
              Expanded(child: Text(tr(s, 'allowedCidrs'), style: const TextStyle(fontWeight: FontWeight.w600))),
              proBadge(context),
            ],
          ),
          subtitle: Text(s.allowCidrs.isEmpty ? tr(s, 'allLocalClients') : s.allowCidrs),
          trailing: s.isPro ? const Icon(Icons.edit_outlined) : const Icon(Icons.lock_outline, size: 18),
          onTap: () {
            if (!s.isPro) {
              showProRequired(context, s);
              return;
            }
            _editString(context, tr(s, 'allowedCidrs'), 'allowCidrs', s.allowCidrs);
          },
        ),
        const Divider(indent: 66, endIndent: 12),
        ListTile(
          leading: iconBadge(context, Icons.block_rounded, color: AppTheme.errorColor),
          title: Text(tr(s, 'blockedCidrs'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(s.blockCidrs.isEmpty ? tr(s, 'none') : s.blockCidrs),
          trailing: const Icon(Icons.edit_outlined),
          onTap: () => _editString(context, tr(s, 'blockedCidrs'), 'blockCidrs', s.blockCidrs),
        ),
        const Divider(indent: 66, endIndent: 12),
        ListTile(
          leading: iconBadge(context, Icons.data_usage_rounded),
          title: Text(tr(s, 'uploadLimit'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text('${s.maxUploadMb} MiB (0 = unlimited)'),
          onTap: () => _editNonNegative(context, tr(s, 'uploadLimit'), 'maxUploadMb', s.maxUploadMb),
        ),
        const Divider(indent: 66, endIndent: 12),
        ListTile(
          leading: iconBadge(context, Icons.upload_file_rounded),
          title: Text(tr(s, 'uploadSpeed'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text('${s.uploadLimitKbps} KiB/s (0 = unlimited)'),
          onTap: () => _editNonNegative(context, tr(s, 'uploadSpeed'), 'uploadLimitKbps', s.uploadLimitKbps),
        ),
        const Divider(indent: 66, endIndent: 12),
        ListTile(
          leading: iconBadge(context, Icons.download_for_offline_outlined),
          title: Text(tr(s, 'downloadSpeed'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text('${s.downloadLimitKbps} KiB/s (0 = unlimited)'),
          onTap: () => _editNonNegative(context, tr(s, 'downloadSpeed'), 'downloadLimitKbps', s.downloadLimitKbps),
        ),
        const Divider(indent: 66, endIndent: 12),
        ListTile(
          leading: iconBadge(context, Icons.file_copy_outlined),
          title: Row(
            children: [
              Expanded(child: Text(tr(s, 'overwrite'), style: const TextStyle(fontWeight: FontWeight.w600))),
              proBadge(context),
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
        const Divider(indent: 66, endIndent: 12),
        ListTile(
          leading: iconBadge(context, Icons.bookmarks_outlined),
          title: Text(tr(s, 'profiles'), style: const TextStyle(fontWeight: FontWeight.w600)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfilesPage(s))),
        ),
      ], icon: Icons.security_rounded),
    ]);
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
                  Text(tr(s, 'noClients'), style: TextStyle(color: colors.onSurfaceVariant, fontWeight: FontWeight.w500)),
                ],
              ),
            ),
          ),
        ...s.clients.map(
          (d) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              child: ExpansionTile(
                leading: iconBadge(context, Icons.computer_rounded),
                title: Text('${d.ip}:${d.port}', style: const TextStyle(fontWeight: FontWeight.w700)),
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
                          if (await confirm(context, 'Disconnect ${d.ip}?', s)) await s.disconnect(d.id);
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
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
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
            if (snap.data!.isEmpty) return const Card(child: ListTile(title: Text('No previous sessions')));
            return Column(
              children: snap.data!
                  .map(
                    (e) {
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
                              '${e['ip'] ?? ''} · ${e['username'] ?? 'guest'}',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(moment(s, (e['started'] as num?)?.toInt() ?? 0)),
                            trailing: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: (active ? AppTheme.successColor : colors.outline).withValues(alpha: 0.12),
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
                    },
                  )
                  .toList(),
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

  int get until => dateRange == null ? 0 : dateRange!.end.add(const Duration(days: 1)).millisecondsSinceEpoch - 1;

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
          IconButton.filledTonal(tooltip: tr(s, 'refresh'), onPressed: reload, icon: const Icon(Icons.refresh_rounded)),
          const SizedBox(width: 4),
          IconButton.filledTonal(
            tooltip: tr(s, 'clear'),
            onPressed: () async {
              if (await confirm(context, 'Delete all activity logs?', s)) {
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
            items: [
              '',
              'ok',
              'error',
              'denied',
              'info',
            ].map((v) => DropdownMenuItem(value: v, child: Text(v.isEmpty ? tr(s, 'allStatuses') : v))).toList(),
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
              ...entries.map(
                (e) {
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
                                '${e['type'] ?? 'Event'}',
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
                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: badgeColor),
                                ),
                              ),
                          ],
                        ),
                        subtitle: Text(
                          '${moment(s, (e['time'] as num?)?.toInt() ?? 0)}\n${e['ip'] ?? ''} ${e['message'] ?? ''}',
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        isThreeLine: true,
                      ),
                    ),
                  );
                },
              ),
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
                    child: const Text('Previous'),
                  ),
                  TextButton(
                    onPressed: entries.length == 50
                        ? () {
                            offset += 50;
                            reload();
                          }
                        : null,
                    child: const Text('Next'),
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
            items: ['system', 'light', 'dark'].map((e) => DropdownMenuItem(value: e, child: Text(tr(s, e)))).toList(),
            onChanged: (v) {
              if (v != null) s.saveString('theme', v);
            },
          ),
        ),
        const Divider(indent: 16, endIndent: 16),
        ListTile(
          title: Text(tr(s, 'language'), style: const TextStyle(fontWeight: FontWeight.w600)),
          trailing: DropdownButton<String>(
            value: s.language,
            items: const [
              DropdownMenuItem(value: 'en', child: Text('English')),
              DropdownMenuItem(value: 'az', child: Text('Azərbaycan')),
              DropdownMenuItem(value: 'tr', child: Text('Türkçe')),
              DropdownMenuItem(value: 'ru', child: Text('Русский')),
            ],
            onChanged: (v) {
              if (v != null) s.saveString('language', v);
            },
          ),
        ),
        const Divider(indent: 16, endIndent: 16),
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
        const Divider(indent: 16, endIndent: 16),
        ListTile(
          title: Text(tr(s, 'clock'), style: const TextStyle(fontWeight: FontWeight.w600)),
          trailing: DropdownButton<String>(
            value: s.timeFormat,
            items: const [
              DropdownMenuItem(value: '24', child: Text('24 h')),
              DropdownMenuItem(value: '12', child: Text('12 h')),
            ],
            onChanged: (v) {
              if (v != null) s.saveString('clock', v);
            },
          ),
        ),
      ], showHeaderIcon: false),
      section(context, tr(s, 'lock'), [
        ListTile(
          title: Text(tr(s, s.hasPin ? 'changePin' : 'setPin'), style: const TextStyle(fontWeight: FontWeight.w600)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PinEditPage(s, replace: s.hasPin))),
        ),
        if (s.hasPin) ...[
          const Divider(indent: 16, endIndent: 16),
          ListTile(
            title: Text(tr(s, 'deletePin'), style: const TextStyle(fontWeight: FontWeight.w600)),
            onTap: () async {
              if (await confirm(context, 'Remove the application PIN?', s)) {
                final code = await askText(context, s, tr(s, 'pin'), secret: true, number: true);
                if (code != null && await s.verifyPin(code)) {
                  await s.deletePin();
                } else if (context.mounted) {
                  notice(context, tr(s, 'invalidPin'));
                }
              }
            },
          ),
        ],
      ], showHeaderIcon: false),
      section(context, tr(s, 'general'), [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              title: Text(tr(s, 'notification'), style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                s.notificationGranted ? tr(s, 'done') : tr(s, 'notificationOptional'),
              ),
              trailing: s.notificationGranted
                  ? Text(
                      tr(s, 'done'),
                      style: const TextStyle(color: AppTheme.successColor, fontWeight: FontWeight.w700),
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
                          notice(context, 'Enable notifications in Android App Settings if previously denied.');
                        }
                      },
                      child: Text(tr(s, 'grant')),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const Divider(indent: 16, endIndent: 16),
        ListTile(
          title: Text(tr(s, 'retention'), style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text('${s.retention} days'),
          trailing: DropdownButton<int>(
            value: s.retention,
            items: const [7, 30, 90].map((e) => DropdownMenuItem(value: e, child: Text('$e days'))).toList(),
            onChanged: (v) {
              if (v != null) s.setRetention(v);
            },
          ),
        ),
        ...['start', 'stop'].map(
          (operation) => Column(
            children: [
              const Divider(indent: 16, endIndent: 16),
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
                    await s.setDailySchedule(operation, int.parse(time[0]), int.parse(time[1]), enabled);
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
        const Divider(indent: 16, endIndent: 16),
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
        const Divider(indent: 16, endIndent: 16),
        ListTile(
          title: Text(tr(s, 'privacy'), style: const TextStyle(fontWeight: FontWeight.w600)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PrivacyPage(s))),
        ),
        const Divider(indent: 16, endIndent: 16),
        ListTile(
          title: Text(tr(s, 'about'), style: const TextStyle(fontWeight: FontWeight.w600)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AboutPage(s))),
        ),
      ], showHeaderIcon: false),
    ]);
  }
}

class PinEditPage extends StatefulWidget {
  final AppState s;
  final bool replace;

  const PinEditPage(this.s, {this.replace = false, super.key});

  @override
  State<PinEditPage> createState() => _PinEditPageState();
}

class _PinEditPageState extends State<PinEditPage> {
  final old = TextEditingController(), pin = TextEditingController(), again = TextEditingController();
  bool busy = false;

  @override
  void dispose() {
    old.dispose();
    pin.dispose();
    again.dispose();
    super.dispose();
  }

  Future<void> apply() async {
    final s = widget.s;
    if (!RegExp(r'^\d{4,8}$').hasMatch(pin.text) || pin.text != again.text) {
      notice(context, 'PINs must match and contain 4–8 digits');
      return;
    }
    setState(() => busy = true);
    if (widget.replace && !await s.verifyPin(old.text)) {
      if (mounted) {
        notice(context, tr(s, 'invalidPin'));
        setState(() => busy = false);
      }
      return;
    }
    await s.setPin(pin.text);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    return Scaffold(
      appBar: AppBar(title: Text(tr(s, widget.replace ? 'changePin' : 'setPin'))),
      body: pageList([
        if (widget.replace) ...[
          TextField(
            controller: old,
            obscureText: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Current PIN'),
          ),
          const SizedBox(height: 12),
        ],
        TextField(
          controller: pin,
          obscureText: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: tr(s, 'pin')),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: again,
          obscureText: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Confirm PIN'),
        ),
        const SizedBox(height: 20),
        FilledButton(onPressed: busy ? null : apply, child: Text(tr(s, 'save'))),
      ]),
    );
  }
}

class PinUnlockPage extends StatefulWidget {
  final AppState s;

  const PinUnlockPage(this.s, {super.key});

  @override
  State<PinUnlockPage> createState() => _PinUnlockPageState();
}

class _PinUnlockPageState extends State<PinUnlockPage> {
  final pin = TextEditingController();
  bool busy = false;

  @override
  void dispose() {
    pin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline_rounded, size: 70, color: Theme.of(context).colorScheme.primary),
                const SizedBox(height: 20),
                Text(tr(s, 'unlock'), style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 14),
                TextField(
                  controller: pin,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  decoration: InputDecoration(labelText: tr(s, 'pin')),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: busy
                        ? null
                        : () async {
                            setState(() => busy = true);
                            final ok = await s.verifyPin(pin.text);
                            if (mounted) {
                              setState(() => busy = false);
                              if (!ok) notice(context, tr(s, 'invalidPin'));
                            }
                          },
                    child: Text(tr(s, 'unlock')),
                  ),
                ),
                const SizedBox(height: 12),
                const Text('The FTP server continues running while the app is locked.', textAlign: TextAlign.center),
              ],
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
      Center(child: Text('FTP Server Pro', style: Theme.of(context).textTheme.headlineMedium)),
      const SizedBox(height: 12),
      const Text(
        'More clients, multiple FTP accounts, fine-grained permissions, IP access rules, transfer limits, custom profiles, advanced logs and scheduled operations.',
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 20),
      _plan(context, tr(s, 'monthly'), '\$1.99 / month'),
      const SizedBox(height: 10),
      _plan(context, tr(s, 'lifetime'), '\$8.00 · one-time'),
      const SizedBox(height: 10),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            '${tr(s, 'buyLater')}. Billing is not connected and no purchase button activates Pro. '
            'All users remain on Free until a verified entitlement provider is implemented.',
          ),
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
      const Center(child: Text('FTP Server · 0.1.0')),
      const SizedBox(height: 8),
      const Center(child: Text('Flutter UI • Native Java FTP service • Android 7+')),
      const SizedBox(height: 22),
      const Text(
        'Standard FTP is not encrypted. Explicit FTPS includes a built-in certificate or supports your own PKCS#12 certificate. '
        'This app must be tested on Android devices before production release.',
        textAlign: TextAlign.center,
      ),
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
      profiles = Map<String, dynamic>.from(jsonDecode(widget.state.preferences.getString('profiles') ?? '{}') as Map);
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
    if (mounted) notice(context, 'Loaded profile: $name');
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return Scaffold(
      appBar: AppBar(title: Text(tr(s, 'profiles'))),
      body: pageList([
        FilledButton.icon(
          icon: const Icon(Icons.save_outlined),
          label: Text(tr(s, 'save')),
          onPressed: () async {
            final name = await askText(context, s, 'Profile name');
            if (name == null || name.isEmpty) return;
            profiles[name] = snapshot();
            await persist();
          },
        ),
        const SizedBox(height: 12),
        ...profiles.keys.map(
          (name) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              child: ListTile(
                leading: iconBadge(context, Icons.bookmark_outline_rounded),
                title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Password not included'),
                onTap: () => load(name),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (await confirm(context, 'Delete $name?', s)) {
                      profiles.remove(name);
                      await persist();
                    }
                  },
                ),
              ),
            ),
          ),
        ),
      ]),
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
      notice(context, 'Maximum 10 additional users');
      return;
    }
    final username = await askText(context, s, tr(s, 'user'));
    if (username == null ||
        username.trim().isEmpty ||
        username == 'anonymous' ||
        username == s.username ||
        s.extraUsers.any((u) => u['username'] == username)) {
      if (mounted) notice(context, 'Please choose a unique username');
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
        FilledButton.icon(icon: const Icon(Icons.person_add_alt_1), label: Text(tr(s, 'addUser')), onPressed: add),
        const SizedBox(height: 12),
        ...s.extraUsers.map(
          (account) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              child: ExpansionTile(
                leading: iconBadge(context, Icons.person_outline_rounded),
                title: Text(account['username'].toString(), style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Individual FTP permissions · Password stored securely'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (await confirm(context, 'Remove ${account['username']}?', s)) {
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
        const Padding(
          padding: EdgeInsets.all(12),
          child: Text('Changes require server restart.'),
        ),
      ]),
    );
  }
}
