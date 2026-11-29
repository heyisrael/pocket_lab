import '../core/entities.dart';

class EngineMetrics {
  const EngineMetrics({
    this.outputTokens,
    this.tokensPerSecond,
    this.prefillTokensPerSecond,
    this.firstTokenMs,
  });
  final int? outputTokens;
  final double? tokensPerSecond, prefillTokensPerSecond, firstTokenMs;
}

abstract interface class LabEngine {
  Future<void> load(
    LabModel model,
    GenerationConfig config, {
    String? token,
    String? localPath,
    bool forceDownload = false,
    required void Function(int?) onProgress,
    required void Function(String) onStage,
  });
  Future<void> prepare(
    GenerationConfig config,
    List<LabMessage> history, {
    required String systemPrompt,
  });
  Stream<String> generate(String prompt);
  Future<EngineMetrics> metrics();
  Future<void> cancelLoad();
  Future<void> stop();
  Future<void> close();
}
