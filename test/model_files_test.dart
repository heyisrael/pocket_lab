import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_lab/core/entities.dart';
import 'package:pocket_lab/inference/model_files_io.dart';

void main() {
  late Directory root;
  late ModelFiles files;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('pocket-files-');
    files = ModelFiles(directory: () async => root);
  });
  tearDown(() async {
    await files.discard();
    await root.delete(recursive: true);
  });
  Future<File> source(String name, int value) async => File(
    '${root.path}/$name.litertlm',
  ).writeAsBytes(List.filled(4096, value));
  test(
    'Candidate is not installed until native validation commits it',
    () async {
      final file = await source('source', 1);
      final path = await files.obtain(
        labModels[0],
        localPath: file.path,
        onProgress: (_) {},
        onStage: (_) {},
      );
      expect(await File(path).exists(), true);
      expect(await files.exists('270m'), false);
      await files.commit();
      expect(await files.exists('270m'), true);
      await file.delete();
      final reused = await files.obtain(
        labModels[0],
        onProgress: (_) {},
        onStage: (_) {},
      );
      expect(await File(reused).length(), 4096);
    },
  );
  test('Rejected replacement preserves the earlier verified copy', () async {
    final first = await source('first', 1);
    await files.obtain(
      labModels[0],
      localPath: first.path,
      onProgress: (_) {},
      onStage: (_) {},
    );
    await files.commit();
    final second = await source('second', 2);
    await files.obtain(
      labModels[0],
      localPath: second.path,
      onProgress: (_) {},
      onStage: (_) {},
    );
    await files.discard();
    final reused = await files.obtain(
      labModels[0],
      onProgress: (_) {},
      onStage: (_) {},
    );
    expect((await File(reused).readAsBytes()).first, 1);
  });
  test('Cancelled import never creates an installed model', () async {
    final file = await source('source', 1);
    await expectLater(
      files.obtain(
        labModels[0],
        localPath: file.path,
        onProgress: (_) => files.cancel(),
        onStage: (_) {},
      ),
      throwsStateError,
    );
    expect(await files.exists('270m'), false);
  });
  test('Incomplete files are rejected before native load', () async {
    final file = await File(
      '${root.path}/small.litertlm',
    ).writeAsString('not a model');
    await expectLater(
      files.obtain(
        labModels[0],
        localPath: file.path,
        onProgress: (_) {},
        onStage: (_) {},
      ),
      throwsFormatException,
    );
    expect(await files.exists('270m'), false);
  });
}
