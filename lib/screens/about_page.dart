import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../localization/app_translations.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class AboutPage extends StatelessWidget {
  final AppState s;

  const AboutPage(this.s, {super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(translate.about)),
    body: pageList([
      const SizedBox(height: 50),
      Icon(Icons.hub_rounded, size: 88, color: Theme.of(context).colorScheme.primary),
      const SizedBox(height: 20),
      Center(child: Text('${translate.app} · 0.1.0')),
      const SizedBox(height: 8),
      Center(child: Text(translate.aboutTechStack)),
      const SizedBox(height: 22),
      Text(translate.aboutDisclaimer, textAlign: TextAlign.center),
    ]),
  );
}

/// Named profiles contain non-secret server preferences only.
/// Passwords remain in secure storage and are never copied into profile JSON.
