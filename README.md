# Pocket Lab

A native Flutter playground and hardware benchmarking harness for on-device Large Language Model (LLM) inference using Google's LiteRT-LM runtime on Android.

> [!NOTE]
> **Project Purpose:** Pocket Lab is an independent, real-world proof-of-concept built to evaluate high-performance, zero-cloud local AI inference on mobile hardware. It replaces WebViews, remote API calls, and canned outputs with direct native Kotlin/C++ bindings via Flutter Method and Event channels.

---

## Technical Background & References

Google's **LiteRT** (formerly TensorFlow Lite) and **LiteRT-LM** provide lightweight, hardware-accelerated runtimes designed to run open-weight language models like **Gemma 3** directly on consumer devices. Pocket Lab acts as a mobile testbed to measure real-world performance, prefill throughput, decode latency, and system memory behavior in everyday mobile workflows.

### Key Resources & Official Documentation

- **Google LiteRT Overview:** [Google AI Edge LiteRT Documentation](https://ai.google.dev/edge/litert)
- **LiteRT-LM Android Package:** [`com.google.ai.edge.litertlm:litertlm-android`](https://ai.google.dev/edge/litert/models/litert_lm)
- **Hugging Face Model Hub:** [LiteRT Community Gemma 3 Models](https://huggingface.co/litert-community)
- **Flutter Framework:** [Official Flutter Documentation](https://flutter.dev)
- **Android NDK & Hardware Acceleration:** [Android Developer Guide](https://developer.android.com/ndk)

---

## Architecture & System Dataflow

Pocket Lab separates UI reactivity, file stream management, and native runtime execution into modular layers. The diagram below illustrates how user prompts flow from Flutter widgets down to the native LiteRT-LM C++ engine.

```
+-------------------------------------------------------------------+
|                     Flutter Application Layer                     |
|                                                                   |
|   +-------------------+   +-----------------+   +-------------+   |
|   | Playground & Chat |   | Task Prompts    |   | Benchmarks  |   |
|   +---------+---------+   +--------+--------+   +------+------+   |
|             |                      |                   |          |
|             +----------------------+-------------------+          |
|                                    |                              |
|                          LabController State                      |
+------------------------------------+------------------------------+
                                     |
                       MethodChannel & EventChannel
                       ("pocket_lab/litert" & "_tokens")
                                     |
+------------------------------------+------------------------------+
|             packages/pocket_litert (Native Android Plugin)        |
|                                                                   |
|   +-----------------------------------------------------------+   |
|   |  PocketLitertPlugin.kt (Single-Thread Background Worker) |   |
|   +------------------------------+----------------------------+   |
|                                  |                                |
|   +------------------------------v----------------------------+   |
|   |  Google LiteRT-LM Engine (com.google.ai.edge.litertlm)   |   |
|   +------------------------------+----------------------------+   |
+----------------------------------|--------------------------------+
                                   |
                  Hardware Acceleration & Execution
                                   |
           +-----------------------+-----------------------+
           |                                               |
           v                                               v
  [ CPU Backend ]                                 [ GPU Backend ]
(ARM NEON Vectorizing)                       (OpenCL / Vulkan Drivers)
```

---

## Core Features & Real-World Use Cases

Pocket Lab explores practical, everyday mobile tasks driven entirely by local, offline models:

### 1. Interactive Assistant & Multiturn Chat
- Streams model tokens live via Flutter `EventChannel`.
- Supports native conversation roles (`Message.user` and `Message.model`) with full historical context preservation.
- Allows real-time sampling parameter adjustments (temperature, top-P, top-K) without unloading or re-initializing model weights.

### 2. Task-Specific System Instructions
- **General Assistant:** Open-ended reasoning and everyday assistance.
- **Creative Writing:** Structured drafting, story generation, and tone control.
- **Language Translation:** Target-language constrained system prompts for offline translation.

### 3. Native Performance Benchmarking
- Directly measures low-level hardware metrics exposed by LiteRT-LM's JNI interface:
  - **Time To First Token (TTFT):** Measures prefill responsiveness in milliseconds.
  - **Prefill Speed:** Tokens per second processed during prompt ingestion.
  - **Decode Speed:** Generation throughput in tokens per second.
- Exports reproducible execution reports in standard JSON format.

### 4. Gated Download & Local Model Import
- Integrates a secure, in-memory Hugging Face read token dialog for gated models (such as Gemma 3 270M and 1B).
- Supports offline custom `.litertlm` file imports from local storage with extension, completeness, and runtime validation checks.

---

## System Requirements & Prerequisites

| Parameter | Requirement |
| --- | --- |
| **Flutter SDK** | `3.38.1` (Dart `3.10.0` or compatible) |
| **Java Development Kit** | JDK 17 or newer |
| **Target OS (Inference)** | Android 11.0+ (API Level 30+) |
| **Target Architecture** | `arm64-v8a` physical device |
| **Minimum Device Memory** | 4 GB RAM (8 GB+ recommended for 1B+ models on GPU) |

> [!IMPORTANT]
> **Hardware Target:** Native model inference requires a physical `arm64-v8a` Android device. Web builds and desktop environments execute the full UI, state management, and benchmarks harness, but native model execution is restricted to Android.

---

## How to Build and Run

### 1. Environment Setup

Ensure your Flutter SDK directory is configured in IntelliJ IDEA or Android Studio:

```bash
# Verify Flutter toolchain setup
flutter doctor

# Fetch dependencies
flutter pub get
```

### 2. Running on Connected Android Device

Connect your target Android phone via ADB and execute:

```bash
flutter run --release -d <android-device-id>
```

> [!TIP]
> Always test inference performance using `--release` builds. Debug builds in Flutter introduce JVM/JNI overhead and Dart assertion checks that degrade measured tokens-per-second rates.

---

## Plugin Architecture: `packages/pocket_litert`

Pocket Lab uses a custom, lightweight Flutter plugin located at `packages/pocket_litert`. This plugin bridges Dart with Google's native `com.google.ai.edge.litertlm:litertlm-android:0.9.0-beta` library.

### API Contract Summary

- `load(path, backend, context)`: Initializes the LiteRT engine off the main thread with either `Backend.CPU()` or `Backend.GPU()`.
- `prepare(system, history, temperature)`: Configures a `ConversationConfig` instance with system instruction and history.
- `generate(prompt)`: Begins asynchronous token streaming via `sendMessageAsync()`.
- `stop()`: Triggers native process cancellation (`conversation?.cancelProcess()`).
- `metrics()`: Retrieves `BenchmarkInfo` containing TTFT, prefill, and decode rates.

---

## Validation & Quality Assurance

To execute unit, controller, and widget test suites:

```bash
# Static code analysis
flutter analyze

# Run unit and widget tests
flutter test
```

For physical device testing protocols, model initialization safety checks, and cancellation verification, refer to [`docs/VALIDATION.md`](docs/VALIDATION.md).

---

## Source Map

| Directory / File | Primary Responsibility |
| --- | --- |
| `lib/ui/components.dart` | Atomic UI tokens, custom Orbit painters, cards, buttons, and theme definitions |
| `lib/ui/lab_app.dart` | Main responsive layout (Playground, Conversations, Models, Benchmarks) |
| `lib/core/entities.dart` | Data models for Tasks, Conversations, Settings, and Benchmark Records |
| `lib/core/lab_controller.dart` | Central state management, stream locking, and benchmark orchestration |
| `lib/inference/litert_engine.dart` | Typed Dart adapter bridging Flutter channels with `pocket_litert` |
| `lib/inference/model_files_io.dart` | Download storage, byte progress, and local import file verification |
| `packages/pocket_litert/` | Dedicated Android plugin wrapping Google `litertlm-android` C++ runtime |
| `docs/VALIDATION.md` | Verification checklists and physical device testing criteria |

---

## License & Attribution

Pocket Lab is distributed under standard open-source licensing. LiteRT, LiteRT-LM, Gemma, and Android are trademarks of Google LLC. Hugging Face is a trademark of Hugging Face, Inc.
