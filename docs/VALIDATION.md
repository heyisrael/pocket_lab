# Validation

## Completed

- Resolved dependencies with Dart 3.10.0 and Flutter framework sources from release tag 3.38.1. The local source-built SDK reports a synthetic revision/version; it is not an installed official SDK archive.
- Flutter static analysis: no issues.
- 21 automated tests: controller streaming/persistence, mode instructions, translation language, sampling without weight reload, runtime reload, active-model no-op, benchmark isolation and exact prompts, failure handling, busy locks, cancellation and local preferences. File-store checks cover verified commit, rejected replacement rollback, cancellation and incomplete-file rejection. Widget coverage at 360, 412, 768 and 1440 logical pixels, plus theme and splash.
- Rendered Flutter widget screens inspected at 412 × 892 logical pixels: light home, history, models, benchmarks, empty chat and reply, plus dark home and settings. These are test renders, not device screenshots or claims of pixel-perfect browser comparison.
- Kotlin bridge compiled with Kotlin 2.1 against the actual LiteRT-LM 0.9.0-beta AAR and Flutter embedding JAR. This verifies SDK symbol/type compatibility, not complete Android packaging/JNI operation.

- Release web build completed successfully (including compiler Wasm compatibility dry run); browser inference remains intentionally unavailable.

## Physical-device verification still required

No Android phone, emulator or complete Android SDK build is available in this workspace. No APK or successful device inference is claimed.

On physical Android device testing:

1. Download 270M on CPU with an authorized model token; confirm live byte progress and cancellation. Repeat with 1B when the smaller model works.
2. Import valid and invalid .litertlm files; confirm rejection/ready states, then restart and use the installed local copy.
3. Generate/stop a reply in each task, including a selected translation language. Change creativity and confirm the next reply uses it without a model-load dialog.
4. Change CPU/GPU or context; confirm runtime preparation is shown and no network transfer occurs for an installed model. GPU compatibility is device/driver/model dependent.
5. Run all three benchmarks and compare the JSON/native measurements. Check early-stop/failure handling and that unavailable metrics remain blank.
6. Relaunch to verify conversations, selected model, settings and manual theme. Test keyboard opening, Enter/Shift+Enter, large text and reduced motion.
7. With a prepared model, enable airplane mode and turn Wi-Fi off explicitly; verify generation still works.

Native initialization does not support immediate interruption. Cancelling during that phase requests cancellation, waits for native initialization to return, then closes the engine. The app must not falsely report instant cancellation or enable generation while initialization is still active.
