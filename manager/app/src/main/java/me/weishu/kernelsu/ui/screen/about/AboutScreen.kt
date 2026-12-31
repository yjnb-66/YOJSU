package me.weishu.kernelsu.ui.screen.about

import androidx.compose.runtime.Composable
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.res.stringResource
import androidx.lifecycle.compose.dropUnlessResumed
import me.weishu.kernelsu.BuildConfig
import me.weishu.kernelsu.R
import me.weishu.kernelsu.data.model.UiSkin
import me.weishu.kernelsu.ui.LocalUiSkin
import me.weishu.kernelsu.ui.navigation3.LocalNavigator

@Composable
fun AboutScreen(onShowGuide: () -> Unit) {
    val navigator = LocalNavigator.current
    val uriHandler = LocalUriHandler.current
    val authorLabel = stringResource(R.string.author_kuaishou)
    val authorUrl = stringResource(R.string.author_kuaishou_url)
    val state = AboutUiState(
        title = stringResource(R.string.about),
        appName = stringResource(R.string.app_name),
        versionName = BuildConfig.VERSION_NAME,
        links = listOf(LinkInfo(authorLabel, authorUrl)),
    )
    val actions = AboutScreenActions(
        onBack = dropUnlessResumed { navigator.pop() },
        onOpenLink = uriHandler::openUri,
        onShowGuide = onShowGuide,
    )

    if (LocalUiSkin.current == UiSkin.COUI) {
        AboutScreenCoui(state, actions)
    } else {
        AboutScreenMaterial(state, actions)
    }
}
