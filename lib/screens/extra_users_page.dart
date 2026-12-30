import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../localization/app_translations.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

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
      notice(context, translate.maxExtraUsers);
      return;
    }
    final username = await askText(context, s, translate.user);
    if (username == null ||
        username.trim().isEmpty ||
        username == 'anonymous' ||
        username == s.username ||
        s.extraUsers.any((u) => u['username'] == username)) {
      if (mounted) notice(context, translate.chooseUniqueUsername);
      return;
    }
    if (!mounted) return;
    final password = await askText(context, s, translate.password, secret: true);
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
      appBar: AppBar(title: Text(translate.extraUsers)),
      body: pageList([
        FilledButton.icon(
          icon: const Icon(Icons.person_add_alt_1),
          label: Text(translate.addUser),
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
                subtitle: Text(translate.extraUserSubtitle),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (await confirm(
                      context,
                      translate.format('confirmRemoveName', {'name': account['username']}),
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
                    title: Text(translate.password),
                    trailing: const Icon(Icons.edit),
                    onTap: () async {
                      final pass = await askText(context, s, translate.password, secret: true);
                      if (pass != null && pass.isNotEmpty) {
                        account['password'] = pass;
                        await s.saveExtraUsers();
                      }
                    },
                  ),
                  ...AppState.permissionNames.map(
                    (key) => SwitchListTile(
                      title: Text(translate.byKey('op_$key')),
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
        Padding(padding: const EdgeInsets.all(12), child: Text(translate.changesRequireRestart)),
      ]),
    );
  }
}

