import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../localization/app_translations.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'about_page.dart';
import 'pin_pad_page.dart';
import 'privacy_page.dart';
import 'pro_page.dart';

bool isAppActive = true;

class SettingsPage extends StatelessWidget {
  final AppState s;

  const SettingsPage(this.s, {super.key});

  Widget _buildProCard(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gradientColors = isDark
        ? const [Color(0xFF0F172A), Color(0xFF1E3A8A), Color(0xFF1D4ED8)]
        : const [Color(0xFF1E3A8A), Color(0xFF1E40AF), Color(0xFF2563EB)];
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: gradientColors,
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: const Color(0xFF60A5FA).withValues(alpha: isDark ? 0.35 : 0.45),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF1E40AF).withValues(alpha: isDark ? 0.35 : 0.28),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProPage(s))),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
                        ),
                        child: const Icon(
                          Icons.workspace_premium_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          translate.pro,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.32)),
                        ),
                        child: const Text(
                          'PRO',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    translate.proCardSubtitle,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.90),
                      fontSize: 13.5,
                      height: 1.38,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: ['FTPS', 'Users & IP', 'Profiles'].map((label) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.check_rounded, size: 13, color: Colors.white),
                            const SizedBox(width: 4),
                            Text(
                              label,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF1E3A8A),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProPage(s))),
                      icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                      label: Text(
                        translate.upgradeNow,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return pageList([
      _buildProCard(context),
      section(context, translate.appearance, [
        ListTile(
          title: Text(translate.theme, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(translate.byKey(s.themeMode)),
          trailing: DropdownButton<String>(
            value: s.themeMode,
            items: [
              'system',
              'light',
              'dark',
            ].map((e) => DropdownMenuItem(value: e, child: Text(translate.byKey(e)))).toList(),
            onChanged: (v) {
              if (v != null) s.saveString('theme', v);
            },
          ),
        ),
        ListTile(
          title: Text(translate.language, style: const TextStyle(fontWeight: FontWeight.w600)),
          trailing: DropdownButton<String>(
            value: s.language,
            items: [
              DropdownMenuItem(value: 'en', child: Text(translate.lang_en)),
              DropdownMenuItem(value: 'az', child: Text(translate.lang_az)),
              DropdownMenuItem(value: 'tr', child: Text(translate.lang_tr)),
              DropdownMenuItem(value: 'ru', child: Text(translate.lang_ru)),
            ],
            onChanged: (v) {
              if (v != null) s.saveString('language', v);
            },
          ),
        ),
        ListTile(
          title: Text(translate.date, style: const TextStyle(fontWeight: FontWeight.w600)),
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
        ListTile(
          title: Text(translate.clock, style: const TextStyle(fontWeight: FontWeight.w600)),
          trailing: DropdownButton<String>(
            value: s.timeFormat,
            items: [
              DropdownMenuItem(value: '24', child: Text(translate.clock24)),
              DropdownMenuItem(value: '12', child: Text(translate.clock12)),
            ],
            onChanged: (v) {
              if (v != null) s.saveString('clock', v);
            },
          ),
        ),
      ], showHeaderIcon: false),
      section(context, translate.lock, [
        ListTile(
          title: Text(
            translate.byKey(s.hasPin ? 'changePin' : 'setPin'),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PinPadPage(s, mode: s.hasPin ? PinMode.changePin : PinMode.setPin),
            ),
          ),
        ),
        if (s.hasPin)
          ListTile(
            title: Text(translate.deletePin, style: const TextStyle(fontWeight: FontWeight.w600)),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => PinPadPage(s, mode: PinMode.deletePin)),
            ),
          ),
      ], showHeaderIcon: false),
      section(context, translate.notification, [
        SwitchListTile(
          title: Text(
            translate.notification,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            s.notificationsEnabled
                ? translate.notificationsOnHelp
                : s.notificationGranted
                ? translate.notificationsOffHelp
                : translate.notificationOptional,
          ),
          value: s.notificationsEnabled,
          onChanged: (v) async {
            final ok = await s.setNotificationsEnabled(v);
            if (v && !ok && context.mounted) {
              notice(context, translate.enableNotificationsInSettings);
            }
          },
        ),
        SwitchListTile(
          title: Text(translate.hourlyReminder, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(
            s.notificationsEnabled
                ? translate.hourlyReminderHelp
                : translate.hourlyReminderNeedsPermission,
          ),
          value: s.hourlyReminder,
          onChanged: s.notificationsEnabled
              ? (v) async {
                  try {
                    await s.setHourlyReminder(v);
                  } catch (e) {
                    if (context.mounted) notice(context, e.toString());
                  }
                }
              : null,
        ),
      ], showHeaderIcon: false),
      section(context, translate.general, [
        ListTile(
          title: Text(translate.retention, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(translate.format('daysCount', {'count': s.retention})),
          trailing: DropdownButton<int>(
            value: s.retention,
            items: const [7, 30, 90]
                .map(
                  (e) => DropdownMenuItem(value: e, child: Text(translate.format('daysCount', {'count': e}))),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) s.setRetention(v);
            },
          ),
        ),
        ...['start', 'stop'].map(
          (operation) => Column(
            children: [
              ListTile(
                title: Text(
                  operation == 'start' ? translate.scheduledStart : translate.scheduledStop,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(s.scheduleTime(operation)),
                trailing: Switch(
                  value: s.scheduleEnabled(operation),
                  onChanged: (enabled) async {
                    final time = s.scheduleTime(operation).split(':');
                    await s.setDailySchedule(
                      operation,
                      int.parse(time[0]),
                      int.parse(time[1]),
                      enabled,
                    );
                    if (context.mounted) notice(context, translate.scheduleNotice);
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
                    if (context.mounted) notice(context, translate.scheduleNotice);
                  }
                },
              ),
            ],
          ),
        ),
        SwitchListTile(
          title: Text(translate.autoStart, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(translate.autoStartHelp),
          value: s.autoStart,
          onChanged: (v) async {
            try {
              await s.setBootStart(v);
            } catch (e) {
              if (context.mounted) notice(context, e.toString());
            }
          },
        ),
        SwitchListTile(
          title: Text(translate.autoReconnect, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(translate.autoReconnectHelp),
          value: s.autoReconnect,
          onChanged: (v) async {
            try {
              await s.setAutoReconnect(v);
            } catch (e) {
              if (context.mounted) notice(context, e.toString());
            }
          },
        ),
      ], showHeaderIcon: false),
      section(context, translate.security, [
        ListTile(
          title: Text(translate.privacy, style: const TextStyle(fontWeight: FontWeight.w600)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PrivacyPage(s))),
        ),
        ListTile(
          title: Text(translate.about, style: const TextStyle(fontWeight: FontWeight.w600)),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AboutPage(s))),
        ),
      ], showHeaderIcon: false),
    ]);
  }
}

