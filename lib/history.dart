import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'app_state.dart';
import 'app_theme.dart';
import 'screens.dart';
import 'strings.dart';

class HistoryWidget extends StatefulWidget {
  final AppState s;

  const HistoryWidget(this.s, {super.key});

  @override
  State<HistoryWidget> createState() => HistoryWidgetState();
}

class HistoryWidgetState extends State<HistoryWidget> {
  late Future<List<Map<String, dynamic>>> history;

  @override
  void initState() {
    super.initState();
    reload();
  }

  void reload() {
    setState(() {
      history = widget.s.history('sessions', limit: 30);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            iconBadge(context, Icons.history_rounded, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                tr(s, 'history'),
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            IconButton(onPressed: reload, icon: const Icon(Icons.refresh_rounded)),
          ],
        ),
        const SizedBox(height: 8),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: history,
          builder: (context, snap) {
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            if (snap.data!.isEmpty)
              return Card(child: ListTile(title: Text(tr(s, 'noPreviousSessions'))));
            return Column(
              children: snap.data!.map((e) {
                final active = e['ended'] == null && s.running;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      onTap: () => showSessionDetailsDialog(context, s, e),
                      leading: iconBadge(
                        context,
                        Icons.history_rounded,
                        color: active ? AppTheme.successColor : colors.outline,
                      ),
                      title: Text(
                        '${e['ip'] ?? ''} · ${e['username'] ?? tr(s, 'guest')}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(moment(s, (e['started'] as num?)?.toInt() ?? 0)),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: (active ? AppTheme.successColor : colors.outline).withValues(
                            alpha: 0.12,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          active ? tr(s, 'running') : tr(s, 'stopped'),
                          style: TextStyle(
                            fontSize: 12,
                            color: active ? AppTheme.successColor : colors.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}

void showSessionDetailsDialog(BuildContext context, AppState s, Map<String, dynamic> session) {
  final started = (session['started'] as num?)?.toInt() ?? 0;
  final ended = (session['ended'] as num?)?.toInt();
  final active = ended == null && s.running;

  showDialog(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: Text(tr(s, 'sessionDetails')),
        content: SingleChildScrollView(
          child: ListBody(
            children: [
              _historyDetailRow(s, 'logId', session['id']?.toString() ?? '—'),
              _historyDetailRow(s, 'logIp', session['ip']?.toString() ?? '—'),
              if (session['port'] != null)
                _historyDetailRow(s, 'port', session['port'].toString()),
              _historyDetailRow(s, 'logUsername', session['username'] ?? tr(s, 'guest')),
              _historyDetailRow(s, 'sessionStarted', moment(s, started)),
              _historyDetailRow(s, 'sessionEnded', active ? tr(s, 'running') : (ended != null ? moment(s, ended) : tr(s, 'stopped'))),
              _historyDetailRow(s, 'uploaded', sizeText((session['uploaded'] as num?) ?? 0)),
              _historyDetailRow(s, 'downloaded', sizeText((session['downloaded'] as num?) ?? 0)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(tr(s, 'close')),
          ),
        ],
      );
    },
  );
}

Widget _historyDetailRow(AppState s, String labelKey, String value) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr(s, labelKey),
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey),
        ),
        const SizedBox(height: 2),
        SelectableText(
          value,
          style: const TextStyle(fontSize: 14),
        ),
        const Divider(height: 12),
      ],
    ),
  );
}

class HistoryPage extends StatelessWidget {
  final AppState s;

  const HistoryPage(this.s, {super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr(s, 'history'))),
      body: pageList([
        HistoryWidget(s),
      ]),
    );
  }
}

class LogsPage extends StatefulWidget {
  final AppState s;

  const LogsPage(this.s, {super.key});

  @override
  State<LogsPage> createState() => _LogsPageState();
}

class _LogsPageState extends State<LogsPage> {
  final searchController = TextEditingController();
  late Future<List<Map<String, dynamic>>> logs;
  int offset = 0;
  String eventType = "", resultStatus = "";
  DateTimeRange? dateRange;

  int get since => dateRange?.start.millisecondsSinceEpoch ?? 0;

  int get until => dateRange == null
      ? 0
      : dateRange!.end.add(const Duration(days: 1)).millisecondsSinceEpoch - 1;

  @override
  void initState() {
    super.initState();
    reload();
  }

  void reload() {
    setState(() {
      logs = widget.s.history(
        'logs',
        limit: 50,
        offset: offset,
        search: searchController.text,
        type: eventType,
        status: resultStatus,
        from: since,
        to: until,
      );
    });
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final colors = Theme.of(context).colorScheme;
    return pageList([
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: searchController,
              decoration: InputDecoration(
                hintText: tr(s, 'search'),
                prefixIcon: const Icon(Icons.search_rounded),
              ),
              onSubmitted: (_) {
                offset = 0;
                reload();
              },
            ),
          ),
          const SizedBox(width: 6),
          IconButton.filledTonal(
            tooltip: tr(s, 'refresh'),
            onPressed: reload,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 4),
          IconButton.filledTonal(
            tooltip: tr(s, 'clear'),
            onPressed: () async {
              if (await confirm(context, tr(s, 'confirmClearLogs'), s)) {
                await s.clearLogs();
                offset = 0;
                reload();
              }
            },
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          OutlinedButton.icon(
            icon: const Icon(Icons.date_range_outlined, size: 18),
            label: Text(
              dateRange == null
                  ? tr(s, 'dateFilter')
                  : '${DateFormat('yyyy-MM-dd').format(dateRange!.start)} – ${DateFormat('yyyy-MM-dd').format(dateRange!.end)}',
            ),
            onPressed: () async {
              final selection = await showDateRangePicker(
                context: context,
                firstDate: DateTime(2020),
                lastDate: DateTime.now(),
              );
              if (selection != null) {
                setState(() => dateRange = selection);
                offset = 0;
                reload();
              }
            },
          ),
          if (dateRange != null)
            TextButton(
              onPressed: () {
                setState(() => dateRange = null);
                offset = 0;
                reload();
              },
              child: Text(tr(s, 'clear')),
            ),
          DropdownButton<String>(
            value: resultStatus,
            items: ['', 'ok', 'error', 'denied', 'info']
                .map(
                  (v) =>
                      DropdownMenuItem(value: v, child: Text(v.isEmpty ? tr(s, 'allStatuses') : tr(s, 'status_$v'))),
                )
                .toList(),
            onChanged: (v) {
              resultStatus = v ?? '';
              offset = 0;
              reload();
            },
          ),
          DropdownButton<String>(
            value: eventType,
            items: [
              '',
              '100', '101', '102', '103', '104', '105',
              '200', '201', '202', '203', '204', '205',
              '300', '301', '302', '303', '304',
            ]
                .map(
                  (v) => DropdownMenuItem(
                    value: v,
                    child: Text(v.isEmpty ? tr(s, 'allEventTypes') : formatLogType(s, v)),
                  ),
                )
                .toList(),
            onChanged: (v) {
              setState(() {
                eventType = v ?? '';
                offset = 0;
                reload();
              });
            },
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.file_download_outlined, size: 18),
            label: Text(tr(s, 'exportCsv')),
            onPressed: () async {
              try {
                final uri = await s.exportLogs(
                  'csv',
                  search: searchController.text,
                  type: eventType,
                  status: resultStatus,
                  from: since,
                  to: until,
                );
                if (context.mounted && uri.isNotEmpty) notice(context, tr(s, 'exportSaved'));
              } catch (e) {
                if (context.mounted) notice(context, e.toString());
              }
            },
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.code_rounded, size: 18),
            label: Text(tr(s, 'exportJson')),
            onPressed: () async {
              try {
                final uri = await s.exportLogs(
                  'json',
                  search: searchController.text,
                  type: eventType,
                  status: resultStatus,
                  from: since,
                  to: until,
                );
                if (context.mounted && uri.isNotEmpty) notice(context, tr(s, 'exportSaved'));
              } catch (e) {
                if (context.mounted) notice(context, e.toString());
              }
            },
          ),
        ],
      ),
      const SizedBox(height: 14),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: logs,
        builder: (context, snap) {
          if (!snap.hasData) {
            if (snap.hasError) return Text('${snap.error}');
            return const Center(child: CircularProgressIndicator());
          }
          final entries = snap.data!;
          if (entries.isEmpty) {
            return Card(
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
                      child: Icon(Icons.receipt_long_rounded, size: 32, color: colors.outline),
                    ),
                    const SizedBox(height: 10),
                    Text(tr(s, 'noLogs'), style: TextStyle(color: colors.onSurfaceVariant)),
                  ],
                ),
              ),
            );
          }
          return Column(
            children: [
              ...entries.map((e) {
                final res = (e['result'] ?? '').toString();
                final isErr = res == 'error' || res == 'denied';
                final isOk = res == 'ok';
                final badgeColor = isErr
                    ? AppTheme.errorColor
                    : isOk
                    ? AppTheme.successColor
                    : colors.primary;
                final typeCode = (e['type'] ?? '').toString();
                final translatedType = formatLogType(s, typeCode);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      onTap: () => showLogDetailsDialog(context, s, e),
                      leading: iconBadge(
                        context,
                        isErr ? Icons.error_outline_rounded : Icons.info_outline_rounded,
                        color: badgeColor,
                      ),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              translatedType,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          if (res.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: badgeColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                res.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: badgeColor,
                                ),
                              ),
                            ),
                        ],
                      ),
                      subtitle: Text(
                        [
                          '${moment(s, (e['time'] as num?)?.toInt() ?? 0)}${(e['ip'] ?? '').toString().isNotEmpty ? ' · ${e['ip']}' : ''}${(e['username'] ?? '').toString().isNotEmpty ? ' · ${e['username']}' : ''}',
                          if ((e['path'] ?? '').toString().isNotEmpty)
                            trf(s, 'filePathLine', {'path': e['path']}),
                          if ((e['message'] ?? '').toString().isNotEmpty) e['message'].toString(),
                        ].join('\n'),
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                      ),
                      isThreeLine: true,
                    ),
                  ),
                );
              }),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: offset >= 50
                        ? () {
                            offset -= 50;
                            reload();
                          }
                        : null,
                    child: Text(tr(s, 'previous')),
                  ),
                  TextButton(
                    onPressed: entries.length == 50
                        ? () {
                            offset += 50;
                            reload();
                          }
                        : null,
                    child: Text(tr(s, 'next')),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    ]);
  }
}

String formatLogType(AppState s, dynamic rawType) {
  final typeStr = rawType?.toString() ?? '';
  if (typeStr.isEmpty) return tr(s, 'event');
  final key = 'log_type_$typeStr';
  final translated = tr(s, key);
  return translated != key ? translated : typeStr;
}

void showLogDetailsDialog(BuildContext context, AppState s, Map<String, dynamic> log) {
  final typeCode = (log['type'] ?? '').toString();
  final translatedType = formatLogType(s, typeCode);
  final timeMs = (log['time'] as num?)?.toInt() ?? 0;
  final formattedTime = moment(s, timeMs);
  final res = (log['result'] ?? '').toString();

  showDialog(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: Text(tr(s, 'operationDetails')),
        content: SingleChildScrollView(
          child: ListBody(
            children: [
              if (log['id'] != null) _logDetailRow(s, 'logId', log['id'].toString()),
              _logDetailRow(s, 'logTime', formattedTime),
              _logDetailRow(s, 'logType', translatedType),
              if (typeCode.isNotEmpty) _logDetailRow(s, 'logTypeCode', typeCode),
              if (res.isNotEmpty) _logDetailRow(s, 'logResult', res.toUpperCase()),
              if ((log['ip'] ?? '').toString().isNotEmpty)
                _logDetailRow(s, 'logIp', log['ip'].toString()),
              if ((log['username'] ?? '').toString().isNotEmpty)
                _logDetailRow(s, 'logUsername', log['username'].toString()),
              if ((log['path'] ?? '').toString().isNotEmpty)
                _logDetailRow(s, 'logPath', log['path'].toString()),
              if ((log['message'] ?? '').toString().isNotEmpty)
                _logDetailRow(s, 'logMessage', log['message'].toString()),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(tr(s, 'close')),
          ),
        ],
      );
    },
  );
}

Widget _logDetailRow(AppState s, String labelKey, String value) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr(s, labelKey),
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey),
        ),
        const SizedBox(height: 2),
        SelectableText(
          value,
          style: const TextStyle(fontSize: 14),
        ),
        const Divider(height: 12),
      ],
    ),
  );
}
