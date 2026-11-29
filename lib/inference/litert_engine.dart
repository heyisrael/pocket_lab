import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../core/entities.dart';
import 'lab_engine.dart';
import 'model_files.dart';

/// Typed bridge to the pinned Android LiteRT-LM runtime.
class LiteRtLabEngine implements LabEngine {
  static const _channel = MethodChannel('pocket_lab/litert');
  static const _events = EventChannel('pocket_lab/litert_tokens');
  final ModelFiles files = ModelFiles();
  bool _cancelled = false;
  List<LabMessage> _history = [];
  void _platform() {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      throw UnsupportedError('Run the Android app for on-device inference.');
    }
  }

  @override
  Future<void> load(
    LabModel model,
    GenerationConfig config, {
    String? token,
    String? localPath,
    bool forceDownload = false,
    required void Function(int?) onProgress,
    required void Function(String) onStage,
  }) async {
    _platform();
    _cancelled = false;
    try {
      final path = await files.obtain(
        model,
        token: token,
        localPath: localPath,
        forceDownload: forceDownload,
        onProgress: onProgress,
        onStage: onStage,
      );
      if (_cancelled) throw StateError('Cancelled');
      onStage('Loading the model');
      await _channel.invokeMethod<void>('load', {
        'path': path,
        'backend': config.backend.name,
        'context': config.contextTokens,
      });
      if (_cancelled) {
        await close();
        throw StateError('Cancelled');
      }
      await files.commit();
      if (_cancelled) {
        await close();
        throw StateError('Cancelled');
      }
      onStage('Preparing the conversation');
    } catch (_) {
      await files.discard();
      rethrow;
    }
  }

  @override
  Future<void> prepare(
    GenerationConfig config,
    List<LabMessage> history, {
    required String systemPrompt,
  }) async {
    _history = history;
    await _channel.invokeMethod<void>('prepare', {
      'temperature': config.temperature,
      'system': systemPrompt,
      'history': _history
          .map((m) => {'text': m.text, 'user': m.isUser})
          .toList(),
    });
  }

  @override
  Stream<String> generate(String prompt) async* {
    // Listen first: Android only starts generation after onListen is registered.
    await for (final event in _events.receiveBroadcastStream({
      'prompt': prompt,
    })) {
      final data = Map<Object?, Object?>.from(event as Map);
      if (data['done'] == true) break;
      final text = data['text'] as String?;
      if (text != null) yield text;
    }
  }

  @override
  Future<EngineMetrics> metrics() async {
    final m = await _channel.invokeMapMethod<String, dynamic>('metrics');
    double? positive(String k) {
      final n = (m?[k] as num?)?.toDouble();
      return n != null && n.isFinite && n >= 0 ? n : null;
    }

    return EngineMetrics(
      outputTokens: m?['outputTokens'] as int?,
      tokensPerSecond: positive('decode'),
      prefillTokensPerSecond: positive('prefill'),
      firstTokenMs: positive('ttftMs'),
    );
  }

  @override
  Future<void> cancelLoad() async {
    _cancelled = true;
    files.cancel();
  }

  @override
  Future<void> stop() async => _channel.invokeMethod<void>('stop');
  @override
  Future<void> close() async => _channel.invokeMethod<void>('close');
}
