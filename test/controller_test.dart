import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pocket_lab/core/entities.dart';
import 'package:pocket_lab/core/lab_controller.dart';
import 'package:pocket_lab/inference/lab_engine.dart';

class TestEngine implements LabEngine {
  bool failLoad = false, failGenerate = false, waitForStop = false;
  int loads = 0, generations = 0, preparations = 0, cancellations = 0;
  final histories = <List<LabMessage>>[],
      systems = <String>[],
      temperatures = <double>[];
  StreamController<String>? stream;
  Completer<void>? loading;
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
    loads++;
    onStage('Loading the model');
    onProgress(100);
    if (loading != null) await loading!.future;
    if (failLoad) throw StateError('private-token-must-not-leak');
  }

  @override
  Future<void> prepare(
    GenerationConfig config,
    List<LabMessage> history, {
    required String systemPrompt,
  }) async {
    preparations++;
    histories.add(history);
    systems.add(systemPrompt);
    temperatures.add(config.temperature);
  }

  @override
  Stream<String> generate(String prompt) async* {
    generations++;
    if (failGenerate) throw StateError('failure');
    if (waitForStop) {
      stream = StreamController<String>();
      stream!.add('Partial');
      yield* stream!.stream;
    } else {
      yield 'Hello';
      yield ' world';
    }
  }

  @override
  Future<EngineMetrics> metrics() async => const EngineMetrics(
    outputTokens: 2,
    tokensPerSecond: 12.5,
    prefillTokensPerSecond: 80,
    firstTokenMs: 120,
  );
  @override
  Future<void> cancelLoad() async {
    cancellations++;
    if (loading != null && !loading!.isCompleted) loading!.complete();
  }

  @override
  Future<void> stop() async {
    if (stream != null && !stream!.isClosed) await stream!.close();
  }

  @override
  Future<void> close() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late TestEngine engine;
  late LabController c;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    engine = TestEngine();
    c = LabController(engine);
    await c.restore();
  });
  tearDown(() => c.dispose());
  test(
    'No inference before successful load; private errors do not leak',
    () async {
      await c.send('hello');
      expect(engine.generations, 0);
      engine.failLoad = true;
      await c.load();
      expect(c.ready, false);
      expect(c.error, isNot(contains('private-token')));
    },
  );
  test('Streaming, native metrics and conversations survive restart', () async {
    await c.load();
    c.chooseTask(LabTask.chat);
    await c.send('hello');
    expect(c.messages.last.text, 'Hello world');
    expect(c.runs.single.firstTokenMs, 120);
    expect(c.runs.single.prefillTokensPerSecond, 80);
    final restored = LabController(TestEngine());
    await restored.restore();
    expect(restored.sessions.single.messages.last.text, 'Hello world');
    expect(restored.installed, contains('1b'));
    expect(restored.ready, false);
    restored.dispose();
    expect(
      (jsonDecode(exportRuns(c.runs, 'Test')) as Map)['simulation'],
      false,
    );
  });
  test('Creativity preserves engine, chat and applies next request', () async {
    await c.load();
    c.chooseTask(LabTask.chat);
    await c.send('hello');
    c.setTemperature(1.2);
    expect(c.ready, true);
    expect(engine.loads, 1);
    await c.send('again');
    expect(engine.temperatures.last, 1.2);
    expect(engine.histories.last.length, 2);
  });
  test('Runtime change reloads local engine automatically', () async {
    await c.load();
    await c.setConfig(
      const GenerationConfig(backend: ComputeBackend.gpu, contextTokens: 1024),
    );
    expect(c.ready, true);
    expect(engine.loads, 2);
  });
  test('Active model does not reload', () async {
    await c.load();
    await c.load(model: c.selectedModel);
    expect(engine.loads, 1);
    expect(c.notice, 'This model is already active.');
  });
  test('Task modes use system instructions and target language', () async {
    await c.load();
    c.chooseTask(LabTask.translate);
    c.setLanguage('Yoruba');
    await c.send('hello');
    expect(engine.systems.last, contains('Yoruba'));
    c.chooseTask(LabTask.rewrite);
    await c.send('draft');
    expect(engine.systems.last, contains('Rewrite'));
  });
  test(
    'Benchmarks use exact prompts, native metrics, independent histories',
    () async {
      await c.load();
      await c.benchmark();
      expect(engine.histories.every((h) => h.isEmpty), true);
      expect(c.benchmarkStates, everyElement('Complete'));
      final report = jsonDecode(c.benchmarkReport()) as Map;
      expect((report['runs'] as List).length, 3);
      expect(
        (report['runs'] as List)[0]['prompt'],
        LabController.benchmarkPrompts[0].$2,
      );
      expect(c.locked, false);
    },
  );
  test('Failed generation is not reported as completed benchmark', () async {
    await c.load();
    engine.failGenerate = true;
    await c.benchmark();
    expect(c.benchmarkStates.first, 'Failed');
    expect(c.benchmarkResults.whereType<RunResult>(), isEmpty);
  });
  test('Stop blocks mutations until native stream finishes', () async {
    await c.load();
    c.chooseTask(LabTask.chat);
    engine.waitForStop = true;
    final pending = c.send('long');
    while (engine.stream == null) {
      await Future<void>.delayed(Duration.zero);
    }
    c.chooseTask(LabTask.rewrite);
    expect(c.task, LabTask.chat);
    final previous = c.config.backend;
    await c.setConfig(const GenerationConfig(backend: ComputeBackend.gpu));
    expect(c.config.backend, previous);
    await c.stop();
    await pending;
    expect(c.runs.single.stopped, true);
    expect(c.locked, false);
  });
  test('Load cancellation cannot publish a ready model', () async {
    engine.loading = Completer<void>();
    final pending = c.load();
    await c.cancelLoad();
    await pending;
    expect(c.ready, false);
    expect(engine.cancellations, 1);
  });
  test('Theme, config, selected model and custom import persist', () async {
    c.toggleTheme(Brightness.light);
    c.setTemperature(1.1);
    await c.load(
      model: const LabModel('custom-1', 'Local', 'Custom import', 'Local file'),
      localPath: '/fake.litertlm',
    );
    final restored = LabController(TestEngine());
    await restored.restore();
    expect(restored.themeMode, ThemeMode.dark);
    expect(restored.config.temperature, 1.1);
    expect(restored.selectedModel.id, 'custom-1');
    restored.dispose();
  });
}
