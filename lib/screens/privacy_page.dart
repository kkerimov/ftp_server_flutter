import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../localization/app_translations.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class PrivacyPage extends StatelessWidget {
  final AppState s;
  final bool initial;

  const PrivacyPage(this.s, {this.initial = false, super.key});

  @override
  Widget build(BuildContext context) {
    final lines = [
      translate.privacyInfo1,
      translate.privacyInfo2,
      translate.privacyInfo3,
      translate.privacyInfo4,
      translate.privacyInfo5,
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
      appBar: AppBar(title: Text(translate.privacy)),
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
              translate.privacy,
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
                label: Text(translate.accept),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

