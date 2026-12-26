package probe

import org.json.JSONArray
import org.json.JSONObject
import java.io.RandomAccessFile
import java.nio.file.Files
import java.nio.file.Path
import java.util.UUID

class Mpv(private val executable: String?, private val fixture: String?) : AutoCloseable {
    private val pipe = "\\\\.\\pipe\\ohmymusic-probe-${UUID.randomUUID()}"
    private var process: Process? = null
    private var stream: RandomAccessFile? = null
    private var requestId = 0
    private var loaded = false

    @Synchronized
    fun toggle() {
        if (!loaded) {
            val path = requireNotNull(fixture) { "Set OHM_PROBE_AUDIO" }
            require(Files.isRegularFile(Path.of(path))) { "Test audio is missing" }
            connect()
            command("loadfile", path)
            loaded = true
        } else {
            command("cycle", "pause")
        }
    }

    @Synchronized
    fun seek() {
        if (loaded) command("seek", 5, "relative")
    }

    @Synchronized
    fun status(): String {
        if (!loaded) return "Ready for test playback"
        check(process?.isAlive == true) { "mpv exited" }
        if (command("get_property", "idle-active") == true) {
            loaded = false
            return "Playback ended"
        }
        val position = (command("get_property", "time-pos") as? Number)?.toDouble() ?: 0.0
        val paused = command("get_property", "pause") == true
        val backend = command("get_property", "current-ao") ?: "opening"
        return "%s  ·  %.1f s  ·  %s".format(if (paused) "Paused" else "Playing", position, backend)
    }

    private fun connect() {
        if (stream != null) return
        val path = requireNotNull(executable) { "Set OHM_PROBE_MPV" }
        val child = ProcessBuilder(
            path, "--no-config", "--idle=yes", "--no-video", "--audio-fallback-to-null=no",
            "--volume=15", "--no-terminal", "--input-ipc-server=$pipe"
        ).redirectOutput(ProcessBuilder.Redirect.DISCARD)
            .redirectError(ProcessBuilder.Redirect.DISCARD)
            .start()
        process = child
        repeat(60) {
            check(child.isAlive) { "mpv exited before opening IPC" }
            try {
                stream = RandomAccessFile(pipe, "rw")
                return
            } catch (_: java.io.FileNotFoundException) {
                Thread.sleep(50)
            }
        }
        close()
        error("mpv IPC did not become ready")
    }

    private fun command(vararg parts: Any): Any? {
        val connection = checkNotNull(stream)
        val id = ++requestId
        val request = JSONObject().put("command", JSONArray(parts.toList())).put("request_id", id)
        connection.write((request.toString() + "\n").toByteArray(Charsets.UTF_8))
        while (true) {
            val line = connection.readLine() ?: error("mpv IPC closed")
            val reply = JSONObject(line)
            if (reply.optInt("request_id", -1) != id) continue
            val result = reply.getString("error")
            if (result == "property unavailable") return null
            check(result == "success") { "mpv: $result" }
            return reply.opt("data")?.takeUnless { it == JSONObject.NULL }
        }
    }

    @Synchronized
    override fun close() {
        process?.destroy()
        stream?.close()
        stream = null
        process = null
        loaded = false
    }
}
