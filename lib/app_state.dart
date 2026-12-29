import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'settings.dart';
import 'strings.dart';

class FtpNative {
  static const methods = MethodChannel('ftp_server/methods');
  static const events = EventChannel('ftp_server/events');

  static Future<T?> call<T>(String method, [Map<String, Object?> args = const {}]) =>
      methods.invokeMethod<T>(method, args);
}

class ShareEntry {
  final String name, uri;
  final bool tree;

  const ShareEntry(this.name, this.uri, this.tree);

  factory ShareEntry.fromJson(Map<String, dynamic> j) =>
      ShareEntry(j['name'] as String, j['uri'] as String, j['tree'] as bool? ?? true);

  Map<String, Object> toJson() => {'name': name, 'uri': uri, 'tree': tree};
}

class ClientInfo {
  final String id, ip, username, transferFile, transferDirection;
  final int port, connectedAt, uploaded, downloaded, transferBytes, transferSize;

  ClientInfo(Map<dynamic, dynamic> m)
    : id = (m['id'] ?? '').toString(),
      ip = (m['ip'] ?? '').toString(),
      username = (m['username'] ?? '').toString(),
      transferFile = (m['transferFile'] ?? '').toString(),
      transferDirection = (m['transferDirection'] ?? '').toString(),
      port = (m['port'] as num?)?.toInt() ?? 0,
      connectedAt = (m['connectedAt'] as num?)?.toInt() ?? 0,
      uploaded = (m['uploaded'] as num?)?.toInt() ?? 0,
      downloaded = (m['downloaded'] as num?)?.toInt() ?? 0,
      transferBytes = (m['transferBytes'] as num?)?.toInt() ?? 0,
      transferSize = (m['transferSize'] as num?)?.toInt() ?? 0;
}

class AppState extends ChangeNotifier with WidgetsBindingObserver {
  static const int privacyVersion = 1;
  static const String defaultUsername = 'ftpuser';
  static const String defaultPassword = '1234';

  late SharedPreferences preferences;
  static const secure = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  StreamSubscription<dynamic>? _events;
  Timer? _ticker;
  bool ready = false, running = false, starting = false;
  bool accepted = false, setupComplete = false, locked = false, hasPin = false;
  bool ftpsStatus = false;
  int sdkInt = 0;
  bool networkGranted = false, notificationGranted = false, notificationRejected = false;
  String ip = 'Unavailable', lastError = '';
  String? selectedIp;
  List<Map<String, String>> availableIps = [];
  String activePassword = defaultPassword;
  int clientsCount = 0, totalUploaded = 0, totalDownloaded = 0;
  int sessionElapsedMs = 0, uploadRate = 0, downloadRate = 0;
  List<String> revokedNames = [];
  List<ClientInfo> clients = [];
  List<ShareEntry> shares = [];
  ShareEntry? uploadFolder;
  List<Map<String, dynamic>> extraUsers = [];
  static const permissionNames = [
    'upload',
    'download',
    'delete',
    'rename',
    'mkdir',
    'rmdir',
    'list',
    'cwd',
    'resume',
    'overwrite',
  ];

  bool get isPro => isAppActive;

  bool operationAllowed(String name) =>
      preferences.getBool('perm_$name') ??
      (name == 'upload' ||
          name == 'download' ||
          name == 'list' ||
          name == 'cwd' ||
          name == 'resume');

  bool effectiveOperationAllowed(String name) {
    if (name == 'upload' || name == 'download') return operationAllowed(name);
    if (!isPro) {
      return name == 'list' || name == 'cwd' || name == 'resume';
    }
    return operationAllowed(name);
  }

  Future<void> saveOperation(String name, bool enabled) async {
    if (!permissionNames.contains(name)) throw StateError('Unsupported FTP operation');
    await preferences.setBool('perm_$name', enabled);
    await syncWidgetConfig();
    try {
      await FtpNative.call<bool>('autoReconnect', {'enabled': autoReconnect});
      await FtpNative.call<bool>('notificationsEnabled', {'enabled': notificationsEnabled});
      await FtpNative.call<bool>('hourlyReminder', {'enabled': hourlyReminder});
    } catch (_) {}
    notifyListeners();
  }

  bool anonymousOperationAllowed(String name) =>
      preferences.getBool('anon_perm_$name') ??
      (name == 'upload' ||
          name == 'download' ||
          name == 'delete' ||
          name == 'list' ||
          name == 'cwd' ||
          name == 'resume');

  bool effectiveAnonymousOperationAllowed(String name) {
    if (name == 'upload' || name == 'download' || name == 'delete') {
      return anonymousOperationAllowed(name);
    }
    if (!isPro) return name == 'list' || name == 'cwd' || name == 'resume';
    return anonymousOperationAllowed(name);
  }

  Future<void> saveAnonymousOperation(String name, bool enabled) async {
    if (!permissionNames.contains(name)) throw StateError('Unsupported FTP operation');
    await preferences.setBool('anon_perm_$name', enabled);
    await syncWidgetConfig();
    notifyListeners();
  }

  Future<void> saveExtraUsers() async {
    await secure.write(key: 'extraFtpUsers', value: jsonEncode(extraUsers));
    await syncWidgetConfig();
    notifyListeners();
  }

  final Map<String, Map<String, dynamic>> liveTransfers = {};

  int get port => preferences.getInt('port') ?? 2121;

  int get passiveFrom => preferences.getInt('passiveFrom') ?? 30000;

  int get passiveTo => preferences.getInt('passiveTo') ?? 30100;

  int get maxClients => (preferences.getInt('maxClients') ?? 2).clamp(1, 20);

  int get retention => preferences.getInt('retention') ?? 30;

  String get username =>
      isPro ? (preferences.getString('username') ?? defaultUsername) : defaultUsername;

  bool get anonymous => preferences.getBool('anonymous') ?? false;

  bool get upload => operationAllowed('upload');

  bool get download => operationAllowed('download');


  int get maxUploadMb => preferences.getInt('maxUploadMb') ?? 0;

  int get uploadLimitKbps => preferences.getInt('uploadLimitKbps') ?? 0;

  int get downloadLimitKbps => preferences.getInt('downloadLimitKbps') ?? 0;

  String get allowCidrs => isPro ? (preferences.getString('allowCidrs') ?? '') : '';

  String get blockCidrs => preferences.getString('blockCidrs') ?? '';

  bool get autoStart => preferences.getBool('autoStart') ?? false;

  bool get autoReconnect => preferences.getBool('autoReconnect') ?? false;

  bool get includePreviousUploadFiles => preferences.getBool('includePreviousUploadFiles') ?? false;

  bool get notificationsEnabled => notificationGranted ? (preferences.getBool('notificationsEnabled') ?? true) : false;

  bool get hourlyReminder => notificationsEnabled ? (preferences.getBool('hourlyReminder') ?? true) : false;

  bool get notificationAutoPrompted => preferences.getBool('notificationAutoPrompted') ?? false;

  bool get ftps => preferences.getBool('ftps') ?? false;

  String get certificateUri => preferences.getString('pkcs12Uri') ?? '';

  String get language => preferences.getString('language') ?? 'en';

  String get themeMode => preferences.getString('theme') ?? 'system';

  String get timeFormat => preferences.getString('clock') ?? '24';

  String get dateFormat => preferences.getString('date') ?? 'yyyy-MM-dd';

  String get effectiveIp {
    if (selectedIp != null && availableIps.any((e) => e['ip'] == selectedIp)) return selectedIp!;
    if (availableIps.isNotEmpty) return availableIps.first['ip'] ?? ip;
    return ip;
  }

  void selectIp(String value) {
    selectedIp = value;
    notifyListeners();
  }

  String get address {
    final host = effectiveIp;
    return host.contains(' ') || host == 'Unavailable'
        ? ''
        : 'ftp://${host.contains(':') ? '[$host]' : host}:$port';
  }

  Future<void> initialize() async {
    WidgetsBinding.instance.addObserver(this);
    preferences = await SharedPreferences.getInstance();
    accepted = (preferences.getInt('privacyVersion') ?? 0) >= privacyVersion;
    setupComplete = preferences.getBool('setupComplete') ?? false;
    notificationRejected = preferences.getBool('notificationRejected') ?? false;
    try {
      extraUsers = (jsonDecode(await secure.read(key: 'extraFtpUsers') ?? '[]') as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    } catch (_) {
      extraUsers = [];
    }
    var savedPass = await secure.read(key: 'ftpPassword') ?? '';
    if (isPro && savedPass.isEmpty) {
      const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789';
      final rng = Random.secure();
      savedPass = List.generate(6, (_) => chars[rng.nextInt(chars.length)]).join();
      await secure.write(key: 'ftpPassword', value: savedPass);
    }
    activePassword = isPro ? savedPass : defaultPassword;
    hasPin = (await secure.read(key: 'pinDigest')) != null;
    locked = hasPin;
    final raw = preferences.getString('shares') ?? '[]';
    try {
      shares = (jsonDecode(raw) as List)
          .map((e) => ShareEntry.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      shares = [];
    }
    try {
      final item = jsonDecode(preferences.getString('uploadFolder') ?? 'null');
      uploadFolder = item == null
          ? null
          : ShareEntry.fromJson(Map<String, dynamic>.from(item as Map));
    } catch (_) {
      uploadFolder = null;
    }
    _events = FtpNative.events.receiveBroadcastStream().listen(
      _onEvent,
      onError: (Object e) {
        lastError = e.toString();
        notifyListeners();
      },
    );
    await permissions();
    await refresh();
    await checkPersistedAccess();
    await syncWidgetConfig();
    ready = true;
    notifyListeners();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (running) refresh();
    });
  }

  void _onEvent(dynamic raw) {
    if (raw is! Map) return;
    final type = raw['type'];
    if (type == 'snapshot') {
      running = raw['running'] == true;
      starting = false;
      ip = (raw['ip'] ?? 'Unavailable').toString();
      final parsedIps = (raw['ips'] as List? ?? [])
          .whereType<Map>()
          .map(
            (e) => {
              'label': (e['label'] ?? '').toString(),
              'ip': (e['ip'] ?? '').toString(),
              'interface': (e['interface'] ?? '').toString(),
            },
          )
          .where((e) => e['ip']!.isNotEmpty)
          .toList();
      if (parsedIps.isNotEmpty || ip == 'Unavailable') {
        availableIps = parsedIps;
      }
      if (selectedIp != null && !availableIps.any((e) => e['ip'] == selectedIp)) {
        selectedIp = availableIps.isNotEmpty ? availableIps.first['ip'] : null;
      }
      ftpsStatus = raw['ftps'] == true;
      clients = (raw['clients'] as List? ?? []).whereType<Map>().map(ClientInfo.new).toList();
      clientsCount = clients.length;
      totalUploaded = (raw['totalUploaded'] as num?)?.toInt() ?? 0;
      totalDownloaded = (raw['totalDownloaded'] as num?)?.toInt() ?? 0;
      sessionElapsedMs = (raw['sessionElapsedMs'] as num?)?.toInt() ?? 0;
      uploadRate = (raw['averageUploadSpeed'] as num?)?.toInt() ?? 0;
      downloadRate = (raw['averageDownloadSpeed'] as num?)?.toInt() ?? 0;
      if (!running) liveTransfers.clear();
    } else if (type == 'error') {
      lastError = (raw['message'] ?? tr(this, 'serverError')).toString();
      starting = false;
      running = false;
    } else if (type == 'transfer') {
      final id = raw['id']?.toString() ?? '';
      if ((raw['filename'] ?? '').toString().isEmpty) {
        liveTransfers.remove(id);
      } else {
        liveTransfers[id] = Map<String, dynamic>.from(raw);
      }
    } else if (type == 'sharesRemoved') {
      final removed = (raw['uris'] as List? ?? []).map((e) => e.toString()).toSet();
      if (removed.isNotEmpty) {
        final before = shares.length;
        shares.removeWhere((e) => removed.contains(e.uri));
        if (shares.length != before) {
          preferences.setString('shares', jsonEncode(shares.map((e) => e.toJson()).toList()));
          syncWidgetConfig();
        }
      }
    }
    notifyListeners();
  }

  Future<void> refresh() async {
    try {
      final s = await FtpNative.call<Map>('snapshot');
      if (s != null) _onEvent({...s, 'type': 'snapshot'});
    } catch (e) {
      lastError = e.toString();
      notifyListeners();
    }
  }

  Future<void> saveInt(String key, int value) async {
    await preferences.setInt(key, value);
    await syncWidgetConfig();
    notifyListeners();
  }

  Future<void> saveBool(String key, bool value) async {
    await preferences.setBool(key, value);
    await syncWidgetConfig();
    notifyListeners();
  }

  Future<void> saveString(String key, String value) async {
    await preferences.setString(key, value);
    await syncWidgetConfig();
    notifyListeners();
  }

  Future<void> acceptPrivacy() async {
    await preferences.setInt('privacyVersion', privacyVersion);
    accepted = true;
    notifyListeners();
  }

  Future<void> finishSetup() async {
    await preferences.setBool('setupComplete', true);
    setupComplete = true;
    await syncWidgetConfig();
    notifyListeners();
  }

  Future<void> setPassword(String value) async {
    await secure.write(key: 'ftpPassword', value: value);
    activePassword = value;
    await syncWidgetConfig();
    notifyListeners();
  }

  Future<bool> get hasPassword async =>
      !isPro || (await secure.read(key: 'ftpPassword') ?? '').isNotEmpty;

  Future<void> setCertPassword(String value) async {
    await secure.write(key: 'certificatePassword', value: value);
    await syncWidgetConfig();
  }

  Future<void> addShares(bool folder) async {
    final results = await FtpNative.call<List<dynamic>>(folder ? 'pickTree' : 'pickFiles');
    if (results == null) return;
    for (final raw in results) {
      final item = ShareEntry.fromJson(Map<String, dynamic>.from(raw as Map));
      if (shares.any((e) => e.uri == item.uri)) continue;
      final rawSegment =
          item.name.split(RegExp(r'[/\\]')).where((e) => e.trim().isNotEmpty).lastOrNull ??
          item.name;
      final clean = rawSegment.replaceFirst(RegExp(r'^\.+'), '').trim();
      final base = clean.isEmpty
          ? 'Shared'
          : clean.toLowerCase() == 'uploads'
          ? 'Shared Uploads'
          : clean;
      var alias = base;
      var i = 2;
      while (shares.any((e) => e.name.toLowerCase() == alias.toLowerCase())) {
        alias = '$base ($i)';
        i++;
      }
      shares.add(ShareEntry(alias, item.uri, item.tree));
    }
    await preferences.setString('shares', jsonEncode(shares.map((e) => e.toJson()).toList()));
    await _syncShares();
    await syncWidgetConfig();
    notifyListeners();
  }

  Future<void> _syncShares() async {
    if (running) {
      await FtpNative.call<bool>('updateShares', {
        'shares': jsonEncode(shares.map((e) => e.toJson()).toList()),
      });
    }
  }

  Future<void> removeShare(String uri) async {
    shares.removeWhere((e) => e.uri == uri);
    await preferences.setString('shares', jsonEncode(shares.map((e) => e.toJson()).toList()));
    await _syncShares();
    await syncWidgetConfig();
    notifyListeners();
  }

  Future<void> removeShares(Set<String> uris) async {
    if (uris.isEmpty) return;
    shares.removeWhere((e) => uris.contains(e.uri));
    await preferences.setString('shares', jsonEncode(shares.map((e) => e.toJson()).toList()));
    await _syncShares();
    await syncWidgetConfig();
    notifyListeners();
  }

  /// This is a separate writable SAF destination, always shown as /Uploads.
  /// The picker returns a persistently-granted tree URI; it is NOT added to shares.
  Future<void> chooseUploadFolder() async {
    final results = await FtpNative.call<List<dynamic>>('pickTree');
    if (results == null || results.isEmpty) return;
    final item = ShareEntry.fromJson(Map<String, dynamic>.from(results.first as Map));
    if (!item.tree) throw StateError(tr(this, 'chooseFolderNotFile'));
    uploadFolder = ShareEntry(item.name, item.uri, true);
    await preferences.setString('uploadFolder', jsonEncode(uploadFolder!.toJson()));
    if (running)
      await FtpNative.call<bool>('updateUploadFolder', {
        'folder': jsonEncode(uploadFolder!.toJson()),
      });
    await syncWidgetConfig();
    notifyListeners();
  }

  Future<void> clearUploadFolder() async {
    uploadFolder = null;
    await preferences.remove('uploadFolder');
    if (running) await FtpNative.call<bool>('updateUploadFolder', {'folder': ''});
    await syncWidgetConfig();
    notifyListeners();
  }

  Future<void> openUploadFolder() async {
    if (uploadFolder == null) throw StateError(tr(this, 'selectUploadFolderFirst'));
    await FtpNative.call<bool>('openUploadFolder', {'uri': uploadFolder!.uri});
  }

  Future<bool> checkPersistedAccess() async {
    try {
      final uris = [...shares.map((e) => e.uri), if (uploadFolder != null) uploadFolder!.uri];
      if (uris.isEmpty) return true;
      final result = await FtpNative.call<List<dynamic>>('checkGrants', {
        'uris': uris,
        'shareItems': shares.map((e) => {'uri': e.uri, 'tree': e.tree}).toList(),
        'uploadUri': uploadFolder?.uri ?? '',
      });
      final invalid = (result ?? []).map((e) => e.toString()).toSet();
      final missingShareUris = shares
          .where((e) => invalid.contains(e.uri))
          .map((e) => e.uri)
          .toSet();
      if (missingShareUris.isNotEmpty) {
        shares.removeWhere((e) => missingShareUris.contains(e.uri));
        await preferences.setString('shares', jsonEncode(shares.map((e) => e.toJson()).toList()));
        if (running) {
          try {
            await FtpNative.call<bool>('updateShares', {
              'shares': jsonEncode(shares.map((e) => e.toJson()).toList()),
            });
          } catch (_) {}
        }
        await syncWidgetConfig();
      }
      final uploadInvalid = uploadFolder != null && invalid.contains(uploadFolder!.uri);
      revokedNames = [
        if (uploadInvalid) 'Uploads',
      ];
      if (uploadInvalid) {
        lastError = trf(this, 'storageAccessRevokedError', {'names': revokedNames.join(', ')});
        notifyListeners();
        return false;
      }
      if (missingShareUris.isNotEmpty) notifyListeners();
      return true;
    } catch (e) {
      lastError = trf(this, 'storageAccessCheckFailed', {'error': e});
      notifyListeners();
      return false;
    }
  }

  Future<void> pickCertificate() async {
    final items = await FtpNative.call<List<dynamic>>('pickCertificate');
    if (items != null && items.isNotEmpty) {
      await saveString('pkcs12Uri', (items.first as Map)['uri'] as String);
    }
  }

  Future<void> clearCertificate() async {
    await preferences.remove('pkcs12Uri');
    await secure.delete(key: 'certificatePassword');
    await syncWidgetConfig();
    notifyListeners();
  }

  Future<Map<String, bool>> permissions() async {
    final m = await FtpNative.call<Map>('permissionStatus');
    sdkInt = (m?['sdkInt'] as num?)?.toInt() ?? 0;
    networkGranted = m?['network'] == true;
    notificationGranted = m?['notifications'] == true;
    if (notificationGranted && notificationRejected) {
      notificationRejected = false;
      await preferences.setBool('notificationRejected', false);
    }
    notifyListeners();
    return {'network': networkGranted, 'notifications': notificationGranted};
  }

  Future<bool> requestPermission(String type) async {
    final ok =
        await FtpNative.call<bool>(
          type == 'network' ? 'networkPermission' : 'notificationPermission',
        ) ??
        false;
    if (type == 'notification') {
      notificationRejected = !ok;
      await preferences.setBool('notificationRejected', !ok);
    }
    await permissions();
    return ok;
  }

  Future<void> markNotificationAutoPrompted() async {
    await preferences.setBool('notificationAutoPrompted', true);
  }

  Future<Map<String, dynamic>> _buildServerConfig(String password) async => {
    'port': port,
    'passiveFrom': passiveFrom,
    'passiveTo': passiveTo,
    'maxClients': maxClients,
    'maxTransfers': maxClients.clamp(2, 10),
    'username': username,
    'password': password,
    'anonymous': anonymous,
    'upload': upload,
    'download': download,
    'shares': shares.map((e) => e.toJson()).toList(),
    'uploadFolder': uploadFolder?.toJson(),
    'includePreviousUploadFiles': includePreviousUploadFiles,
    'overwrite': effectiveOperationAllowed('overwrite') ? 'overwrite' : 'reject',
    'maxUploadBytes': maxUploadMb * 1024 * 1024,
    'uploadBytesPerSecond': uploadLimitKbps * 1024,
    'downloadBytesPerSecond': downloadLimitKbps * 1024,
    'allowedCidrs': allowCidrs,
    'blockedCidrs': blockCidrs,
    'permissions': {for (final name in permissionNames) name: effectiveOperationAllowed(name)},
    'anonymousPermissions': {
      for (final name in permissionNames) name: effectiveAnonymousOperationAllowed(name),
    },
    'users': isPro ? extraUsers : <Map<String, dynamic>>[],
    'ftps': ftps,
    'pkcs12Uri': certificateUri,
    'pkcs12Password': await secure.read(key: 'certificatePassword') ?? '',
  };

  Future<void> syncWidgetConfig() async {
    try {
      String? configJson;
      if (isPro && setupComplete && uploadFolder != null) {
        final password = await secure.read(key: 'ftpPassword') ?? '';
        if (anonymous || password.isNotEmpty) {
          configJson = jsonEncode(await _buildServerConfig(password));
        }
      }
      await FtpNative.call<bool>('syncWidgetConfig', {
        'isPro': isPro,
        'setupComplete': setupComplete,
        'hasUploadFolder': uploadFolder != null,
        'port': port,
        'ftps': ftps,
        'config': configJson,
      });
    } catch (_) {
      // Widget sync is best-effort and should never block app flows.
    }
  }

  Future<void> start() async {
    if (running || starting) return;
    await refresh();
    if (availableIps.isEmpty) {
      throw StateError(tr(this, 'wifiRequired'));
    }
    if (port < 1024 || port > 65535) throw StateError(tr(this, 'portRangeError'));
    if (shares.isEmpty && uploadFolder == null)
      throw StateError(tr(this, 'chooseSharesOrUploadFolder'));
    if (upload && uploadFolder == null)
      throw StateError(tr(this, 'selectUploadFolderBeforeUploads'));
    if (!await checkPersistedAccess()) throw StateError(tr(this, 'regrantFolderAccess'));
    final password = isPro ? (await secure.read(key: 'ftpPassword') ?? '') : defaultPassword;
    activePassword = password;
    if (!anonymous && password.isEmpty) throw StateError(tr(this, 'setPasswordError'));
    final perm = await permissions();
    if (perm['network'] != true) throw StateError(tr(this, 'localNetworkRequired'));
    starting = true;
    lastError = '';
    notifyListeners();
    try {
      final c = await _buildServerConfig(password);
      await FtpNative.call<bool>('startServer', {'config': jsonEncode(c)});
      // The service can fail asynchronously after Android accepts the Intent.
      for (var i = 0; i < 8; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
        await refresh();
        if (running || lastError.isNotEmpty) break;
      }
      if (!running)
        throw StateError(
          lastError.isNotEmpty
              ? lastError
              : tr(this, 'ftpServiceNotStarted'),
        );
    } catch (e) {
      starting = false;
      lastError = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  Future<void> stop() async {
    await FtpNative.call<bool>('stopServer');
    await refresh();
    Future<void>.delayed(const Duration(milliseconds: 250), refresh);
  }

  Future<void> disconnect(String id) async {
    await FtpNative.call<bool>('disconnect', {'id': id});
  }

  Future<void> cancel(String id) async {
    await FtpNative.call<bool>('cancelTransfer', {'id': id});
  }

  Future<List<Map<String, dynamic>>> history(
    String table, {
    int limit = 50,
    int offset = 0,
    String search = '',
    String type = '',
    String status = '',
    int from = 0,
    int to = 0,
  }) async {
    final raw = await FtpNative.call<String>('history', {
      'table': table,
      'limit': limit,
      'offset': offset,
      'search': search,
      'type': type,
      'status': status,
      'from': from,
      'to': to,
    });
    return ((jsonDecode(raw ?? '[]')) as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<void> clearLogs() async {
    await FtpNative.call<bool>('clearLogs');
  }

  void profileLoaded() {
    syncWidgetConfig();
    notifyListeners();
  }

  String scheduleTime(String op) => preferences.getString('schedule_${op}_time') ?? '09:00';

  bool scheduleEnabled(String op) => preferences.getBool('schedule_${op}_enabled') ?? false;

  Future<String?> _tryBuildConfigJson() async {
    try {
      if (uploadFolder == null && shares.isEmpty) return null;
      if (upload && uploadFolder == null) return null;
      final password = isPro ? (await secure.read(key: 'ftpPassword') ?? '') : defaultPassword;
      if (!anonymous && password.isEmpty) return null;
      return jsonEncode(await _buildServerConfig(password));
    } catch (_) {
      return null;
    }
  }

  Future<void> setDailySchedule(String op, int hour, int minute, bool enabled) async {
    final configJson = (enabled && op == 'start') ? await _tryBuildConfigJson() : null;
    await FtpNative.call<bool>('scheduleServer', {
      'operation': op,
      'hour': hour,
      'minute': minute,
      'enabled': enabled,
      if (configJson != null) 'config': configJson,
    });
    await preferences.setBool('schedule_${op}_enabled', enabled);
    await preferences.setString(
      'schedule_${op}_time',
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}',
    );
    notifyListeners();
  }

  Future<void> setBootStart(bool enabled) async {
    final configJson = enabled ? await _tryBuildConfigJson() : null;
    await FtpNative.call<bool>('bootStart', {
      'enabled': enabled,
      if (configJson != null) 'config': configJson,
    });
    await saveBool('autoStart', enabled);
  }

  Future<void> setAutoReconnect(bool enabled) async {
    await FtpNative.call<bool>('autoReconnect', {'enabled': enabled});
    await saveBool('autoReconnect', enabled);
  }

  Future<bool> setNotificationsEnabled(bool enabled) async {
    if (enabled && !notificationGranted) {
      final ok = await requestPermission('notification');
      if (!ok) {
        await saveBool('notificationsEnabled', false);
        await FtpNative.call<bool>('notificationsEnabled', {'enabled': false});
        return false;
      }
    }
    await saveBool('notificationsEnabled', enabled);
    await FtpNative.call<bool>('notificationsEnabled', {'enabled': enabled});
    await FtpNative.call<bool>('hourlyReminder', {'enabled': hourlyReminder});
    return true;
  }

  Future<void> setHourlyReminder(bool enabled) async {
    final effective = notificationsEnabled ? enabled : false;
    await FtpNative.call<bool>('hourlyReminder', {'enabled': effective});
    await saveBool('hourlyReminder', effective);
  }

  Future<void> setRetention(int days) async {
    await saveInt('retention', days);
    await FtpNative.call<bool>('retention', {'days': days});
  }

  // No payment verification is wired in. Do not grant Pro from a local preference.
  Future<bool> checkUserActivation() async => true;

  int get pinLength => preferences.getInt('pinLength') ?? 4;

  Future<void> setPin(String pin) async {
    final salt = List<int>.generate(16, (_) => Random.secure().nextInt(256));
    final derive = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: 210000, bits: 256);
    final key = await derive.deriveKey(secretKey: SecretKey(utf8.encode(pin)), nonce: salt);
    final digest = await key.extractBytes();
    await secure.write(key: 'pinDigest', value: '${base64Encode(salt)}:${base64Encode(digest)}');
    await preferences.setInt('pinLength', pin.length);
    hasPin = true;
    locked = false;
    notifyListeners();
  }

  Future<bool> verifyPin(String pin) async {
    final record = await secure.read(key: 'pinDigest');
    if (record == null) return false;
    final parts = record.split(':');
    if (parts.length != 2) return false;
    final salt = base64Decode(parts[0]), expected = base64Decode(parts[1]);
    final derive = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: 210000, bits: 256);
    final key = await derive.deriveKey(secretKey: SecretKey(utf8.encode(pin)), nonce: salt);
    final actual = await key.extractBytes();
    var diff = expected.length ^ actual.length;
    for (var i = 0; i < min(expected.length, actual.length); i++) {
      diff |= expected[i] ^ actual[i];
    }
    if (diff == 0) {
      locked = false;
      notifyListeners();
      return true;
    }
    return false;
  }

  Future<void> deletePin() async {
    await secure.delete(key: 'pinDigest');
    await preferences.remove('pinLength');
    hasPin = false;
    locked = false;
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Lock the UI when leaving the app; do not stop the native FTP service.
    if (state == AppLifecycleState.resumed) {
      refresh();
      permissions();
      checkPersistedAccess();
      syncWidgetConfig();
    }
    if (hasPin && (state == AppLifecycleState.paused || state == AppLifecycleState.hidden)) {
      locked = true;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _events?.cancel();
    super.dispose();
  }
}
