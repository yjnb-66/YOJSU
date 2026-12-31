package me.weishu.kernelsu.ui.util

import android.content.Context
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File

/**
 * Built-in "Hook 环境" feature, ported from the xqguard Zygisk module.
 *
 * The payload ships in the manager's assets and is staged in a manager-owned directory, not in
 * the KernelSU module tree: the built-in FolkZygisk engine loads the library directly, so nothing
 * appears in the module list. The feature writes the runtime switch files the native hook reads
 * from each detector app's data directory.
 */
object HookEnvManager {
    private const val HOOK_DIR = "/data/adb/ksu/hookenv"
    private const val ASSET_ROOT = "xqguard"

    private val MODULE_FILES = listOf(
        "module.prop",
        "service.sh",
        "customize.sh",
        "uninstall.sh",
        "ksud_compat.sh",
        "auto_detect.sh",
        "webroot/status.sh",
        "webroot/toggle.sh",
        "webroot/maple_status.sh",
        "webroot/chunqiu_status.sh",
        "webroot/duck_status.sh",
        "zygisk/arm64-v8a.so",
    )

    private val TARGET_PACKAGES = listOf(
        "com.xouo.check",
        "com.maple.detect",
        "com.chunqiunativecheck",
        "com.eltavine.duckdetector",
    )

    data class AppStatus(
        val packageName: String,
        val enabled: Boolean,
        val running: Boolean,
        val loaded: Boolean,
    )

    data class HookEnvStatus(
        val deployed: Boolean,
        val enabled: Boolean,
        val apps: List<AppStatus>,
    ) {
        companion object {
            val EMPTY = HookEnvStatus(
                deployed = false,
                enabled = false,
                apps = listOf(
                    AppStatus("com.xouo.check", false, false, false),
                    AppStatus("com.maple.detect", false, false, false),
                    AppStatus("com.chunqiunativecheck", false, false, false),
                    AppStatus("com.eltavine.duckdetector", false, false, false),
                ),
            )
        }
    }

    private fun String.shellQuote(): String = "'" + replace("'", "'\\''") + "'"

    private suspend fun runRoot(script: String): List<String> {
        val shell = awaitRootShell()
        val out = ArrayList<String>()
        val err = ArrayList<String>()
        val result = shell.newJob().add(script).to(out, err).exec()
        if (!result.isSuccess && out.isEmpty()) {
            error(err.joinToString("\n").ifBlank { "exit ${result.code}" })
        }
        return out
    }

    /** Stages the payload for the built-in Zygisk engine and enables that engine for the next boot. */
    suspend fun deploy(context: Context): Result<Unit> = withContext(Dispatchers.IO) {
        runCatching {
            val stage = File(context.cacheDir, "hookenv-stage")
            stage.deleteRecursively()
            MODULE_FILES.forEach { path ->
                val target = File(stage, path)
                target.parentFile?.mkdirs()
                context.assets.open("$ASSET_ROOT/$path").use { input ->
                    target.outputStream().use { output -> input.copyTo(output) }
                }
            }

            val from = stage.absolutePath.shellQuote()
            val hook = HOOK_DIR.shellQuote()
            val script = """
                set -e
                rm -rf $hook
                mkdir -p $hook/zygisk $hook/webroot
                chmod 755 $hook $hook/zygisk $hook/webroot
                cp -f $from/*.sh $hook/
                cp -f $from/module.prop $hook/module.prop
                cp -f $from/webroot/*.sh $hook/webroot/
                cp -f $from/zygisk/arm64-v8a.so $hook/zygisk/arm64-v8a.so
                chmod 755 $hook/*.sh $hook/webroot/*.sh
                chmod 644 $hook/module.prop $hook/zygisk/arm64-v8a.so
                chown -R 0:0 $hook
                if command -v toybox >/dev/null 2>&1; then
                  toybox chcon -R u:object_r:ksu_file:s0 $hook 2>/dev/null || true
                else
                  chcon -R u:object_r:ksu_file:s0 $hook 2>/dev/null || true
                fi
                rm -rf /data/adb/modules/xqguard /data/adb/modules_update/xqguard
                echo HOOK_DEPLOYED
            """.trimIndent()
            val lines = runRoot(script)
            check(lines.any { it.trim() == "HOOK_DEPLOYED" }) { "hook environment deploy failed" }
            var enable = execKsudResult("zygisk enable")
            if (!enable.isSuccess) {
                // The engine may not be installed yet on a fresh manager setup.
                execKsudResult("zygisk install-engine")
                enable = execKsudResult("zygisk enable")
            }
            if (!enable.isSuccess) {
                error(
                    enable.err.joinToString("\n")
                        .ifBlank { enable.out.joinToString("\n") }
                        .ifBlank { "zygisk enable failed: exit ${enable.code}" }
                )
            }
        }
    }

    /** Writes the runtime switch file into every detector app's data directory as root. */
    suspend fun setEnabled(enabled: Boolean): Boolean = withContext(Dispatchers.IO) {
        val value = if (enabled) "1" else "0"
        val pkgList = TARGET_PACKAGES.joinToString(" ") { it.shellQuote() }
        val script = """
            for p in $pkgList; do
              for d in /data/user/*/"${'$'}p"; do
                [ -d "${'$'}d" ] || continue
                [ -L "${'$'}d" ] && continue
                uid=${'$'}(stat -c %u "${'$'}d" 2>/dev/null)
                gid=${'$'}(stat -c %g "${'$'}d" 2>/dev/null)
                ctx=${'$'}(stat -c %C "${'$'}d" 2>/dev/null)
                tmp="${'$'}d/.xqguard_sw.tmp.$$"
                ( umask 077; printf '%s\n' $value > "${'$'}tmp" ) || continue
                chown "${'$'}uid:${'$'}gid" "${'$'}tmp" 2>/dev/null
                chmod 0600 "${'$'}tmp" 2>/dev/null
                if command -v toybox >/dev/null 2>&1; then
                  toybox chcon "${'$'}ctx" "${'$'}tmp" 2>/dev/null
                else
                  chcon "${'$'}ctx" "${'$'}tmp" 2>/dev/null
                fi
                mv -f "${'$'}tmp" "${'$'}d/.xqguard_sw" 2>/dev/null
              done
            done
            echo OK
        """.trimIndent()
        runCatching { runRoot(script).any { it.trim() == "OK" } }.getOrDefault(false)
    }

    /** Runs the status scripts staged with the payload and merges their key=value output. */
    suspend fun readStatus(): HookEnvStatus = withContext(Dispatchers.IO) {
        val script = """
            echo '##deployed'
            [ -f $HOOK_DIR/module.prop ] && echo 1 || echo 0
            for s in status maple_status chunqiu_status duck_status; do
              echo "##${'$'}s"
              [ -f $HOOK_DIR/webroot/"${'$'}s".sh ] && sh $HOOK_DIR/webroot/"${'$'}s".sh 2>/dev/null
            done
        """.trimIndent()
        val lines = runRoot(script)

        val sections = LinkedHashMap<String, MutableMap<String, String>>()
        var current = ""
        var deployed = false
        lines.forEach { line ->
            val trimmed = line.trim()
            when {
                trimmed.startsWith("##") -> {
                    current = trimmed.removePrefix("##")
                    sections.getOrPut(current) { LinkedHashMap() }
                }
                current == "deployed" -> {
                    if (trimmed == "1") deployed = true
                }
                trimmed.contains('=') -> {
                    val key = trimmed.substringBefore('=')
                    val value = trimmed.substringAfter('=')
                    sections.getOrPut(current) { LinkedHashMap() }[key] = value
                }
            }
        }

        fun map(name: String) = sections[name] ?: emptyMap()
        fun enabledOf(m: Map<String, String>, key: String) = m[key] == "1" || m[key] == "true"
        fun runningOf(m: Map<String, String>, key: String) = m[key] == "yes"

        val xq = map("status")
        val maple = map("maple_status")
        val chunqiu = map("chunqiu_status")
        val duck = map("duck_status")

        val apps = listOf(
            AppStatus(
                packageName = "com.xouo.check",
                enabled = enabledOf(xq, "ENABLED"),
                running = runningOf(xq, "RUN"),
                loaded = xq.containsKey("HB_KIND"),
            ),
            AppStatus(
                packageName = "com.maple.detect",
                enabled = enabledOf(maple, "MAPLE_ENABLED"),
                running = runningOf(maple, "MAPLE_RUN"),
                loaded = maple["MAPLE_LOADED"] == "1",
            ),
            AppStatus(
                packageName = "com.chunqiunativecheck",
                enabled = enabledOf(chunqiu, "CQ_ENABLED"),
                running = runningOf(chunqiu, "CQ_RUN"),
                loaded = chunqiu["CQ_LOADED"] == "1",
            ),
            AppStatus(
                packageName = "com.eltavine.duckdetector",
                enabled = enabledOf(duck, "DUCK_ENABLED"),
                running = runningOf(duck, "DUCK_RUN"),
                loaded = duck["DUCK_LOADED"] == "1",
            ),
        )

        HookEnvStatus(
            deployed = deployed,
            enabled = apps.any { it.enabled },
            apps = apps,
        )
    }
}
