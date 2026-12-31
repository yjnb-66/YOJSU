package me.weishu.kernelsu.ui.component

import androidx.compose.foundation.Image
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.positionChange
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringArrayResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.delay
import me.weishu.kernelsu.R
import kotlin.math.roundToInt

/**
 * A draggable mascot floating above the manager. Tapping it pops a small speech bubble just above
 * the icon with a random line; dragging it moves it anywhere inside the window bounds.
 */
@Composable
fun FloatingMascot(modifier: Modifier = Modifier) {
    val lines = stringArrayResource(R.array.floating_mascot_lines)
    var bubbleText by remember { mutableStateOf<String?>(null) }
    var tapCount by remember { mutableStateOf(0) }
    var bubbleSize by remember { mutableStateOf(IntSize.Zero) }

    LaunchedEffect(tapCount) {
        if (bubbleText != null) {
            delay(2600)
            bubbleText = null
        }
    }

    BoxWithConstraints(modifier = modifier.fillMaxSize()) {
        val sizePx = with(LocalDensity.current) { 64.dp.toPx() }
        val maxX = (constraints.maxWidth - sizePx).coerceAtLeast(0f)
        val maxY = (constraints.maxHeight - sizePx).coerceAtLeast(0f)
        var x by rememberSaveable { mutableStateOf(maxX) }
        var y by rememberSaveable { mutableStateOf((maxY - sizePx * 2f).coerceAtLeast(0f)) }

        val text = bubbleText
        if (text != null) {
            val gap = with(LocalDensity.current) { 8.dp.toPx() }
            val bubbleW = bubbleSize.width
            val bubbleH = bubbleSize.height
            val anchorX = x.coerceIn(0f, maxX)
            val anchorY = y.coerceIn(0f, maxY)
            val bubbleX = (anchorX + sizePx / 2f - bubbleW / 2f)
                .coerceIn(0f, (constraints.maxWidth - bubbleW).coerceAtLeast(0).toFloat())
            val aboveY = anchorY - bubbleH - gap
            val bubbleY = if (aboveY >= 0f) {
                aboveY
            } else {
                (anchorY + sizePx + gap)
                    .coerceAtMost((constraints.maxHeight - bubbleH).coerceAtLeast(0).toFloat())
            }
            Surface(
                modifier = Modifier
                    .offset { IntOffset(bubbleX.roundToInt(), bubbleY.roundToInt()) }
                    .onSizeChanged { bubbleSize = it }
                    .alpha(if (bubbleW > 0) 1f else 0f),
                shape = RoundedCornerShape(14.dp),
                color = MaterialTheme.colorScheme.primaryContainer,
                contentColor = MaterialTheme.colorScheme.onPrimaryContainer,
                shadowElevation = 6.dp,
            ) {
                Text(
                    text = text,
                    modifier = Modifier.padding(horizontal = 12.dp, vertical = 7.dp),
                    style = MaterialTheme.typography.bodyMedium,
                )
            }
        }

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
                        if (!dragging) {
                            bubbleText = lines.random()
                            tapCount++
                        }
                    }
                },
        )
    }
}
