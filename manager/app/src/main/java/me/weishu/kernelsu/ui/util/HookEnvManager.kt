package me.weishu.kernelsu.ui.util

import android.content.Context
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream

/**
 * Embedded "Hook 环境" feature, ported from the xqguard Zygisk module.
 *
 * The payload ships in the manager's assets; enabling the feature deploys it as a normal module
 * through ksud (so the Zygisk engine loads it at boot) and writes the runtime switch files the
 * native hook reads from each detector app's data directory. Nothing has to be flashed by hand.
 */
object HookEnvManager {
    private const val MODULE_ID = "xqguard"
    private const val MODULE_DIR = "/data/adb/modules/$MODULE_ID"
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

    /** Installs or refreshes the embedded module through ksud; the zygote picks it up next boot. */
    suspend fun deploy(context: Context): Result<Unit> = withContext(Dispatchers.IO) {
        runCatching {
            val zip = File(context.cacheDir, "yojsu-hook-env.zip")
            ZipOutputStream(zip.outputStream().buffered()).use { stream ->
                MODULE_FILES.forEach { path ->
                    val bytes = context.assets.open("$ASSET_ROOT/$path").use { it.readBytes() }
                    stream.putNextEntry(ZipEntry(path))
                    stream.write(bytes)
                    stream.closeEntry()
                }
            }
            val result = execKsudResult("module install ${zip.absolutePath.shellQuote()}")
            if (!result.isSuccess) {
                error(
                    result.err.joinToString("\n")
                        .ifBlank { result.out.joinToString("\n") }
                        .ifBlank { "module install failed: exit ${result.code}" }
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

    /** Runs the module's own status scripts and merges their key=value output. */
    suspend fun readStatus(): HookEnvStatus = withContext(Dispatchers.IO) {
        val script = """
            echo '##deployed'
            [ -f $MODULE_DIR/module.prop ] && echo 1 || echo 0
            for s in status maple_status chunqiu_status duck_status; do
              echo "##${'$'}s"
              [ -f $MODULE_DIR/webroot/"${'$'}s".sh ] && sh $MODULE_DIR/webroot/"${'$'}s".sh 2>/dev/null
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
