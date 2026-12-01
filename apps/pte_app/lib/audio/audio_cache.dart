import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import 'audio_types.dart';

/// Turns an [AudioSourceRef] into something the player can open.
abstract class AudioResolver {
  Future<ResolvedAudio> resolve(AudioSourceRef source);

  /// Downloads remote audio ahead of time (e.g. the next practice item).
  Future<void> preload(AudioSourceRef source);

  /// True if the source can play without a network connection.
  Future<bool> availableOffline(AudioSourceRef source);
}

class AudioUnavailable implements Exception {
  AudioUnavailable(this.message);
  final String message;
  @override
  String toString() => 'AudioUnavailable: $message';
}

/// Bundled assets play directly. Remote audio is downloaded completely into
/// a local cache before playback, so a network drop can't stall playback
/// half-way (important in exams), and cached audio works offline.
///
/// We use our own cache instead of just_audio's LockCachingAudioSource,
/// which is marked experimental (docs/15 §1).
class CachingAudioResolver implements AudioResolver {
  CachingAudioResolver({
    required this.directory,
    http.Client? client,
    this.maxAttempts = 3,
    this.timeout = const Duration(seconds: 30),
    this.retryDelay = const Duration(seconds: 1),
    this.maxCacheBytes = 200 * 1024 * 1024,
    this.streamWithoutCache = false,
  }) : _http = client ?? http.Client();

  /// Cache directory (path_provider's support directory in the app).
  final Future<Directory> Function() directory;
  final int maxAttempts;
  final Duration timeout;
  final Duration retryDelay;
  final int maxCacheBytes;

  /// Web has no file system: remote audio is streamed instead.
  final bool streamWithoutCache;
  final http.Client _http;
  final _inFlight = <String, Future<File>>{};

  @override
  Future<ResolvedAudio> resolve(AudioSourceRef source) async {
    if (source.isAsset) return ResolvedAudio.asset(source.assetPath);
    if (!source.isRemote) {
      throw AudioUnavailable('Unsupported audio source.');
    }
    if (streamWithoutCache) return ResolvedAudio.url(source.uri);
    return ResolvedAudio.file((await _download(source.uri)).path);
  }

  @override
  Future<void> preload(AudioSourceRef source) async {
    if (source.isRemote && !streamWithoutCache) await _download(source.uri);
  }

  @override
  Future<bool> availableOffline(AudioSourceRef source) async {
    if (source.isAsset) return true;
    if (!source.isRemote || streamWithoutCache) return false;
    return (await _fileFor(source.uri)).exists();
  }

  Future<File> _fileFor(String url) async {
    final dir = Directory('${(await directory()).path}/audio_cache');
    final ext = Uri.parse(url).path.split('.').last.toLowerCase();
    final safeExt = RegExp(r'^[a-z0-9]{1,5}$').hasMatch(ext) ? ext : 'bin';
    final name = sha256.convert(utf8.encode(url)).toString();
    return File('${dir.path}/$name.$safeExt');
  }

  /// One download per URL at a time (duplicate requests share it).
  Future<File> _download(String url) =>
      _inFlight[url] ??= _downloadOnce(url).whenComplete(() {
        // Block body: returning the removed future would make whenComplete
        // wait for itself (deadlock).
        _inFlight.remove(url);
      });

  Future<File> _downloadOnce(String url) async {
    final file = await _fileFor(url);
    if (await file.exists() && await file.length() > 0) {
      // Touch for LRU pruning.
      await file.setLastModified(DateTime.now());
      return file;
    }
    await file.parent.create(recursive: true);
    Object? last;
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        final res = await _http.get(Uri.parse(url)).timeout(timeout);
        if (res.statusCode != 200) {
          throw AudioUnavailable('HTTP ${res.statusCode}');
        }
        final bytes = res.bodyBytes;
        final expected = res.contentLength;
        if (bytes.isEmpty || (expected != null && expected != bytes.length)) {
          throw AudioUnavailable('incomplete download');
        }
        // Write to a temporary file and rename: a cut-off download never
        // leaves a partial file that would later be played.
        final tmp = File('${file.path}.part');
        await tmp.writeAsBytes(bytes, flush: true);
        await tmp.rename(file.path);
        unawaited(_prune());
        return file;
      } on Object catch (e) {
        last = e;
        if (attempt < maxAttempts) {
          await Future<void>.delayed(retryDelay * attempt);
        }
      }
    }
    throw AudioUnavailable(
      last is SocketException || last is TimeoutException
          ? 'No connection. This audio is not available offline yet.'
          : 'The audio could not be downloaded.',
    );
  }

  Future<void> _prune() async {
    try {
      final dir = Directory('${(await directory()).path}/audio_cache');
      final files = [
        for (final f in await dir.list().toList())
          if (f is File && !f.path.endsWith('.part')) f,
      ];
      final stats = {for (final f in files) f: await f.stat()};
      var total = stats.values.fold<int>(0, (a, s) => a + s.size);
      files.sort((a, b) => stats[a]!.modified.compareTo(stats[b]!.modified));
      for (final f in files) {
        if (total <= maxCacheBytes) break;
        total -= stats[f]!.size;
        await f.delete();
      }
    } on Object {
      // Pruning is best effort.
    }
  }
}
