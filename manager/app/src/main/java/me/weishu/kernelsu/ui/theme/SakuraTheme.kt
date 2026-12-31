package me.weishu.kernelsu.ui.theme

import androidx.compose.material3.ColorScheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color

/**
 * YOJSU "sakura" palette: cherry-blossom pink surfaces, white cards and a light blue accent
 * picked from the character's hair. Selected whenever the key colour is [SeedArgb].
 */
object SakuraColors {
    /** ARGB key colour that turns on the sakura scheme. */
    const val SeedArgb: Int = 0xFFE85A8A.toInt()
}

/** True while the Material tree draws the sakura page background (not COUI, no wallpaper). */
val LocalSakuraBackground = staticCompositionLocalOf { false }

private val SakuraLightScheme = lightColorScheme(
    primary = Color(0xFFE85A8A),
    onPrimary = Color(0xFFFFFFFF),
    primaryContainer = Color(0xFFFFD8E5),
    onPrimaryContainer = Color(0xFF4A0D28),
    inversePrimary = Color(0xFFFFB1CB),
    secondary = Color(0xFFD97A9B),
    onSecondary = Color(0xFFFFFFFF),
    secondaryContainer = Color(0xFFFFE1EA),
    onSecondaryContainer = Color(0xFF4B1129),
    tertiary = Color(0xFF7FA5E0),
    onTertiary = Color(0xFFFFFFFF),
    tertiaryContainer = Color(0xFFD7E4FF),
    onTertiaryContainer = Color(0xFF15315C),
    error = Color(0xFFBA1A1A),
    onError = Color(0xFFFFFFFF),
    errorContainer = Color(0xFFFFDAD6),
    onErrorContainer = Color(0xFF410002),
    background = Color(0xFFFFF4F8),
    onBackground = Color(0xFF3E2A32),
    surface = Color(0xFFFFF8FA),
    onSurface = Color(0xFF3E2A32),
    surfaceVariant = Color(0xFFFFDCE7),
    onSurfaceVariant = Color(0xFF6E4A57),
    outline = Color(0xFFB98A99),
    outlineVariant = Color(0xFFF0CBD8),
    scrim = Color(0xFF000000),
    inverseSurface = Color(0xFF3E2A32),
    inverseOnSurface = Color(0xFFFFEDF2),
    surfaceDim = Color(0xFFF2D9E1),
    surfaceBright = Color(0xFFFFFFFF),
    surfaceContainerLowest = Color(0xFFFFFFFF),
    surfaceContainerLow = Color(0xFFFFF3F7),
    surfaceContainer = Color(0xFFFFEDF3),
    surfaceContainerHigh = Color(0xFFFFE6EE),
    surfaceContainerHighest = Color(0xFFFFDFE9),
)

private val SakuraDarkScheme = darkColorScheme(
    primary = Color(0xFFFFB1CB),
    onPrimary = Color(0xFF57112D),
    primaryContainer = Color(0xFF7E2948),
    onPrimaryContainer = Color(0xFFFFD8E5),
    inversePrimary = Color(0xFFE85A8A),
    secondary = Color(0xFFF0B4C8),
    onSecondary = Color(0xFF4A1127),
    secondaryContainer = Color(0xFF63283C),
    onSecondaryContainer = Color(0xFFFFD8E5),
    tertiary = Color(0xFFA8C7F5),
    onTertiary = Color(0xFF0E2E5A),
    tertiaryContainer = Color(0xFF2D4A78),
    onTertiaryContainer = Color(0xFFD7E4FF),
    error = Color(0xFFFFB4AB),
    onError = Color(0xFF690005),
    errorContainer = Color(0xFF93000A),
    onErrorContainer = Color(0xFFFFDAD6),
    background = Color(0xFF1F1418),
    onBackground = Color(0xFFF7DDE5),
    surface = Color(0xFF1F1418),
    onSurface = Color(0xFFF7DDE5),
    surfaceVariant = Color(0xFF573C48),
    onSurfaceVariant = Color(0xFFDBBEC9),
    outline = Color(0xFFA58896),
    outlineVariant = Color(0xFF573C48),
    scrim = Color(0xFF000000),
    inverseSurface = Color(0xFFF7DDE5),
    inverseOnSurface = Color(0xFF3E2A32),
    surfaceDim = Color(0xFF1F1418),
    surfaceBright = Color(0xFF49353D),
    surfaceContainerLowest = Color(0xFF190E12),
    surfaceContainerLow = Color(0xFF26191F),
    surfaceContainer = Color(0xFF2B1C22),
    surfaceContainerHigh = Color(0xFF36262D),
    surfaceContainerHighest = Color(0xFF413038),
)

/** The sakura scheme for the current darkness; AMOLED squeezes the dark surfaces to black. */
fun sakuraColorScheme(dark: Boolean, amoled: Boolean): ColorScheme {
    val scheme = if (dark) SakuraDarkScheme else SakuraLightScheme
    if (!dark || !amoled) return scheme
    return scheme.copy(
        background = Color.Black,
        surface = Color.Black,
        surfaceDim = Color.Black,
        surfaceContainerLowest = Color.Black,
        surfaceContainerLow = Color(0xFF1F1418),
        surfaceContainer = Color(0xFF1F1418),
    )
}
