import 'dart:convert';

enum LabTask {
  chat(
    'Just chat',
    'What’s on your mind?',
    'Ask a question or explore an idea.',
    'Ask a question…',
  ),
  summarise(
    'Summarise',
    'Find the key points.',
    'Paste notes, an update or a long message.',
    'Paste text to summarise…',
  ),
  rewrite(
    'Rewrite',
    'Same message, clearer.',
    'Paste a draft and get a cleaner version.',
    'Paste a message or draft…',
  ),
  translate(
    'Translate',
    'Say it in another language.',
    'Choose a language, then enter your text.',
    'Enter text to translate…',
  );

  const LabTask(this.label, this.headline, this.description, this.hint);
  final String label, headline, description, hint;
  String systemPrompt(String language) => switch (this) {
    chat => 'You are a helpful assistant. Answer clearly and concisely.',
    summarise =>
      'Summarise the user’s text into concise key points. Preserve key facts and names. Return only the summary.',
    rewrite =>
      'Rewrite the user’s text in clear, warm, professional English. Preserve its meaning. Return only the rewritten text.',
    translate =>
      'Translate the user’s text into $language. Return only the translation.',
  };
  List<String> get starters => switch (this) {
    chat => [
      'Explain on-device AI simply',
      'Think of an offline app idea',
      'Explore something creative',
    ],
    summarise => [
      'Try some meeting notes',
      'Shorten a project update',
      'Summarise a paragraph',
    ],
    rewrite => [
      'Polish a meeting follow-up',
      'Make a message more professional',
      'Try a warm introduction',
    ],
    translate => [
      'Translate a greeting',
      'Introduce yourself',
      'Say thank you',
    ],
  };
  List<String> get samples => switch (this) {
    chat => [
      'Explain on-device AI in three simple sentences.',
      'Suggest an app idea that works entirely offline.',
      'What are three creative ways to use AI on a phone?',
    ],
    summarise => [
      'Summarise these notes:\n\nFinish the design by Friday. Test on two Android phones. Israel will prepare the build. The team will compare answer quality and speed, then record a demo next week.',
      'Summarise this update:\n\nThe interface is ready. The next step is testing local models on Android. We will start with CPU, compare GPU and document the results.',
      'Summarise in one sentence:\n\nLocal AI keeps inference on the device. It can work offline after setup, but model size and available memory affect what can run.',
    ],
    rewrite => [
      'hello team can we move the meeting to tomorrow morning i need a little more time to prepare the demo thanks',
      'hi just following up on our discussion please let me know if there are any updates thank you',
      'hello my name is israel i build software and im exploring what ai can do on a phone',
    ],
    translate => [
      'Good morning! I hope your week is off to a wonderful start.',
      'Hello, my name is Israel. I build software.',
      'Thank you for your time and your help.',
    ],
  };
}

enum ComputeBackend { cpu, gpu }

class GenerationConfig {
  const GenerationConfig({
    this.backend = ComputeBackend.cpu,
    this.contextTokens = 2048,
    this.temperature = .7,
  });
  final ComputeBackend backend;
  final int contextTokens;
  final double temperature;
  Map<String, Object?> toJson() => {
    'backend': backend.name,
    'contextTokens': contextTokens,
    'temperature': temperature,
  };
  factory GenerationConfig.fromJson(Map<String, dynamic> j) => GenerationConfig(
    backend: ComputeBackend.values.byName(j['backend'] as String),
    contextTokens: j['contextTokens'] as int,
    temperature: (j['temperature'] as num).toDouble(),
  );
}

class LabModel {
  const LabModel(
    this.id,
    this.name,
    this.description,
    this.sizeLabel, {
    this.url,
    this.accessUrl,
  });
  final String id, name, description, sizeLabel;
  final String? url, accessUrl;
  bool get gated => url != null;
  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'sizeLabel': sizeLabel,
  };
  factory LabModel.fromJson(Map<String, dynamic> j) =>
      LabModel(j['id'], j['name'], j['description'], j['sizeLabel']);
}

const labModels = [
  LabModel(
    '270m',
    'Gemma 3 270M',
    'Small and lightweight',
    '304 MB',
    url:
        'https://huggingface.co/litert-community/gemma-3-270m-it/resolve/9d2093270fb5aa49a986b49b5779d763dde7b630/gemma3-270m-it-q8.litertlm',
    accessUrl: 'https://huggingface.co/litert-community/gemma-3-270m-it',
  ),
  LabModel(
    '1b',
    'Gemma 3 1B',
    'A good everyday starting point',
    '584 MB',
    url:
        'https://huggingface.co/litert-community/Gemma3-1B-IT/resolve/d448835d84411a08f577e25f3afebe528402d73b/Gemma3-1B-IT_multi-prefill-seq_q4_ekv4096.litertlm',
    accessUrl: 'https://huggingface.co/litert-community/Gemma3-1B-IT',
  ),
  LabModel(
    'e2b',
    'Gemma 3n E2B',
    'Larger and more capable',
    'About 3.1 GB',
    url:
        'https://huggingface.co/google/gemma-3n-E2B-it-litert-lm/resolve/main/gemma-3n-E2B-it-int4.litertlm',
    accessUrl: 'https://huggingface.co/google/gemma-3n-E2B-it-litert-lm',
  ),
];

class LabMessage {
  LabMessage(this.text, {required this.isUser, this.partial = false});
  String text;
  final bool isUser;
  bool partial;
  Map<String, Object?> toJson() => {
    'text': text,
    'isUser': isUser,
    'partial': partial,
  };
  factory LabMessage.fromJson(Map<String, dynamic> j) => LabMessage(
    j['text'],
    isUser: j['isUser'],
    partial: j['partial'] ?? false,
  );
}

class Conversation {
  Conversation({
    required this.id,
    required this.task,
    this.title = '',
    this.language = 'French',
    List<LabMessage>? messages,
  }) : messages = messages ?? [];
  final String id;
  final LabTask task;
  String title, language;
  final List<LabMessage> messages;
  Map<String, Object?> toJson() => {
    'id': id,
    'task': task.name,
    'title': title,
    'language': language,
    'messages': messages.map((m) => m.toJson()).toList(),
  };
  factory Conversation.fromJson(Map<String, dynamic> j) => Conversation(
    id: j['id'],
    task: LabTask.values.byName(j['task']),
    title: j['title'],
    language: j['language'] ?? 'French',
    messages: (j['messages'] as List)
        .map((v) => LabMessage.fromJson(v))
        .toList(),
  );
}

class RunResult {
  const RunResult({
    required this.id,
    required this.model,
    required this.config,
    required this.task,
    required this.prompt,
    required this.answer,
    required this.startedAt,
    required this.elapsedMs,
    this.firstTextMs,
    this.firstTokenMs,
    this.outputTokens,
    this.tokensPerSecond,
    this.prefillTokensPerSecond,
    this.stopped = false,
  });
  final String id, model, task, prompt, answer;
  final GenerationConfig config;
  final DateTime startedAt;
  final int elapsedMs;
  final int? firstTextMs, outputTokens;
  final double? firstTokenMs, tokensPerSecond, prefillTokensPerSecond;
  final bool stopped;
  Map<String, Object?> toJson() => {
    'id': id,
    'model': model,
    'config': config.toJson(),
    'task': task,
    'prompt': prompt,
    'answer': answer,
    'startedAt': startedAt.toIso8601String(),
    'elapsedMs': elapsedMs,
    'firstTextMs': firstTextMs,
    'firstTokenMs': firstTokenMs,
    'outputTokens': outputTokens,
    'tokensPerSecond': tokensPerSecond,
    'prefillTokensPerSecond': prefillTokensPerSecond,
    'stopped': stopped,
  };
  factory RunResult.fromJson(Map<String, dynamic> j) => RunResult(
    id: j['id'],
    model: j['model'],
    config: GenerationConfig.fromJson(j['config']),
    task: j['task'],
    prompt: j['prompt'],
    answer: j['answer'],
    startedAt: DateTime.parse(j['startedAt']),
    elapsedMs: j['elapsedMs'],
    firstTextMs: j['firstTextMs'],
    firstTokenMs: (j['firstTokenMs'] as num?)?.toDouble(),
    outputTokens: j['outputTokens'],
    tokensPerSecond: (j['tokensPerSecond'] as num?)?.toDouble(),
    prefillTokensPerSecond: (j['prefillTokensPerSecond'] as num?)?.toDouble(),
    stopped: j['stopped'] ?? false,
  );
}

String exportRuns(
  List<RunResult> runs,
  String device,
) => const JsonEncoder.withIndent('  ').convert({
  'app': 'Pocket Lab',
  'formatVersion': 2,
  'runtime': 'LiteRT-LM 0.9.0-beta',
  'deviceLabel': device,
  'simulation': false,
  'measurementNotes':
      'firstTokenMs, prefillTokensPerSecond and tokensPerSecond are native conversation benchmark metrics. firstTextMs is Dart-observed first nonempty text. elapsedMs measures submission through stream completion, excluding setup/load. Null means unavailable. Requested backend is not independently verified. Stopped runs are incomplete.',
  'runs': runs.map((r) => r.toJson()).toList(),
});
