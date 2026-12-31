package me.weishu.kernelsu.ui.screen.anticheck

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Apps
import androidx.compose.material.icons.filled.Security
import androidx.compose.material.icons.filled.SystemUpdateAlt
import androidx.compose.material3.Icon
import androidx.compose.material3.LargeFlexibleTopAppBar
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.material3.rememberTopAppBarState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.launch
import me.weishu.kernelsu.R
import me.weishu.kernelsu.ui.component.material.ExpressiveScaffold
import me.weishu.kernelsu.ui.component.material.TopBarBackButton
import me.weishu.kernelsu.ui.component.material.expressiveTopAppBarColors
import me.weishu.kernelsu.ui.component.settings.SettingsColumn
import me.weishu.kernelsu.ui.component.settings.SettingsItem
import me.weishu.kernelsu.ui.component.settings.SettingsSwitch
import me.weishu.kernelsu.ui.navigation3.LocalNavigator
import me.weishu.kernelsu.ui.util.HookEnvManager

@Composable
fun AntiCheckHookScreen() {
    val navigator = LocalNavigator.current
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val scrollBehavior = TopAppBarDefaults.exitUntilCollapsedScrollBehavior(rememberTopAppBarState())

    var status by remember { mutableStateOf(HookEnvManager.HookEnvStatus.EMPTY) }
    var busy by remember { mutableStateOf(false) }
    var message by remember { mutableStateOf<String?>(null) }

    val switchDone = stringResource(R.string.anticheck_switch_done)
    val switchFailed = stringResource(R.string.anticheck_switch_failed)
    val deployDone = stringResource(R.string.anticheck_deploy_done)
    val deployFailed = stringResource(R.string.anticheck_deploy_failed)

    fun reload() {
        scope.launch {
            var current = runCatching { HookEnvManager.readStatus() }
                .getOrDefault(HookEnvManager.HookEnvStatus.EMPTY)
            if (!current.deployed) {
                // First open (or after an update from the old flashed module) migrates the
                // payload into the manager-owned directory used by the built-in engine.
                runCatching { HookEnvManager.deploy(context).getOrThrow() }
                current = runCatching { HookEnvManager.readStatus() }
                    .getOrDefault(HookEnvManager.HookEnvStatus.EMPTY)
            }
            status = current
        }
    }

    LaunchedEffect(Unit) { reload() }

    ExpressiveScaffold(
        topBar = {
            LargeFlexibleTopAppBar(
                title = { Text(stringResource(R.string.anticheck_hook_env)) },
                navigationIcon = { TopBarBackButton(onClick = { navigator.pop() }) },
                colors = expressiveTopAppBarColors(),
                scrollBehavior = scrollBehavior,
            )
        },
    ) { innerPadding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding)
                .nestedScroll(scrollBehavior.nestedScrollConnection)
                .verticalScroll(rememberScrollState())
                .padding(vertical = 8.dp),
        ) {
            SettingsColumn(
                modifier = Modifier.padding(start = 16.dp, end = 16.dp, bottom = 13.dp),
                content = listOf(
                    {
                        SettingsSwitch(
                            icon = Icons.Filled.Security,
                            title = stringResource(R.string.anticheck_switch_title),
                            summary = stringResource(
                                if (status.deployed) R.string.anticheck_switch_summary
                                else R.string.anticheck_switch_summary_undeployed
                            ),
                            checked = status.enabled,
                            enabled = !busy,
                            onCheckedChange = { checked ->
                                if (!busy) {
                                    busy = true
                                    scope.launch {
                                        val ok = runCatching {
                                            if (checked && !status.deployed) {
                                                HookEnvManager.deploy(context).getOrThrow()
                                            }
                                            HookEnvManager.setEnabled(checked)
                                        }.getOrDefault(false)
                                        message = if (ok) switchDone else switchFailed
                                        status = runCatching { HookEnvManager.readStatus() }
                                            .getOrDefault(HookEnvManager.HookEnvStatus.EMPTY)
                                        busy = false
                                    }
                                }
                            },
                        )
                    },
                    {
                        SettingsItem(
                            onClick = {
                                if (!busy) {
                                    busy = true
                                    scope.launch {
                                        val result = HookEnvManager.deploy(context)
                                        message = result.fold(
                                            onSuccess = { deployDone },
                                            onFailure = { it.message ?: deployFailed },
                                        )
                                        status = runCatching { HookEnvManager.readStatus() }
                                            .getOrDefault(HookEnvManager.HookEnvStatus.EMPTY)
                                        busy = false
                                    }
                                }
                            },
                            enabled = !busy,
                            headlineContent = { Text(stringResource(R.string.anticheck_deploy)) },
                            supportingContent = {
                                Text(
                                    stringResource(
                                        if (status.deployed) R.string.anticheck_deployed
                                        else R.string.anticheck_not_deployed
                                    )
                                )
                            },
                            leadingContent = { Icon(Icons.Filled.SystemUpdateAlt, null) },
                        )
                    },
                ),
            )

            SettingsColumn(
                title = stringResource(R.string.anticheck_apps_title),
                modifier = Modifier.padding(start = 16.dp, end = 16.dp, bottom = 13.dp),
                content = status.apps.map { app ->
                    {
                        SettingsItem(
                            headlineContent = { Text(appLabel(app.packageName)) },
                            supportingContent = {
                                Text(
                                    stringResource(
                                        when {
                                            app.running -> R.string.anticheck_app_running
                                            app.enabled -> R.string.anticheck_app_enabled_idle
                                            else -> R.string.anticheck_app_off
                                        }
                                    )
                                )
                            },
                            leadingContent = { Icon(Icons.Filled.Apps, null) },
                        )
                    }
                },
            )

            message?.let { text ->
                SettingsColumn(
                    modifier = Modifier.padding(start = 16.dp, end = 16.dp, bottom = 13.dp),
                    content = listOf {
                        SettingsItem(headlineContent = { Text(text) })
                    },
                )
            }

            Spacer(Modifier.height(8.dp))
        }
    }
}

private fun appLabel(pkg: String): String = when (pkg) {
    "com.xouo.check" -> "XQCheck"
    "com.maple.detect" -> "Maple Detect"
    "com.chunqiunativecheck" -> "Chunqiu Native Check"
    "com.eltavine.duckdetector" -> "Duck Detector"
    else -> pkg
}
