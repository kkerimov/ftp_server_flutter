// Data models for shared items and connected FTP clients.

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

