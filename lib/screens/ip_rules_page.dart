import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../localization/app_translations.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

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
    if (widget.s.running && mounted) notice(context, translate.restart);
  }

  Future<void> _add() async {
    final entry = controller.text.trim();
    if (entry.isEmpty) return;
    if (rules.contains(entry)) {
      notice(context, translate.alreadyInList);
      return;
    }
    try {
      await FtpNative.call<bool>('validateCidrs', {'rules': entry});
      rules.add(entry);
      await _saveList();
      controller.clear();
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) notice(context, translate.invalidIpOrSubnet);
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
      appBar: AppBar(title: Text(translate.byKey(widget.isAllow ? 'allowedCidrs' : 'blockedCidrs'))),
      body: pageList([
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                decoration: InputDecoration(hintText: translate.ipRuleHint),
                onSubmitted: (_) => _add(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: _add,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(translate.add),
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
                  widget.isAllow ? translate.allLocalClients : translate.none,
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
