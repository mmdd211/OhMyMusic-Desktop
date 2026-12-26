package probe

import com.dokar.quickjs.QuickJs
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runBlocking
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

fun main() = runBlocking {
    val runtime = QuickJs.create(jobDispatcher = Dispatchers.IO)
    val executor = Executors.newSingleThreadExecutor()
    try {
        runtime.memoryLimit = 8L * 1024 * 1024
        val result = runtime.evaluate<String>(
            """
            const bytes = new Uint8Array([1, 2, 3, 4]).subarray(1, 3);
            const capabilities = [typeof require, typeof fetch, typeof process].join(",");
            JSON.stringify({ slice: Array.from(bytes), capabilities });
            """.trimIndent()
        )
        check(result == """{"slice":[2,3],"capabilities":"undefined,undefined,undefined"}""") { result }
        val allocation = runCatching { runtime.evaluate<Any?>("new Uint8Array(64 * 1024 * 1024); void 0;") }
        check(allocation.isFailure) { "QuickJS allocation exceeded its memory limit" }
        val loop = executor.submit<Boolean> {
            runBlocking { runCatching { runtime.evaluate<Int>("for (;;) {}") }.isFailure }
        }
        Thread.sleep(200)
        runtime.interruptEvaluation()
        check(loop.get(5, TimeUnit.SECONDS)) { "QuickJS did not reject the interrupted evaluation" }
        val recovered = runtime.evaluate<Int>("6 * 7")
        check(recovered == 42)
        println("Windows QuickJS JNI: typed-array slice, absent host APIs, memory limit, interrupt and recovery passed")
    } finally {
        executor.shutdownNow()
        runtime.close()
    }
}
