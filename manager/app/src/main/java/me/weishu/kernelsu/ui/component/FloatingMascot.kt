package me.weishu.kernelsu.ui.component

import androidx.compose.foundation.Image
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.size
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.positionChange
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import me.weishu.kernelsu.R
import kotlin.math.roundToInt

/**
 * A draggable mascot floating above the manager. Tapping it opens a small note; dragging it moves
 * it anywhere inside the window bounds.
 */
@Composable
fun FloatingMascot(modifier: Modifier = Modifier) {
    var showDialog by remember { mutableStateOf(false) }
    BoxWithConstraints(modifier = modifier.fillMaxSize()) {
        val sizePx = with(LocalDensity.current) { 64.dp.toPx() }
        val maxX = (constraints.maxWidth - sizePx).coerceAtLeast(0f)
        val maxY = (constraints.maxHeight - sizePx).coerceAtLeast(0f)
        var x by rememberSaveable { mutableStateOf(maxX) }
        var y by rememberSaveable { mutableStateOf((maxY - sizePx * 2f).coerceAtLeast(0f)) }

        Image(
            painter = painterResource(R.drawable.floating_mascot),
            contentDescription = stringResource(R.string.floating_mascot_message),
            contentScale = ContentScale.Fit,
            modifier = Modifier
                .offset {
                    IntOffset(
                        x.coerceIn(0f, maxX).roundToInt(),
                        y.coerceIn(0f, maxY).roundToInt(),
                    )
                }
                .size(64.dp)
                .pointerInput(maxX, maxY) {
                    awaitEachGesture {
                        val down = awaitFirstDown(requireUnconsumed = false)
                        var dragging = false
                        var travelled = Offset.Zero
                        val slop = viewConfiguration.touchSlop
                        while (true) {
                            val event = awaitPointerEvent()
                            val change = event.changes.firstOrNull { it.id == down.id } ?: break
                            if (!change.pressed) break
                            val delta = change.positionChange()
                            travelled += delta
                            if (!dragging && travelled.getDistance() > slop) dragging = true
                            if (dragging) {
                                change.consume()
                                x = (x.coerceIn(0f, maxX) + delta.x).coerceIn(0f, maxX)
                                y = (y.coerceIn(0f, maxY) + delta.y).coerceIn(0f, maxY)
                            }
                        }
                        if (!dragging) showDialog = true
                    }
                },
        )
    }

    if (showDialog) {
        AlertDialog(
            onDismissRequest = { showDialog = false },
            confirmButton = {
                TextButton(onClick = { showDialog = false }) {
                    Text(stringResource(android.R.string.ok))
                }
            },
            text = { Text(stringResource(R.string.floating_mascot_message)) },
        )
    }
}
