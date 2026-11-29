# Pocket Lab

Native Flutter implementation of the supplied Pocket Lab HTML handoff. Flutter widgets draw the interface; there is no WebView and no canned inference output.

## Run on your S22 Ultra

Keep your working **Flutter 3.38.1 / Dart 3.10** installation. An SDK upgrade is not required.

Open the extracted `pocket_lab` directory in IntelliJ IDEA or Android Studio, with both Flutter and Dart plugins enabled. Set the **Flutter SDK** to `/Users/aderojuisrael/development/flutter` (not its `bin/cache/dart-sdk` subdirectory). Select the included **Pocket Lab** run configuration and your connected Android phone.

```bash
flutter pub get
flutter run --release -d <android-device-id>
```

Android and web runners are included. If you need to regenerate them, run `bash tool/bootstrap.sh`. Do not copy generated build caches or another computer's `local.properties` into your project. Use Java 17 or newer and the Android SDK versions requested by Gradle. Android inference requires API 30+ and an arm64 device. Generated release builds currently use the debug signing key for local testing; distribution signing has not been configured.

## UI and behaviour

- Supplied light/dark colours, spacing, typography, radii, orbit artwork and splash wordmark. System theme by default; manual preference saved.
- Playground, Conversations, Models and Benchmarks. A pinned mobile top bar and bottom navigation; sidebar at 1000px and above. Chat occupies its own screen.
- Three listed models each retain Download & load, Import file and Download again after installation. Custom model import remains separate.
- Model downloads use real byte progress, cancel, temporary files and app-private storage. Model initialization uses an indeterminate indicator rather than invented percentages. A ready confirmation appears only after the runtime succeeds.
- Chat responses stream from LiteRT-LM. Stop requests native cancellation and keeps controls locked until the stream ends. Sampling uses a fresh conversation on the same loaded engine; changing creativity does not reload weights. CPU/GPU or context changes reinitialize the engine from the installed local file.
- Each task has its own system instruction. Translation includes the selected language. Previous conversation messages are passed as native roles, and conversations/settings/model selection persist locally.
- The benchmark uses the exact three supplied prompts in fresh conversations. Native TTFT, prefill and decode rates are exposed by the Android bridge. Total time is measured from prompt submission through stream completion. Unavailable values stay blank, and stopped runs are excluded from averages. Report copying exports real JSON data.

The preview banner, sample reply labels, sample timings and sample-file button are removed. First-time gated downloads require one necessary access dialog: accept the model's Hugging Face terms, then enter a read token. Tokens are used for that request and never saved. Imports require no token or network. Imported files are copied into private storage; extension and completeness checks precede LiteRT-LM's format/runtime compatibility validation. A failed validation cannot mark a model ready. No unverified claim about model identity is made from its filename.

## Runtime

`packages/pocket_litert` is a small Android Flutter plugin using **Google LiteRT-LM 0.9.0-beta**, the same native runtime pinned by the earlier compatibility package. It exposes native conversation sampling, roles, cancellation and benchmark metrics directly. This avoids the newer Flutter SDK requirements and unexposed metrics of the old adapter. No model weights are included.

The earlier `flutter_gemma` dependency is replaced by this focused bridge; it is not a cloud inference service. Once a model has been downloaded or imported, inference is local. Switching to an installed model uses its private file rather than downloading again. Only the explicit Download again action forces a fresh transfer.

**Android is the inference target for this compatibility edition.** Chrome runs the UI and saved-state flows but cannot load a native model. Desktop/iOS inference is not implemented. Start with Gemma 3 270M or 1B on CPU. Download size is not runtime RAM usage; actual support depends on model, device memory and drivers.

## Validation

```bash
flutter analyze
flutter test
```

See `docs/VALIDATION.md` for completed checks and the physical-device checklist. Source checks and widget tests do not establish successful model loading on a physical S22 Ultra.

## Source map

| Path | Responsibility |
| --- | --- |
| `lib/ui/components.dart` | Theme tokens, buttons, cards, matching line icons and orbit painters |
| `lib/ui/lab_app.dart` | Responsive screens, chat input and native dialogs |
| `lib/core/entities.dart` | Models, tasks, conversations, settings and run records |
| `lib/core/lab_controller.dart` | Persistence, stream state, locking and benchmark orchestration |
| `lib/inference/model_files_io.dart` | Download/import storage and cancellation |
| `lib/inference/litert_engine.dart` | Dart method/event channel adapter |
| `packages/pocket_litert/android/` | LiteRT-LM engine/conversation lifecycle and native metrics |
| `tool/` | Runner regeneration, platform configuration and brand assets |
