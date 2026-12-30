import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ftp_server/screens/settings_page.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../localization/app_translations.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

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
          if (mounted) notice(context, translate.wifiRequired);
          return;
        }
        if (!s.ftps && await confirm(context, translate.unencryptedFtpWarning, s)) {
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
        ? translate.starting
        : s.running
        ? translate.running
        : translate.stopped;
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
                translate.format('minutesShort', {'count': elapsedMinutes}),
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
                  label: Text(translate.address, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                ButtonSegment<int>(
                  value: 1,
                  icon: const Icon(Icons.speed_rounded, size: 18),
                  label: Text(
                    '${translate.transfers} (${s.liveTransfers.length})',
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
                  title: translate.accessRevoked,
                  body: s.revokedNames.join(', '),
                  action: FilledButton.tonal(
                    onPressed: () async {
                      await s.chooseUploadFolder();
                      await s.checkPersistedAccess();
                    },
                    child: Text(translate.reselectFolder),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (s.lastError.isNotEmpty) ...[
                _alertBanner(
                  context,
                  icon: Icons.error_outline_rounded,
                  title: translate.error,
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
                            isAppActive ? translate.proEdition : translate.free,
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
                      s.ftps ? translate.encrypted : translate.plaintext,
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
                label: Text(s.running ? translate.stop : translate.start),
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
              translate.networkInterface,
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
            label: Text(s.effectiveIp == 'Unavailable' ? translate.notAvailable : s.effectiveIp),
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
                        notice(context, translate.copy);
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
                      translate.stopped,
                      textAlign: TextAlign.center,
                      style: Theme.of(
                        context,
                      ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      s.effectiveIp == 'Unavailable' ? translate.notAvailable : s.effectiveIp,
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
                        translate.readOnly,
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
                                translate.user,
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
                          tooltip: translate.copy,
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: s.username));
                            notice(context, translate.copy);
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
                                translate.password,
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
                          tooltip: showPassword ? translate.hide : translate.show,
                          onPressed: () => setState(() => showPassword = !showPassword),
                          icon: Icon(
                            showPassword ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                            size: 18,
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: translate.copy,
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: s.activePassword));
                            notice(context, translate.copy);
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
                          translate.uploaded,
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
                          translate.downloaded,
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
                  translate.none,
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
                        tooltip: translate.cancelTransfer,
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

