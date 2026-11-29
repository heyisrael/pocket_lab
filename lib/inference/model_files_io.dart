import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../core/entities.dart';

/// Owns app-private copies; successful imports survive file-picker cache cleanup.
class ModelFiles {
  ModelFiles({Future<Directory> Function()? directory})
    : _directory = directory ?? getApplicationSupportDirectory;
  final Future<Directory> Function() _directory;
  File? _candidate, _destination;
  Future<void> commit() async {
    _check();
    final candidate = _candidate, destination = _destination;
    if (candidate != null && destination != null) {
      await candidate.rename(destination.path);
    }
    _candidate = null;
    _destination = null;
  }

  Future<void> discard() async {
    final candidate = _candidate;
    _candidate = null;
    _destination = null;
    if (candidate != null && await candidate.exists()) {
      await candidate.delete();
    }
  }

  HttpClient? _client;
  bool _cancelled = false;
  Future<File> _file(String id) async {
    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(id)) {
      throw ArgumentError('Invalid model id');
    }
    final root = await _directory();
    final dir = await Directory('${root.path}/models').create(recursive: true);
    return File('${dir.path}/$id.litertlm');
  }

  Future<bool> exists(String id) async => (await _file(id)).exists();
  void cancel() {
    _cancelled = true;
    _client?.close(force: true);
  }

  void _check() {
    if (_cancelled) throw StateError('Cancelled');
  }

  Future<String> obtain(
    LabModel model, {
    String? token,
    String? localPath,
    bool forceDownload = false,
    required void Function(int?) onProgress,
    required void Function(String) onStage,
  }) async {
    _cancelled = false;
    final destination = await _file(model.id);
    if (localPath == null && !forceDownload && await destination.exists()) {
      return destination.path;
    }
    final partial = File('${destination.path}.partial');
    IOSink? sink;
    try {
      final Stream<List<int>> stream;
      final int length;
      if (localPath != null) {
        onStage('Checking the file');
        final source = File(localPath);
        if (!localPath.toLowerCase().endsWith('.litertlm') ||
            !await source.exists()) {
          throw const FormatException('Choose a .litertlm file.');
        }
        length = await source.length();
        stream = source.openRead();
      } else {
        onStage('Downloading model files');
        if (model.url == null) throw StateError('Import this model again.');
        _client = HttpClient()..connectionTimeout = const Duration(seconds: 30);
        final request = await _client!.getUrl(Uri.parse(model.url!));
        if (token != null && token.trim().isNotEmpty) {
          request.headers.set(
            HttpHeaders.authorizationHeader,
            'Bearer ${token.trim()}',
          );
        }
        final response = await request.close();
        if (response.statusCode == 401 || response.statusCode == 403) {
          throw const FormatException(
            'Accept the model terms and use a read token with model access.',
          );
        }
        if (response.statusCode != 200) {
          throw const FormatException(
            'The model download failed. Check your connection and model access.',
          );
        }
        length = response.contentLength;
        stream = response;
      }
      if (length >= 0 && length < 1024) {
        throw const FormatException('This file is not a compatible model.');
      }
      _check();
      sink = partial.openWrite();
      var received = 0;
      int? reported = -1;
      onProgress(length > 0 ? 0 : null);
      await for (final chunk in stream) {
        _check();
        sink.add(chunk);
        received += chunk.length;
        // Backpressure prevents buffering multi-GB imports in memory.
        await sink.flush();
        final current = length > 0
            ? (received * 100 ~/ length).clamp(0, 100)
            : null;
        if (current != reported) {
          reported = current;
          onProgress(current);
        }
      }
      await sink.close();
      sink = null;
      _check();
      if (received < 1024 || (length > 0 && received != length)) {
        throw const FormatException('The model file is incomplete.');
      }
      // Keep the existing verified copy until native initialization accepts this candidate.
      _destination = destination;
      _candidate = await partial.rename(
        '${destination.path}.incoming.litertlm',
      );
      onProgress(100);
      return _candidate!.path;
    } finally {
      await sink?.close();
      _client?.close(force: true);
      _client = null;
      if (await partial.exists()) await partial.delete();
    }
  }
}
