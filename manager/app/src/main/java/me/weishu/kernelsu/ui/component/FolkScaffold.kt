package me.weishu.kernelsu.ui.component

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import com.itos.coui.layout.Scaffold as CouiScaffold
import me.weishu.kernelsu.data.model.UiSkin
import me.weishu.kernelsu.ui.LocalUiSkin
import me.weishu.kernelsu.ui.theme.LocalSakuraBackground

/**
 * Window-level scaffold of the main screen. The skin only decides which scaffold draws the frame,
 * so the bar and pager content stay shared.
 *
 * On the default sakura theme the window paints a faint dotted pattern behind the page, matching
 * the cherry-blossom look of the manager artwork.
 */
@Composable
fun FolkScaffold(
    containerColor: Color,
    bottomBar: @Composable () -> Unit = {},
    content: @Composable (PaddingValues) -> Unit,
) {
    if (LocalUiSkin.current == UiSkin.COUI) {
        CouiScaffold(
            bottomBar = bottomBar,
            containerColor = containerColor,
            content = content,
        )
    } else if (LocalSakuraBackground.current) {
        val dotColor = MaterialTheme.colorScheme.primary.copy(alpha = 0.10f)
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(containerColor)
                .drawBehind {
                    val step = 24.dp.toPx()
                    val radius = 1.5.dp.toPx()
                    var row = 0
                    var y = step / 2f
                    while (y < size.height) {
                        var x = if (row % 2 == 0) step / 2f else step
                        while (x < size.width) {
                            drawCircle(dotColor, radius, Offset(x, y))
                            x += step
                        }
                        y += step
                        row++
                    }
                },
        ) {
            Scaffold(
                bottomBar = bottomBar,
                containerColor = Color.Transparent,
                content = content,
            )
        }
    } else {
        Scaffold(
            bottomBar = bottomBar,
            containerColor = containerColor,
            content = content,
        )
    }
}
