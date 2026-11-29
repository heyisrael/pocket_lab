package dev.israel.pocket_litert

import android.content.Context
import android.os.Handler
import android.os.Looper
import com.google.ai.edge.litertlm.*
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

/** Keeps engine lifetime separate from conversation sampling and measurements. */
@OptIn(ExperimentalApi::class)
class PocketLitertPlugin : FlutterPlugin, MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private lateinit var channel: MethodChannel
    private lateinit var events: EventChannel
    private lateinit var context: Context
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var engine: Engine? = null
    @Volatile private var conversation: Conversation? = null
    private val generating = AtomicBoolean(false)
    private val terminal = AtomicBoolean(true)
    private var sink: EventChannel.EventSink? = null
    private var measurements: Map<String, Any?> = emptyMap()
    @Volatile private var attached = true

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "pocket_lab/litert")
        events = EventChannel(binding.binaryMessenger, "pocket_lab/litert_tokens")
        channel.setMethodCallHandler(this)
        events.setStreamHandler(this)
    }
    private fun background(result: MethodChannel.Result, work: () -> Any?) {
        worker.execute {
            try { val value = work(); main.post { if (attached) result.success(value) } }
            catch (e: Exception) { main.post { if (attached) result.error("LITERT", "The model or runtime operation failed.", null) } }
        }
    }
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "stop") {
            try { conversation?.cancelProcess(); result.success(null) }
            catch (e: Exception) { result.error("STOP", "Could not cancel generation.", null) }
            return
        }
        if (generating.get() && call.method != "metrics") {
            result.error("BUSY", "Stop the current reply first.", null); return
        }
        when (call.method) {
            "load" -> background(result) {
                val path = call.argument<String>("path")!!
                val file = File(path)
                require(path.endsWith(".litertlm") && file.exists() && file.length() >= 1024)
                conversation?.close(); conversation = null
                engine?.close(); engine = null
                ExperimentalFlags.enableBenchmark = true
                val backend = if (call.argument<String>("backend") == "gpu") Backend.GPU() else Backend.CPU()
                val next = Engine(EngineConfig(modelPath = path, backend = backend, maxNumTokens = call.argument<Int>("context")!!, cacheDir = context.cacheDir.absolutePath))
                try { next.initialize(); engine = next } catch (e: Exception) { try { next.close() } catch (_: Exception) {}; throw e }
                null
            }
            "prepare" -> background(result) {
                conversation?.close(); conversation = null; measurements = emptyMap()
                val history = call.argument<List<Map<String, Any>>>("history") ?: emptyList()
                val messages = history.map { m -> if (m["user"] == true) Message.user(m["text"] as String) else Message.model(m["text"] as String) }
                conversation = requireNotNull(engine).createConversation(ConversationConfig(
                    systemInstruction = Contents.of(call.argument<String>("system")!!),
                    initialMessages = messages,
                    samplerConfig = SamplerConfig(topK = 40, topP = 0.95, temperature = call.argument<Double>("temperature")!!)
                ))
                null
            }
            "metrics" -> background(result) { measurements }
            "close" -> background(result) { conversation?.close(); conversation = null; engine?.close(); engine = null; null }
            else -> result.notImplemented()
        }
    }
    override fun onListen(arguments: Any?, eventSink: EventChannel.EventSink) {
        if (!generating.compareAndSet(false, true)) { eventSink.error("BUSY", "A reply is already running.", null); return }
        sink = eventSink; terminal.set(false)
        val prompt = (arguments as Map<*, *>)["prompt"] as String
        worker.execute {
            try {
                requireNotNull(conversation).sendMessageAsync(Contents.of(prompt), object : MessageCallback {
                    override fun onMessage(message: Message) { val text = message.toString(); main.post { sink?.success(mapOf("text" to text)) } }
                    override fun onDone() { complete(null) }
                    override fun onError(throwable: Throwable) { complete(throwable) }
                })
            } catch (e: Exception) { complete(e) }
        }
    }
    private fun complete(error: Throwable?) {
        if (!terminal.compareAndSet(false, true)) return
        // Schedule after the callback returns; never close a conversation while JNI is calling back.
        worker.execute {
            measurements = try {
                val b = requireNotNull(conversation).getBenchmarkInfo()
                mapOf("ttftMs" to b.timeToFirstTokenInSecond * 1000, "decode" to b.lastDecodeTokensPerSecond, "prefill" to b.lastPrefillTokensPerSecond, "outputTokens" to b.lastDecodeTokenCount)
            } catch (_: Exception) { emptyMap() }
            main.post {
                generating.set(false)
                if (!attached) {
                    sink = null
                    worker.execute { conversation?.close(); conversation = null; engine?.close(); engine = null; worker.shutdown() }
                    return@post
                }
                if (error != null) sink?.error("GENERATION", "Generation ended early.", null)
                sink?.success(mapOf("done" to true))
            }
        }
    }
    override fun onCancel(arguments: Any?) { sink = null }
    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        attached = false
        sink = null
        channel.setMethodCallHandler(null); events.setStreamHandler(null)
        try { conversation?.cancelProcess() } catch (_: Exception) {}
        // Shutdown follows the callback rather than deleting native handles mid-generation.
        if (!generating.get()) worker.execute { conversation?.close(); engine?.close(); worker.shutdown() }
    }
}
