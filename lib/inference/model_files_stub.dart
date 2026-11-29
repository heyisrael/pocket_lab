import '../core/entities.dart';

class ModelFiles {
  Future<String> obtain(
    LabModel model, {
    String? token,
    String? localPath,
    bool forceDownload = false,
    required void Function(int?) onProgress,
    required void Function(String) onStage,
  }) async => throw UnsupportedError('Run the Android app to load a model.');
  Future<bool> exists(String id) async => false;
  Future<void> commit() async {}
  Future<void> discard() async {}
  void cancel() {}
}
