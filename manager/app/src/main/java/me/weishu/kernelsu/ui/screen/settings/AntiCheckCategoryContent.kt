package me.weishu.kernelsu.ui.screen.settings

import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.Security
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import me.weishu.kernelsu.R
import me.weishu.kernelsu.ui.component.settings.SettingsColumn
import me.weishu.kernelsu.ui.component.settings.SettingsItem
import me.weishu.kernelsu.ui.navigation3.LocalNavigator
import me.weishu.kernelsu.ui.navigation3.Route

/** The 防查 hub. More anti-check features can be appended to this list later. */
@Composable
internal fun AntiCheckCategoryContent() {
    val navigator = LocalNavigator.current
    val hookEnv = stringResource(R.string.anticheck_hook_env)

    SettingsColumn(
        modifier = Modifier.padding(start = 16.dp, end = 16.dp, bottom = 13.dp),
        content = listOf {
            SettingsItem(
                onClick = { navigator.push(Route.AntiCheckHook) },
                headlineContent = { Text(hookEnv) },
                supportingContent = { Text(stringResource(R.string.anticheck_hook_env_summary)) },
                leadingContent = { Icon(Icons.Filled.Security, hookEnv) },
                trailingContent = { Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null) },
            )
        },
    )
}
