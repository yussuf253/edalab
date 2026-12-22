import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// One saved GET answer.
class CachedResponse {
  final String endpoint;
  final String body;
  final DateTime savedAt;

  const CachedResponse({
    required this.endpoint,
    required this.body,
    required this.savedAt,
  });
}

/// Keeps the last good answer for each GET endpoint so screens can show data
/// at once, then refresh in the background.
///
/// Two layers: a fast map in memory, and a small folder on disk so the app
/// also opens fast after a restart. Disk use is bounded (entries, single
/// entry size, total size). Every file error is swallowed: a store problem
/// never breaks a request.
class ResponseStore {
  ResponseStore._();

  static final ResponseStore instance = ResponseStore._();

  static const String _folderName = 'response_store';
  static const String _headerVersion = 'v1';
  static const String _fileSuffix = '.json';
  static const int _maxMemoryEntries = 200;
  static const int _maxDiskEntries = 200;
  static const int _maxEntryBytes = 1024 * 1024; // 1 MB per answer
  static const int _maxTotalBytes = 16 * 1024 * 1024; // 16 MB on disk
  static const int _writesPerPrune = 10;

  final Map<String, CachedResponse> _memory = {};
  Directory? _directory;
  Future<void>? _initializing;
  Future<void> _exclusive = Future<void>.value();
  bool _available = false;
  bool _pruning = false;
  int _writesSincePrune = 0;

  Future<void> ensureInitialized() {
    final existing = _initializing;
    if (existing != null) return existing;
    final future = _initialize();
    _initializing = future;
    return future;
  }

  Future<void> _initialize() async {
    if (kIsWeb) return;
    try {
      final base = await getApplicationCacheDirectory();
      final dir = Directory('${base.path}/$_folderName');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      _directory = dir;
      _available = true;
      unawaited(_prune());
    } catch (error) {
      if (kDebugMode) debugPrint('[ResponseStore] disk off: $error');
      _available = false;
    }
  }

  /// Returns the saved answer for [key], or null when there is none.
  Future<CachedResponse?> read(String key, {required String endpoint}) async {
    final inMemory = _memory[key];
    if (inMemory != null) return inMemory;

    await _waitForDiskChange();
    await ensureInitialized();
    final dir = _directory;
    if (!_available || dir == null) return null;
    try {
      final file = File('${dir.path}/${_fileNameForKey(key)}');
      if (!await file.exists()) return null;
      final raw = await file.readAsString();
      final newline = raw.indexOf('\n');
      if (newline <= 0) return null;
      final parsed = _parseHeader(raw.substring(0, newline));
      if (parsed == null || parsed.endpoint != endpoint) return null;
      final entry = CachedResponse(
        endpoint: endpoint,
        body: raw.substring(newline + 1),
        savedAt: DateTime.fromMillisecondsSinceEpoch(parsed.savedAtMs),
      );
      _rememberInMemory(key, entry);
      return entry;
    } catch (_) {
      return null;
    }
  }

  /// Saves [body] as the last good answer for [key].
  Future<void> write(
    String key, {
    required String endpoint,
    required String body,
  }) async {
    if (body.isEmpty) return;
    final entry = CachedResponse(
      endpoint: endpoint,
      body: body,
      savedAt: DateTime.now(),
    );
    _rememberInMemory(key, entry);

    await ensureInitialized();
    final dir = _directory;
    if (!_available || dir == null) return;
    if (body.length > _maxEntryBytes) return;
    try {
      final header =
          '$_headerVersion|${entry.savedAt.millisecondsSinceEpoch}|'
          '${base64Url.encode(utf8.encode(endpoint))}';
      final file = File('${dir.path}/${_fileNameForKey(key)}');
      await file.writeAsString('$header\n$body', flush: false);
      _writesSincePrune++;
      if (_writesSincePrune >= _writesPerPrune) {
        _writesSincePrune = 0;
        unawaited(_prune());
      }
    } catch (_) {
      // Saving is best effort.
    }
  }

  /// Removes every saved answer whose endpoint matches [test].
  void removeWhere(bool Function(String endpoint) test) {
    _memory.removeWhere((_, entry) => test(entry.endpoint));
    final previous = _exclusive;
    _exclusive = previous.then((_) => _removeFromDisk(test));
  }

  /// Removes all saved answers.
  void clear() {
    _memory.clear();
    final previous = _exclusive;
    _exclusive = previous.then((_) => _clearDisk());
  }

  Future<void> _waitForDiskChange() async {
    try {
      await _exclusive;
    } catch (_) {
      // A failed cleanup must not block reads.
    }
  }

  void _rememberInMemory(String key, CachedResponse entry) {
    _memory.remove(key);
    _memory[key] = entry;
    while (_memory.length > _maxMemoryEntries) {
      _memory.remove(_memory.keys.first);
    }
  }

  Future<void> _removeFromDisk(bool Function(String endpoint) test) async {
    final dir = _directory;
    if (!_available || dir == null) return;
    try {
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File || !entity.path.endsWith(_fileSuffix)) continue;
        try {
          final raf = await entity.open();
          String header;
          try {
            final bytes = await raf.read(512);
            header = utf8.decode(bytes, allowMalformed: true);
          } finally {
            await raf.close();
          }
          final newline = header.indexOf('\n');
          final firstLine = newline >= 0 ? header.substring(0, newline) : header;
          final parsed = _parseHeader(firstLine);
          if (parsed != null && test(parsed.endpoint)) {
            await entity.delete();
          }
        } catch (_) {
          // Skip a file we cannot read.
        }
      }
    } catch (_) {}
  }

  Future<void> _clearDisk() async {
    final dir = _directory;
    if (!_available || dir == null) return;
    try {
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File || !entity.path.endsWith(_fileSuffix)) continue;
        await _deleteFile(entity);
      }
    } catch (_) {}
  }

  Future<void> _prune() async {
    final dir = _directory;
    if (!_available || dir == null || _pruning) return;
    _pruning = true;
    try {
      final live = <({File file, DateTime written, int size})>[];
      var totalBytes = 0;
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File || !entity.path.endsWith(_fileSuffix)) continue;
        final stat = await entity.stat();
        live.add((file: entity, written: stat.modified, size: stat.size));
        totalBytes += stat.size;
      }
      live.sort((a, b) => a.written.compareTo(b.written));
      var count = live.length;
      var index = 0;
      while (index < live.length &&
          (count > _maxDiskEntries || totalBytes > _maxTotalBytes)) {
        final entry = live[index++];
        await _deleteFile(entry.file);
        count--;
        totalBytes -= entry.size;
      }
    } catch (_) {
      // Pruning is best effort.
    } finally {
      _pruning = false;
    }
  }

  Future<void> _deleteFile(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  ({int savedAtMs, String endpoint})? _parseHeader(String header) {
    final parts = header.split('|');
    if (parts.length != 3 || parts[0] != _headerVersion) return null;
    final savedAtMs = int.tryParse(parts[1]);
    if (savedAtMs == null) return null;
    try {
      final endpoint = utf8.decode(base64Url.decode(parts[2]));
      return (savedAtMs: savedAtMs, endpoint: endpoint);
    } catch (_) {
      return null;
    }
  }

  String _fileNameForKey(String key) {
    final bytes = utf8.encode(key);
    var hash1 = 0x811c9dc5;
    var hash2 = 0x9e3779b9;
    for (final byte in bytes) {
      hash1 = ((hash1 ^ byte) * 0x01000193) & 0xFFFFFFFF;
      hash2 = ((hash2 + byte) * 0x85EBCA6B) & 0xFFFFFFFF;
    }
    final part1 = hash1.toRadixString(16).padLeft(8, '0');
    final part2 = hash2.toRadixString(16).padLeft(8, '0');
    return '$part1$part2$_fileSuffix';
  }
}
