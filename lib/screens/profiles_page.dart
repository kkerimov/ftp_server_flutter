import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../localization/app_translations.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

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
      notice(context, translate.restart);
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
    if (mounted) notice(context, translate.format('loadedProfile', {'name': name}));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(translate.profiles)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: profiles.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Text(
                          translate.noProfilesFound,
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
                                  subtitle: Text(translate.passwordNotIncluded),
                                  onTap: () => load(name),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.delete_outline),
                                    onPressed: () async {
                                      if (await confirm(
                                        context,
                                        translate.format('confirmDeleteName', {'name': name}),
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
                  label: Text(translate.save),
                  onPressed: () async {
                    final name = await askText(context, s, translate.profileName);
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

