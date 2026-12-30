import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../localization/app_translations.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'privacy_page.dart';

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
            ? translate.notificationRejected
            : translate.permissionNotGranted,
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
        title: Text(translate.setup, style: const TextStyle(fontWeight: FontWeight.w800)),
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
                      translate.setup,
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
                      '$doneSteps / $totalSteps ${translate.required.toLowerCase()}',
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
                          ? translate.stepNearby
                          : translate.uploadFolder,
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
                        label: translate.uploadFolder,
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
        section(context, translate.permissions, [
            ListTile(
              leading: Icon(
                networkOK ? Icons.check_circle_rounded : Icons.wifi_tethering_rounded,
                color: networkOK ? AppTheme.successColor : colors.primary,
              ),
              title: Text(
                translate.networkAccess,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                networkOK ? translate.done : translate.networkAccessHelp,
              ),
              trailing: networkOK
                  ? const Icon(Icons.check_rounded, color: AppTheme.successColor)
                  : FilledButton.tonal(
                      onPressed: () => _grant('network'),
                      child: Text(translate.grant),
                    ),
            ),
          ], showHeaderIcon: false),
        section(context, translate.storage, [
          ListTile(
            leading: Icon(
              s.uploadFolder != null
                  ? Icons.check_circle_rounded
                  : Icons.drive_folder_upload_rounded,
              color: s.uploadFolder != null ? AppTheme.successColor : colors.primary,
            ),
            title: Text(
              '${translate.uploadFolder} (${translate.required})',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(s.uploadFolder?.name ?? translate.notSet),
            trailing: FilledButton.tonal(
              onPressed: () async {
                await s.chooseUploadFolder();
                if (mounted) {
                  setState(() {});
                  await _maybeAutoFinish();
                }
              },
              child: Text(translate.choose),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Text(translate.uploadFolderHelp, style: Theme.of(context).textTheme.bodySmall),
          ),
        ], showHeaderIcon: false),
        section(context, translate.network, [
          ListTile(
            title: Text(
              s.effectiveIp == 'Unavailable' ? translate.notAvailable : s.effectiveIp,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(translate.connectWifi),
            trailing: IconButton(onPressed: s.refresh, icon: const Icon(Icons.refresh_rounded)),
          ),
        ], showHeaderIcon: false),
        section(context, '${translate.notification} (${translate.optional})', [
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
                  translate.notification,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  notificationsOK
                      ? translate.done
                      : s.notificationRejected
                      ? translate.notificationRejected
                      : notificationsSkipped
                      ? translate.skipped
                      : translate.notificationOptional,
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
                          child: Text(translate.skip),
                        ),
                        const SizedBox(width: 8),
                      ],
                      FilledButton.tonal(
                        onPressed: () => _grant('notification'),
                        child: Text(translate.grant),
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

