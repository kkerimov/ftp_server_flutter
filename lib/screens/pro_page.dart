import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../localization/app_translations.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class ProPage extends StatelessWidget {
  final AppState s;

  const ProPage(this.s, {super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(translate.pro)),
    body: pageList([
      const SizedBox(height: 22),
      Icon(Icons.workspace_premium_rounded, size: 78, color: Theme.of(context).colorScheme.primary),
      const SizedBox(height: 12),
      Center(child: Text(translate.proTitle, style: Theme.of(context).textTheme.headlineMedium)),
      const SizedBox(height: 12),
      Text(translate.proDescription, textAlign: TextAlign.center),
      const SizedBox(height: 20),
      _plan(context, translate.monthly, translate.monthlyPrice),
      const SizedBox(height: 10),
      _plan(context, translate.lifetime, translate.lifetimePrice),
      const SizedBox(height: 10),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(translate.format('proBillingNotice', {'buyLater': translate.buyLater})),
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
            child: FilledButton(onPressed: null, child: Text(translate.buyLater)),
          ),
        ],
      ),
    ),
  );
}

