package probe

import androidx.compose.animation.animateColorAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.focusable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicText
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.blur
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.key.*
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Window
import androidx.compose.ui.window.application
import androidx.compose.ui.window.rememberWindowState
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

private val accents = listOf(Color(0xFF6657C8), Color(0xFF217F83), Color(0xFFB75F62))
private val panel = RoundedCornerShape(20.dp)

fun main() = application {
    val player = remember { Mpv(System.getenv("OHM_PROBE_MPV"), System.getenv("OHM_PROBE_AUDIO")) }
    Window(
        onCloseRequest = { player.close(); exitApplication() },
        state = rememberWindowState(width = 1100.dp, height = 730.dp),
        title = "OhMyMusic · Compose Probe"
    ) {
        Probe(player)
    }
}

@Composable
private fun Probe(player: Mpv) {
    var cover by remember { mutableIntStateOf(0) }
    var light by remember { mutableStateOf(false) }
    var glass by remember { mutableStateOf(true) }
    var queue by remember { mutableStateOf(false) }
    var playback by remember { mutableStateOf("Ready for test playback") }
    val list = rememberLazyListState()
    val scope = rememberCoroutineScope()
    val contentFocus = remember { FocusRequester() }
    val accent by animateColorAsState(accents[cover])
    val ink = if (light) Color(0xFF231E37) else Color(0xFFF6F1FF)
    val muted = ink.copy(alpha = 0.65f)
    val base = if (light) Color(0xFFF3EEF7) else Color(0xFF141320)
    val surface = if (light) Color(0xA8FFFFFF) else Color(0x80312B48)
    val toggle = {
        scope.launch {
            runCatching { withContext(Dispatchers.IO) { player.toggle() } }
                .onFailure { playback = it.message ?: "Playback failed" }
        }
    }
    val seek = {
        scope.launch {
            runCatching { withContext(Dispatchers.IO) { player.seek() } }
                .onFailure { playback = it.message ?: "Seek failed" }
        }
    }

    LaunchedEffect(player) {
        contentFocus.requestFocus()
        if (System.getenv("OHM_PROBE_AUTOPLAY") == "1") toggle()
        var previous = ""
        while (true) {
            delay(300)
            runCatching { withContext(Dispatchers.IO) { player.status() } }
                .onSuccess { state ->
                    if (state != "Ready for test playback" || playback.startsWith("Ready")) playback = state
                    val mode = state.substringBefore("  ·")
                    if (mode != previous) {
                        println("PROBE_AUDIO $state")
                        previous = mode
                    }
                }
                .onFailure { playback = it.message ?: "Playback failed" }
        }
    }

    Box(
        Modifier.fillMaxSize().background(base).onPreviewKeyEvent { event ->
            if (event.type != KeyEventType.KeyDown) return@onPreviewKeyEvent false
            when (event.key) {
                Key.Spacebar -> { toggle(); true }
                Key.DirectionRight -> { seek(); true }
                Key.F2 -> { cover = (cover + 1) % accents.size; true }
                Key.F3 -> { light = !light; true }
                Key.F4 -> { queue = !queue; true }
                Key.F6 -> { scope.launch { list.animateScrollToItem(list.firstVisibleItemIndex + 50) }; true }
                else -> false
            }
        }.focusRequester(contentFocus).focusable()
    ) {
        if (glass) Box(
            Modifier.fillMaxSize().blur(54.dp).background(
                Brush.radialGradient(listOf(accent.copy(alpha = 0.60f), Color.Transparent), radius = 950f)
            )
        )
        Column(Modifier.fillMaxSize().padding(26.dp), verticalArrangement = Arrangement.spacedBy(18.dp)) {
            Row(Modifier.weight(1f), horizontalArrangement = Arrangement.spacedBy(18.dp)) {
                Column(Modifier.width(158.dp).fillMaxHeight().background(surface, panel).padding(19.dp)) {
                    Label("OhMyMusic", ink, 18, true)
                    Spacer(Modifier.height(30.dp))
                    Label("Local library", ink, 14, true)
                    Spacer(Modifier.height(8.dp))
                    Label("10,000 test tracks", muted, 12)
                }
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Row(
                        Modifier.fillMaxWidth().background(
                            Brush.horizontalGradient(listOf(accent, accent.copy(alpha = 0.32f))), panel
                        ).padding(20.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Box(
                            Modifier.size(92.dp).background(
                                Brush.radialGradient(listOf(Color.White.copy(alpha = 0.6f), accent, Color(0xFF151529))),
                                RoundedCornerShape(15.dp)
                            )
                        )
                        Column(Modifier.padding(start = 18.dp)) {
                            Label("Listening room", Color.White, 28, true)
                            Spacer(Modifier.height(8.dp))
                            Label("Local playback and rendering probe", Color.White.copy(alpha = 0.76f), 13)
                        }
                    }
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Control("Cover  F2", ink, surface) { cover = (cover + 1) % accents.size }
                        Control("Theme  F3", ink, surface) { light = !light }
                        Control("Queue  F4", ink, surface) { queue = !queue }
                        Control(if (glass) "Glass on" else "Glass off", ink, surface) { glass = !glass }
                    }
                    LazyColumn(Modifier.fillMaxWidth().weight(1f).background(surface, panel).padding(10.dp), state = list) {
                        items(10_000) { index ->
                            Row(
                                Modifier.fillMaxWidth().height(39.dp).padding(horizontal = 12.dp),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Label((index + 1).toString().padStart(3, '0'), muted, 12)
                                Column(Modifier.padding(start = 16.dp).weight(1f)) {
                                    Label(if (index == 0) "Local audio fixture" else "Reference track ${index + 1}", ink, 14)
                                }
                                Label(if (index == 0) "WAV" else "Demo", muted, 12)
                            }
                        }
                    }
                }
                if (queue) Column(
                    Modifier.width(160.dp).fillMaxHeight().background(surface, panel).padding(18.dp)
                ) {
                    Label("Play queue", ink, 16, true)
                    Spacer(Modifier.height(15.dp))
                    Label("Local audio fixture", muted, 12)
                }
            }
            Row(
                Modifier.fillMaxWidth().background(surface, panel).border(1.dp, ink.copy(alpha = 0.08f), panel)
                    .padding(14.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(9.dp)
            ) {
                Control("Play / pause", Color.White, accent) { toggle() }
                Control("+5 s", ink, surface) { seek() }
                Label(playback, ink, 13)
            }
        }
    }
}

@Composable
private fun Control(text: String, ink: Color, fill: Color, act: () -> Unit) {
    val shape = RoundedCornerShape(10.dp)
    Box(Modifier.background(fill, shape).clickable(onClick = act).padding(horizontal = 12.dp, vertical = 9.dp)) {
        Label(text, ink, 13, true)
    }
}

@Composable
private fun Label(text: String, ink: Color, size: Int, strong: Boolean = false) {
    BasicText(text, style = TextStyle(color = ink, fontSize = size.sp, fontWeight = if (strong) FontWeight.SemiBold else FontWeight.Normal))
}
