import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../localization/app_translations.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

enum PinMode { unlock, setPin, changePin, deletePin }

class PinPadPage extends StatefulWidget {
  final AppState s;
  final PinMode mode;

  const PinPadPage(this.s, {required this.mode, super.key});

  @override
  State<PinPadPage> createState() => _PinPadPageState();
}

class _PinPadPageState extends State<PinPadPage> {
  String entered = '';
  String firstPin = '';
  int step = 0;
  bool busy = false;
  bool error = false;

  int get targetLength =>
      (widget.mode == PinMode.unlock ||
          widget.mode == PinMode.deletePin ||
          (widget.mode == PinMode.changePin && step == 0))
      ? widget.s.pinLength
      : 4;

  String get heading {
    final s = widget.s;
    switch (widget.mode) {
      case PinMode.unlock:
        return translate.unlock;
      case PinMode.deletePin:
        return translate.deletePin;
      case PinMode.setPin:
        return step == 0 ? translate.setPin : translate.confirmPin;
      case PinMode.changePin:
        if (step == 0) return translate.currentPin;
        if (step == 1) return translate.changePin;
        return translate.confirmPin;
    }
  }

  String get subheading {
    final s = widget.s;
    switch (widget.mode) {
      case PinMode.unlock:
        return translate.pinUnlockSubheading;
      case PinMode.deletePin:
        return translate.pinDeleteSubheading;
      case PinMode.setPin:
        return step == 0 ? translate.pinSetEnter : translate.pinSetReenter;
      case PinMode.changePin:
        if (step == 0) return translate.pinCurrentEnter;
        if (step == 1) return translate.pinNewEnter;
        return translate.pinNewReenter;
    }
  }

  Future<void> _tapDigit(String d) async {
    if (busy || entered.length >= targetLength) return;
    setState(() {
      entered += d;
      error = false;
    });
    if (entered.length == targetLength) {
      await _autoAccept();
    }
  }

  void _backspace() {
    if (busy || entered.isEmpty) return;
    setState(() {
      entered = entered.substring(0, entered.length - 1);
      error = false;
    });
  }

  void _clear() {
    if (busy || entered.isEmpty) return;
    setState(() {
      entered = '';
      error = false;
    });
  }

  Future<void> _autoAccept() async {
    final s = widget.s;
    final code = entered;
    setState(() => busy = true);

    if (widget.mode == PinMode.unlock) {
      final ok = await s.verifyPin(code);
      if (mounted) {
        setState(() {
          busy = false;
          if (!ok) {
            error = true;
            entered = '';
          }
        });
        if (!ok) notice(context, translate.invalidPin);
      }
      return;
    }

    if (widget.mode == PinMode.deletePin) {
      final ok = await s.verifyPin(code);
      if (ok) {
        await s.deletePin();
        if (mounted) Navigator.pop(context);
      } else if (mounted) {
        setState(() {
          busy = false;
          error = true;
          entered = '';
        });
        notice(context, translate.invalidPin);
      }
      return;
    }

    if (widget.mode == PinMode.setPin) {
      if (step == 0) {
        if (mounted) {
          setState(() {
            firstPin = code;
            entered = '';
            step = 1;
            busy = false;
          });
        }
      } else {
        if (code == firstPin) {
          await s.setPin(code);
          if (mounted) Navigator.pop(context);
        } else if (mounted) {
          setState(() {
            entered = '';
            firstPin = '';
            step = 0;
            busy = false;
            error = true;
          });
          notice(context, translate.pinsDoNotMatch);
        }
      }
      return;
    }

    if (step == 0) {
      final ok = await s.verifyPin(code);
      if (mounted) {
        if (ok) {
          setState(() {
            entered = '';
            step = 1;
            busy = false;
          });
        } else {
          setState(() {
            entered = '';
            busy = false;
            error = true;
          });
          notice(context, translate.invalidPin);
        }
      }
    } else if (step == 1) {
      if (mounted) {
        setState(() {
          firstPin = code;
          entered = '';
          step = 2;
          busy = false;
        });
      }
    } else {
      if (code == firstPin) {
        await s.setPin(code);
        if (mounted) Navigator.pop(context);
      } else if (mounted) {
        setState(() {
          entered = '';
          firstPin = '';
          step = 1;
          busy = false;
          error = true;
        });
        notice(context, translate.pinsDoNotMatch);
      }
    }
  }

  Widget _keyButton(BuildContext context, {String? label, IconData? icon, VoidCallback? onTap}) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 62,
          alignment: Alignment.center,
          child: icon != null
              ? Icon(icon, color: colors.onSurface, size: 22)
              : Text(
                  label ?? '',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: widget.mode == PinMode.unlock ? null : AppBar(title: Text(heading)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  iconBadge(context, Icons.lock_outline_rounded, size: 28),
                  const SizedBox(height: 14),
                  Text(
                    heading,
                    style: Theme.of(
                      context,
                    ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subheading,
                    textAlign: TextAlign.center,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(targetLength, (i) {
                      final filled = i < entered.length;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        margin: const EdgeInsets.symmetric(horizontal: 7),
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: error
                              ? colors.error
                              : filled
                              ? colors.primary
                              : Colors.transparent,
                          border: Border.all(
                            color: error
                                ? colors.error
                                : filled
                                ? colors.primary
                                : colors.outline,
                            width: 2,
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 28),
                  for (final row in [
                    ['1', '2', '3'],
                    ['4', '5', '6'],
                    ['7', '8', '9'],
                  ]) ...[
                    Row(
                      children: [
                        for (var i = 0; i < 3; i++) ...[
                          if (i > 0) const SizedBox(width: 12),
                          Expanded(
                            child: _keyButton(
                              context,
                              label: row[i],
                              onTap: () => _tapDigit(row[i]),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: _keyButton(
                          context,
                          icon: Icons.clear_rounded,
                          onTap: entered.isEmpty ? null : _clear,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _keyButton(context, label: '0', onTap: () => _tapDigit('0')),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _keyButton(
                          context,
                          icon: Icons.backspace_outlined,
                          onTap: entered.isEmpty ? null : _backspace,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

