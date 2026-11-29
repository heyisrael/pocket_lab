import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../inference/lab_engine.dart';
import 'entities.dart';

enum ModelState { unloaded, loading, ready, failed }

class LabController extends ChangeNotifier {
  LabController(this.engine);
  final LabEngine engine;
  ModelState modelState = ModelState.unloaded;
  final List<LabModel> models = [...labModels];
  final Set<String> installed = {};
  LabModel selectedModel = labModels[1];
  GenerationConfig config = const GenerationConfig();
  ThemeMode themeMode = ThemeMode.system;
  LabTask get task => currentSession?.task ?? LabTask.chat;
  List<LabMessage> get messages => currentSession?.messages ?? [];
  String get language => currentSession?.language ?? 'French';
  final List<Conversation> sessions = [];
  Conversation? currentSession;
  final List<RunResult> runs = [];
  final List<RunResult?> benchmarkResults = List.filled(3, null);
  final List<String> benchmarkStates = List.filled(3, 'Not run');
  int page = 0, benchmarkStep = 0;
  int? progress = 0;
  String loadFirstStep = '';
  String loadStage = '', loadName = '', deviceLabel = 'My device';
  bool busy = false,
      benchmarking = false,
      stopping = false,
      inChat = false,
      cancellingLoad = false;
  bool restored = false;
  String? error, notice;
  bool get ready => modelState == ModelState.ready;
  bool get locked => busy || benchmarking || modelState == ModelState.loading;
  bool _stopRequested = false, _disposed = false;
  SharedPreferences? _prefs;
  Future<void> _saveQueue = Future.value();
  void _emit() {
    if (!_disposed) notifyListeners();
  }

  void inform(String message) {
    notice = message;
    _emit();
  }

  String? takeNotice() {
    final v = notice;
    notice = null;
    return v;
  }

  bool allowChange() {
    if (locked) {
      inform('Finish or stop the current operation first.');
      return false;
    }
    return true;
  }

  Future<void> restore() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final raw = _prefs!.getString('pocketLab.v3');
      if (raw != null) {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        if (j['config'] != null) {
          config = GenerationConfig.fromJson(j['config']);
        }
        themeMode = ThemeMode.values.byName(j['theme'] ?? 'system');
        for (final m in (j['customModels'] as List? ?? [])) {
          try {
            models.add(LabModel.fromJson(m));
          } catch (_) {}
        }
        selectedModel =
            models.where((m) => m.id == j['selectedModel']).firstOrNull ??
            labModels[1];
        installed.addAll((j['installed'] as List? ?? []).cast<String>());
        for (final s in (j['sessions'] as List? ?? [])) {
          try {
            sessions.add(Conversation.fromJson(s));
          } catch (_) {}
        }
        for (final r in (j['runs'] as List? ?? [])) {
          try {
            runs.add(RunResult.fromJson(r));
          } catch (_) {}
        }
      }
    } catch (_) {
      error = 'Saved settings could not be restored.';
    }
    restored = true;
    _emit();
  }

  Future<void> _save() {
    final data = jsonEncode({
      'theme': themeMode.name,
      'config': config.toJson(),
      'selectedModel': selectedModel.id,
      'installed': installed.toList(),
      'customModels': models
          .where((m) => m.url == null)
          .map((m) => m.toJson())
          .toList(),
      'sessions': sessions.map((s) => s.toJson()).toList(),
      'runs': runs.take(100).map((r) => r.toJson()).toList(),
    });
    _saveQueue = _saveQueue.then((_) async {
      try {
        await _prefs?.setString('pocketLab.v3', data);
      } catch (_) {
        inform('Could not save on this device.');
      }
    });
    return _saveQueue;
  }

  void toggleTheme(Brightness current) {
    themeMode = current == Brightness.dark ? ThemeMode.light : ThemeMode.dark;
    unawaited(_save());
    _emit();
  }

  void navigate(int value) {
    page = value;
    inChat = false;
    _emit();
  }

  void chooseTask(LabTask value) {
    if (busy) {
      inform('Stop the current reply first.');
      return;
    }
    currentSession = Conversation(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      task: value,
    );
    inChat = true;
    _emit();
  }

  void openConversation(Conversation value) {
    if (busy) {
      inform('Stop the current reply first.');
      return;
    }
    currentSession = value;
    inChat = true;
    _emit();
  }

  void setLanguage(String value) {
    if (!busy) {
      currentSession?.language = value;
      unawaited(_save());
      _emit();
    }
  }

  void setTemperature(double value) {
    config = GenerationConfig(
      backend: config.backend,
      contextTokens: config.contextTokens,
      temperature: value,
    );
    unawaited(_save());
    _emit();
  }

  Future<void> setConfig(GenerationConfig value) async {
    if (!allowChange()) return;
    final runtimeChanged =
        config.backend != value.backend ||
        config.contextTokens != value.contextTokens;
    config = value;
    unawaited(_save());
    _emit();
    if (runtimeChanged && (ready || installed.contains(selectedModel.id))) {
      await load();
    }
  }

  Future<void> load({
    LabModel? model,
    String? token,
    String? localPath,
    bool forceDownload = false,
  }) async {
    if (!allowChange()) return;
    final target = model ?? selectedModel;
    if (ready &&
        target.id == selectedModel.id &&
        localPath == null &&
        !forceDownload &&
        model != null) {
      inform('This model is already active.');
      return;
    }
    modelState = ModelState.loading;
    progress = 0;
    loadName = target.name;
    loadStage = localPath != null
        ? 'Checking the file'
        : installed.contains(target.id) && !forceDownload
        ? 'Loading the model'
        : 'Downloading model files';
    loadFirstStep = loadStage;
    error = null;
    cancellingLoad = false;
    _emit();
    try {
      await engine.load(
        target,
        config,
        token: token,
        localPath: localPath,
        forceDownload: forceDownload,
        onProgress: (n) {
          progress = n;
          _emit();
        },
        onStage: (s) {
          loadStage = s;
          _emit();
        },
      );
      if (cancellingLoad) {
        modelState = ModelState.unloaded;
        return;
      }
      if (!models.any((m) => m.id == target.id)) models.add(target);
      selectedModel = target;
      installed.add(target.id);
      modelState = ModelState.ready;
      loadStage = 'Ready';
      await _save();
    } catch (e) {
      modelState = ModelState.failed;
      if (!cancellingLoad) {
        error = e is UnsupportedError
            ? e.message?.toString()
            : e is FormatException
            ? e.message
            : 'Could not load the model. Check model access, storage and device support. Try CPU or a smaller model.';
      }
    } finally {
      if (cancellingLoad) modelState = ModelState.unloaded;
      cancellingLoad = false;
      _emit();
    }
  }

  Future<void> cancelLoad() async {
    if (modelState != ModelState.loading) return;
    cancellingLoad = true;
    _emit();
    await engine.cancelLoad();
  }

  Future<void> send(String input) async {
    if (!ready) {
      inform('Load a model from Models first.');
      return;
    }
    if (locked || input.trim().isEmpty) return;
    currentSession ??= Conversation(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      task: LabTask.chat,
    );
    final session = currentSession!;
    final history = List<LabMessage>.of(
      session.messages.where((m) => !m.partial),
    );
    if (session.messages.isEmpty) {
      session.title = input.trim().replaceAll('\n', ' ');
      if (session.title.length > 50) {
        session.title = '${session.title.substring(0, 50)}…';
      }
      sessions.insert(0, session);
    }
    session.messages.add(LabMessage(input.trim(), isUser: true));
    _stopRequested = false;
    await _run(
      input.trim(),
      session.task.label,
      history: history,
      session: session,
      systemPrompt: session.task.systemPrompt(session.language),
    );
  }

  Future<RunResult?> _run(
    String prompt,
    String name, {
    List<LabMessage> history = const [],
    Conversation? session,
    String systemPrompt =
        'You are a helpful assistant. Answer clearly and concisely.',
  }) async {
    busy = true;
    error = null;
    final answer = LabMessage('', isUser: false, partial: true);
    session?.messages.add(answer);
    _emit();
    final started = DateTime.now().toUtc(), watch = Stopwatch();
    int? first;
    final runConfig = config;
    final runModel = selectedModel.name;
    RunResult? result;
    try {
      await engine.prepare(runConfig, history, systemPrompt: systemPrompt);
      if (_stopRequested) return null;
      watch.start();
      await for (final chunk in engine.generate(prompt)) {
        if (chunk.isNotEmpty) first ??= watch.elapsedMilliseconds;
        answer.text += chunk;
        _emit();
      }
      watch.stop();
      if (!_stopRequested && answer.text.trim().isEmpty) {
        throw StateError('Empty reply');
      }
      final metrics = await engine.metrics();
      result = RunResult(
        id: started.microsecondsSinceEpoch.toString(),
        model: runModel,
        config: runConfig,
        task: name,
        prompt: prompt,
        answer: answer.text,
        startedAt: started,
        elapsedMs: watch.elapsedMilliseconds,
        firstTextMs: first,
        firstTokenMs: metrics.firstTokenMs,
        outputTokens: metrics.outputTokens,
        tokensPerSecond: metrics.tokensPerSecond,
        prefillTokensPerSecond: metrics.prefillTokensPerSecond,
        stopped: _stopRequested,
      );
    } catch (_) {
      watch.stop();
      if (!_stopRequested) {
        error = 'Generation ended early. Try a smaller context or model.';
      }
      if (_stopRequested) {
        result = RunResult(
          id: started.microsecondsSinceEpoch.toString(),
          model: runModel,
          config: runConfig,
          task: name,
          prompt: prompt,
          answer: answer.text,
          startedAt: started,
          elapsedMs: watch.elapsedMilliseconds,
          firstTextMs: first,
          stopped: true,
        );
      }
    } finally {
      watch.stop();
      answer.partial = _stopRequested || error != null;
      if (answer.text.isEmpty && session != null) {
        session.messages.remove(answer);
      }
      if (result != null) {
        runs.insert(0, result);
        if (runs.length > 100) runs.removeRange(100, runs.length);
      }
      await _save();
      busy = false;
      stopping = false;
      _emit();
    }
    return result;
  }

  static const benchmarkPrompts = [
    (
      'Everyday reasoning',
      'I have 12 oranges. I give 3 away and buy 5 more. How many do I have?',
    ),
    (
      'Summarisation',
      'Summarise: Our team tested local models on two phones. The smaller model was quicker to load. The larger model wrote clearer summaries but needed more storage.',
    ),
    ('Creative writing', 'Write a short poem about a rainy morning in Lagos.'),
  ];
  Future<void> benchmark() async {
    if (!ready) {
      inform('Load a model from Models first.');
      return;
    }
    if (locked) return;
    benchmarking = true;
    _stopRequested = false;
    benchmarkStep = 0;
    for (var i = 0; i < 3; i++) {
      benchmarkResults[i] = null;
      benchmarkStates[i] = 'Waiting';
    }
    _emit();
    try {
      for (var i = 0; i < 3; i++) {
        if (_stopRequested) break;
        benchmarkStep = i + 1;
        benchmarkStates[i] = 'Running';
        _emit();
        final (name, prompt) = benchmarkPrompts[i];
        final result = await _run(prompt, name);
        benchmarkResults[i] = result;
        benchmarkStates[i] = _stopRequested
            ? 'Stopped'
            : result == null
            ? 'Failed'
            : result.stopped
            ? 'Stopped'
            : 'Complete';
        if (error != null || _stopRequested) break;
      }
    } finally {
      for (var i = 0; i < 3; i++) {
        if (benchmarkStates[i] == 'Waiting') benchmarkStates[i] = 'Not run';
      }
      benchmarking = false;
      _emit();
    }
  }

  Future<void> stop() async {
    if (!busy || stopping) return;
    _stopRequested = true;
    stopping = true;
    _emit();
    try {
      await engine.stop();
    } catch (_) {
      inform('Waiting for the runtime to stop.');
    }
  }

  void clearBenchmark() {
    if (benchmarking) return;
    for (var i = 0; i < 3; i++) {
      benchmarkResults[i] = null;
      benchmarkStates[i] = 'Not run';
    }
    _emit();
  }

  String benchmarkReport() =>
      exportRuns(benchmarkResults.whereType<RunResult>().toList(), deviceLabel);
  void dismissError() {
    error = null;
    _emit();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(engine.stop().catchError((Object _) {}));
    super.dispose();
  }
}
