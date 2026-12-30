import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../localization/app_translations.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'extra_users_page.dart';
import 'ip_rules_page.dart';
import 'profiles_page.dart';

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
      if (c.mounted) notice(c, translate.format('enterNumberBetween', {'min': min, 'max': max}));
      return;
    }
    await s.saveInt(key, n);
    if (s.running && c.mounted) notice(c, translate.restart);
  }

  Future<void> _editNonNegative(BuildContext c, String title, String key, int current) async {
    final s = widget.s;
    final raw = await askText(c, s, title, initial: '$current', number: true);
    if (raw == null) return;
    final v = int.tryParse(raw);
    if (v == null || v < 0 || v > 100000000) {
      if (c.mounted) notice(c, translate.enterNumberFromZero);
      return;
    }
    await s.saveInt(key, v);
    if (s.running && c.mounted) notice(c, translate.restart);
  }

  Future<void> _editString(BuildContext c, String title, String key, String current) async {
    final s = widget.s;
    final v = await askText(c, s, title, initial: current);
    if (v != null && v.isNotEmpty) {
      await s.saveString(key, v);
      if (s.running && c.mounted) notice(c, translate.restart);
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
                        translate.serverConfig,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        s.ftps ? translate.encrypted : translate.plaintext,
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
                        s.running ? translate.running : translate.stopped,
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
                  label: s.uploadFolder != null ? s.uploadFolder!.name : translate.notSet,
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
                        translate.restart,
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
      (Icons.folder_outlined, translate.tabStorage),
      (Icons.shield_outlined, translate.tabAccess),
      (Icons.hub_outlined, translate.tabNetwork),
      (Icons.tune_rounded, translate.tabRules),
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
        _sectionLabel(context, translate.uploadFolder),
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
                            s.uploadFolder?.name ?? translate.notSet,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            translate.uploadFolderShortHelp,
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
                          tooltip: translate.choose,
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
                            tooltip: translate.showInExplorer,
                            icon: Icon(Icons.visibility_outlined, size: 19, color: colors.primary),
                            onPressed: () async {
                              try {
                                await s.openUploadFolder();
                              } catch (e) {
                                if (context.mounted) notice(context, translate.fileManagerUnavailable);
                              }
                            },
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.all(6),
                            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                            tooltip: translate.removeUploadFolder,
                            icon: Icon(Icons.delete_outline_rounded, size: 19, color: colors.error),
                            onPressed: () async {
                              if (await confirm(context, translate.confirmRemoveUploadFolder, s)) {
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
                    translate.uploadFolderHelp,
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
                    translate.includePreviousFiles,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  subtitle: Text(
                    translate.includePreviousFilesHelp,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      height: 1.3,
                    ),
                  ),
                  value: s.includePreviousUploadFiles,
                  onChanged: (v) async {
                    await s.saveBool('includePreviousUploadFiles', v);
                    if (s.running && context.mounted) notice(context, translate.restart);
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        _sectionLabel(
          context,
          translate.share,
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
                  label: Text(selectingShares ? translate.done : translate.select),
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
                          translate.noShares,
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          translate.sharedHelp,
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
                      translate.format('itemsCount', {'count': s.shares.length}),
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
                          e.tree ? translate.folder : translate.file,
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
                                tooltip: translate.remove,
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  size: 19,
                                  color: colors.error,
                                ),
                                onPressed: () async {
                                  if (await confirm(
                                    context,
                                    translate.format('confirmRemoveShare', {'name': e.name}),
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
                                    ? translate.deselectAll
                                    : translate.selectAll,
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
                            child: Text(translate.cancel),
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
                                  translate.format('confirmRemoveSelectedShares', {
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
                        label: Text('${translate.removeSelected} (${selectedShareUris.length})'),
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
                            translate.addFolder,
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
                            translate.addFiles,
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
        _sectionLabel(context, translate.security),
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
                  translate.ftps,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: s.ftps ? AppTheme.successColor : colors.onSurface,
                  ),
                ),
                subtitle: Text(
                  s.ftps ? translate.encrypted : translate.plaintext,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                activeThumbColor: Colors.white,
                activeTrackColor: AppTheme.successColor,
                value: s.ftps,
                onChanged: (v) async {
                  await s.saveBool('ftps', v);
                  if (context.mounted && s.running) notice(context, translate.restart);
                },
              ),
              if (s.ftps) ...[
                Divider(color: AppTheme.successColor.withValues(alpha: 0.25), height: 1),
                ListTile(
                  leading: const Icon(Icons.workspace_premium_outlined, color: AppTheme.successColor),
                  title: Text(
                    translate.cert,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  subtitle: Text(
                    s.certificateUri.isNotEmpty
                        ? translate.customCertSelected
                        : translate.builtinCertHint,
                  ),
                  trailing: s.certificateUri.isNotEmpty
                      ? IconButton(
                          tooltip: translate.useBuiltinCert,
                          icon: const Icon(Icons.restore_rounded, color: AppTheme.successColor),
                          onPressed: () async {
                            await s.clearCertificate();
                            if (context.mounted && s.running) notice(context, translate.restart);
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
                      translate.certPassword,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                    ),
                    trailing: editBadge(context),
                    onTap: () async {
                      final p = await askText(context, s, translate.certPassword, secret: true);
                      if (p != null) await s.setCertPassword(p);
                    },
                  ),
                ],
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
        _sectionLabel(context, translate.credentials),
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
                      child: Text(translate.user, style: const TextStyle(fontWeight: FontWeight.w600)),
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
                  _editString(context, translate.user, 'username', s.username);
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
                        translate.password,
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
                  final text = await askText(context, s, translate.password, secret: true);
                  if (text != null && text.isNotEmpty) {
                    await s.setPassword(text);
                    if (context.mounted) notice(context, translate.restart);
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
                        translate.extraUsers,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 6),
                    proBadge(context, s),
                  ],
                ),
                subtitle: Text(translate.format('accountsCount', {'count': s.extraUsers.length})),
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
        _sectionLabel(context, translate.guest),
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
                  translate.anonymous,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(translate.readOnly),
                value: s.anonymous,
                onChanged: (v) async {
                  await s.saveBool('anonymous', v);
                  if (context.mounted && s.running) notice(context, translate.restart);
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: iconBadge(context, Icons.admin_panel_settings_outlined),
                title: Text(
                  translate.changeGuestPermissions,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(translate.guestPermsHelp),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  if (s.running) {
                    notice(context, translate.stopServerFirst);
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
        _sectionLabel(context, translate.networkAndPorts),
        Row(
          children: [
            _metricTile(
              context,
              icon: Icons.tag_rounded,
              label: translate.port,
              value: '${s.port}',
              helper: translate.portHelp,
              onTap: () => _editNumber(context, translate.port, 'port', s.port),
            ),
            const SizedBox(width: 10),
            _metricTile(
              context,
              icon: Icons.devices_rounded,
              label: translate.maxClients,
              value: '${s.maxClients}',
              helper: translate.maxClientsHelp,
              onTap: () => _editNumber(
                context,
                translate.maxClients,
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
                      translate.passive,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  translate.passiveHelp,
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
                          translate.passiveRangeStart,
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
                          translate.passiveRangeEnd,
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
        _sectionLabel(context, translate.permissions),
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
                      translate.guestPermsActiveNotice,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      if (s.running) {
                        notice(context, translate.stopServerFirst);
                        return;
                      }
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => AnonymousPermissionsPage(s)),
                      );
                    },
                    child: Text(translate.tabAccess),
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
                                translate.byKey('op_$name'),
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
                          if (context.mounted && s.running) notice(context, translate.restart);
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
                    translate.permissionsEnforcedNote,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 20),
        _sectionLabel(context, translate.limitsTitle),
        Row(
          children: [
            _limitTile(
              context,
              icon: Icons.data_usage_rounded,
              label: translate.uploadLimit,
              value: s.maxUploadMb == 0 ? translate.unlimited : '${s.maxUploadMb} MiB',
              onTap: () => _editNonNegative(
                context,
                translate.uploadLimit,
                'maxUploadMb',
                s.maxUploadMb,
              ),
            ),
            const SizedBox(width: 8),
            _limitTile(
              context,
              icon: Icons.upload_rounded,
              label: translate.uploadSpeed,
              value: s.uploadLimitKbps == 0 ? translate.unlimited : '${s.uploadLimitKbps} KiB/s',
              onTap: () => _editNonNegative(
                context,
                translate.uploadSpeed,
                'uploadLimitKbps',
                s.uploadLimitKbps,
              ),
            ),
            const SizedBox(width: 8),
            _limitTile(
              context,
              icon: Icons.download_rounded,
              label: translate.downloadSpeed,
              value: s.downloadLimitKbps == 0 ? translate.unlimited : '${s.downloadLimitKbps} KiB/s',
              onTap: () => _editNonNegative(
                context,
                translate.downloadSpeed,
                'downloadLimitKbps',
                s.downloadLimitKbps,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _sectionLabel(context, translate.rulesIpTitle),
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
                        translate.allowedCidrs,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 6),
                    proBadge(context, s),
                  ],
                ),
                subtitle: Text(
                  s.allowCidrs.isEmpty ? translate.allLocalClients : s.allowCidrs,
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
                  translate.blockedCidrs,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  s.blockCidrs.isEmpty ? translate.none : s.blockCidrs,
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
              translate.profiles,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(translate.profilesShortHelp),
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
        appBar: AppBar(title: Text(translate.anonymousPermissions)),
        body: pageList([
          section(context, translate.anonymousPermissions, [
            ...AppState.permissionNames.map((name) {
              final isBasic = name == 'upload' || name == 'download';
              final locked = !isBasic && !s.isPro;
              return SwitchListTile(
                title: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        translate.byKey('op_$name'),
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

