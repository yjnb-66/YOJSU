package me.weishu.kernelsu.ui.component

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.Scaffold
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import com.itos.coui.layout.Scaffold as CouiScaffold
import me.weishu.kernelsu.R
import me.weishu.kernelsu.data.model.UiSkin
import me.weishu.kernelsu.ui.LocalUiSkin
import me.weishu.kernelsu.ui.theme.LocalSakuraBackground

/**
 * Window-level scaffold of the main screen. The skin only decides which scaffold draws the frame,
 * so the bar and pager content stay shared.
 *
 * On the default sakura theme the window paints the cherry-blossom illustration behind the page,
 * with a soft white veil so cards and labels stay readable.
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
        Box(modifier = Modifier.fillMaxSize().background(containerColor)) {
            Image(
                painter = painterResource(R.drawable.sakura_page_bg),
                contentDescription = null,
                contentScale = ContentScale.Crop,
                modifier = Modifier.matchParentSize(),
            )
            Box(
                modifier = Modifier
                    .matchParentSize()
                    .background(Color.White.copy(alpha = 0.55f)),
            )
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
