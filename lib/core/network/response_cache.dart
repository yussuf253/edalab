import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// One GET response loaded from the persistent cache.
class ResponseCacheEntry {
  const ResponseCacheEntry({
    required this.body,
    required this.cachedAt,
    required this.generation,
  });

  final String body;
  final DateTime cachedAt;
  final int generation;

  bool isExpired(Duration maxAge) =>
      DateTime.now().difference(cachedAt) > maxAge;
}

/// Persistent, size-bounded cache for successful GET API responses.
///
/// Each response is one small file in the app cache directory. The file name
/// is a hash of the cache key (so auth tokens never appear in file names) and
/// the header stores the key, save time and a cache generation. Calling
/// [clear] bumps the generation: every older entry becomes unreadable at once
/// without blocking on file deletes. Old files are pruned in the background.
///
/// All errors are swallowed: a cache problem must never break a request.
class ResponseCache {
  ResponseCache._();

  static final ResponseCache instance = ResponseCache._();

  static const String _folderName = 'api_response_cache';
  static const String _generationFileName = 'generation';
  static const String _fileSuffix = '.cache';
  static const int _maxEntries = 160;
  static const int _maxEntryBytes = 1024 * 1024; // 1 MB per response
  static const int _maxTotalBytes = 12 * 1024 * 1024; // 12 MB in total
  static const int _writesPerPrune = 8;

  Directory? _directory;
  Future<void>? _initializing;
  bool _available = false;
  bool _pruning = false;
  int _generation = 0;
  int _generationBump = 0;
  int _writesSincePrune = 0;

  bool get isAvailable => _available;

  /// Opens the cache folder once. Safe to call many times.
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
      final stored = await _readGeneration(dir);
      _generation = stored + _generationBump;
      if (_generationBump > 0) {
        await _writeGeneration();
      }
      _available = true;
      unawaited(_prune());
    } catch (error) {
      if (kDebugMode) debugPrint('[ResponseCache] disabled: $error');
      _available = false;
    }
  }

  /// Reads an entry for [key]. Returns null on a miss, a stale generation or
  /// any IO error.
  Future<ResponseCacheEntry?> read(String key) async {
    final dir = _directory;
    if (!_available || dir == null) return null;
    try {
      final file = File('${dir.path}/${_fileNameForKey(key)}');
      if (!await file.exists()) return null;
      final raw = await file.readAsString();
      final newline = raw.indexOf('\n');
      if (newline <= 0) return null;
      final parsed = _parseHeader(raw.substring(0, newline));
      if (parsed == null || parsed.key != key) return null;
      if (parsed.generation != _generation) {
        unawaited(_deleteFile(file));
        return null;
      }
      return ResponseCacheEntry(
        body: raw.substring(newline + 1),
        cachedAt: DateTime.fromMillisecondsSinceEpoch(parsed.cachedAtMs),
        generation: parsed.generation,
      );
    } catch (_) {
      return null;
    }
  }

  /// Saves [body] for [key] (fire and forget from the caller's point of view).
  Future<void> write(String key, String body) async {
    final dir = _directory;
    if (!_available || dir == null) return;
    if (body.isEmpty || body.length > _maxEntryBytes) return;
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final header =
          'v1|$_generation|$nowMs|${base64Url.encode(utf8.encode(key))}';
      final file = File('${dir.path}/${_fileNameForKey(key)}');
      await file.writeAsString('$header\n$body', flush: false);
      _writesSincePrune++;
      if (_writesSincePrune >= _writesPerPrune) {
        _writesSincePrune = 0;
        unawaited(_prune());
      }
    } catch (_) {
      // Cache writes are best effort.
    }
  }

  /// Deletes the entry for [key].
  Future<void> remove(String key) async {
    final dir = _directory;
    if (!_available || dir == null) return;
    try {
      await _deleteFile(File('${dir.path}/${_fileNameForKey(key)}'));
    } catch (_) {}
  }

  /// Deletes every entry whose key matches [prefix] (same rule as
  /// `ApiClient.invalidateCache`).
  Future<void> removeByPrefix(String prefix) async {
    final dir = _directory;
    if (!_available || dir == null || prefix.isEmpty) return;
    try {
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File || !entity.path.endsWith(_fileSuffix)) continue;
        final header = await _readHeaderLine(entity);
        final parsed = header == null ? null : _parseHeader(header);
        if (parsed == null) continue;
        final key = parsed.key;
        if (_keyMatchesPrefix(key, prefix)) {
          await _deleteFile(entity);
        }
      }
    } catch (_) {}
  }

  /// Invalidates every cached entry at once by bumping the generation.
  void clear() {
    _generation++;
    _generationBump++;
    unawaited(_writeGeneration());
    unawaited(_prune());
  }

  Future<void> _writeGeneration() async {
    final dir = _directory;
    if (dir == null) return;
    try {
      final file = File('${dir.path}/$_generationFileName');
      await file.writeAsString('$_generation', flush: false);
    } catch (_) {}
  }

  Future<int> _readGeneration(Directory dir) async {
    try {
      final file = File('${dir.path}/$_generationFileName');
      if (!await file.exists()) return 0;
      return int.tryParse((await file.readAsString()).trim()) ?? 0;
    } catch (_) {
      return 0;
    }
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
        final header = await _readHeaderLine(entity);
        final parsed = header == null ? null : _parseHeader(header);
        if (parsed == null || parsed.generation != _generation) {
          await _deleteFile(entity);
          continue;
        }
        final stat = await entity.stat();
        live.add((file: entity, written: stat.modified, size: stat.size));
        totalBytes += stat.size;
      }
      live.sort((a, b) => a.written.compareTo(b.written));
      var count = live.length;
      var index = 0;
      while (index < live.length &&
          (count > _maxEntries || totalBytes > _maxTotalBytes)) {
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

  bool _keyMatchesPrefix(String key, String prefix) =>
      key.contains('|$prefix|') ||
      key.contains('|$prefix?') ||
      key.contains('|$prefix/');

  Future<void> _deleteFile(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }

  Future<String?> _readHeaderLine(File file) async {
    RandomAccessFile? raf;
    try {
      raf = await file.open();
      final length = await raf.length();
      if (length <= 0) return null;
      final readLength = length < 512 ? length : 512;
      final bytes = await raf.read(readLength);
      final text = utf8.decode(bytes, allowMalformed: true);
      final newline = text.indexOf('\n');
      if (newline < 0) return null;
      return text.substring(0, newline);
    } catch (_) {
      return null;
    } finally {
      try {
        await raf?.close();
      } catch (_) {}
    }
  }

  ({int generation, int cachedAtMs, String key})? _parseHeader(String header) {
    final parts = header.split('|');
    if (parts.length != 4 || parts[0] != 'v1') return null;
    final generation = int.tryParse(parts[1]);
    final cachedAtMs = int.tryParse(parts[2]);
    if (generation == null || cachedAtMs == null) return null;
    try {
      final key = utf8.decode(base64Url.decode(parts[3]));
      return (generation: generation, cachedAtMs: cachedAtMs, key: key);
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
