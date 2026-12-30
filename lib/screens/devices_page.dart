import 'package:flutter/material.dart';

import '../localization/app_translations.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'logs_page.dart';

class DevicesWidget extends StatefulWidget {
  final AppState s;

  const DevicesWidget(this.s, {super.key});

  @override
  State<DevicesWidget> createState() => DevicesWidgetState();
}

class DevicesWidgetState extends State<DevicesWidget> {
  final GlobalKey<HistoryWidgetState> _historyKey = GlobalKey<HistoryWidgetState>();

  void reloadHistory() {
    _historyKey.currentState?.reload();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final colors = Theme.of(context).colorScheme;
    return RefreshIndicator(
      onRefresh: () async {
        await s.refresh();
        reloadHistory();
      },
      child: pageList([
        Row(
          children: [
            iconBadge(context, Icons.devices_rounded, size: 18),
            const SizedBox(width: 10),
            Text(
              '${translate.connected} · ${s.clients.length}',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (s.clients.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHigh,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.devices_other_rounded, size: 32, color: colors.outline),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    translate.noClients,
                    style: TextStyle(color: colors.onSurfaceVariant, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ),
        ...s.clients.map(
          (d) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              child: ExpansionTile(
                shape: const Border(),
                collapsedShape: const Border(),
                leading: iconBadge(context, Icons.computer_rounded),
                title: Text(
                  '${d.ip}:${d.port}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text('${d.username} · ${moment(s, d.connectedAt)}'),
                children: [
                  ListTile(
                    title: Text('${translate.uploaded}: ${sizeText(d.uploaded)}'),
                    subtitle: Text('${translate.downloaded}: ${sizeText(d.downloaded)}'),
                  ),
                  if (d.transferFile.isNotEmpty)
                    ListTile(
                      title: Text(d.transferFile),
                      subtitle: Text('${d.transferDirection} ${sizeText(d.transferBytes)}'),
                    ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton.icon(
                        icon: const Icon(Icons.link_off_rounded),
                        label: Text(translate.disconnect),
                        onPressed: () async {
                          if (await confirm(context, translate.format('confirmDisconnect', {'ip': d.ip}), s))
                            await s.disconnect(d.id);
                        },
                      ),
                      const SizedBox(width: 12),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        HistoryWidget(s, key: _historyKey),
      ]),
    );
  }
}

class DevicesPage extends StatelessWidget {
  final AppState s;

  const DevicesPage(this.s, {super.key});

  @override
  Widget build(BuildContext context) {
    return DevicesWidget(s);
  }
}
