package me.weishu.kernelsu.data.model

/**
 * Tokens persisted under the `support_links_style` preference key.
 *
 * The bottom card of the home screen can present several shapes; the token decides which one, so
 * the preference maps onto the same card across restarts. Unknown or legacy tokens fall back to
 * [YOJSU] instead of failing. [supported] is the single source of truth the settings dropdown
 * iterates, so a new shape is added by extending this object alone.
 */
object SupportLinksStyle {
    /** The YOJSU introduction card, the default. */
    const val YOJSU = "yojsu"

    /** The upstream KernelSU pair: a donation row and a KernelSU documentation row. */
    const val LEGACY = "kernelsu"

    /** A single card whose title, subtitle and link are entered by the user. */
    const val CUSTOM = "custom"

    /** Draw nothing at the bottom of the home screen. */
    const val HIDDEN = "hidden"

    /** Style used when the preference is missing or holds an unsupported token. */
    const val DEFAULT = YOJSU

    /** Normalise a stored value to a supported token. */
    fun fromValue(value: String?): String = when (value) {
        LEGACY -> LEGACY
        CUSTOM -> CUSTOM
        HIDDEN -> HIDDEN
        YOJSU -> YOJSU
        else -> DEFAULT
    }

    /** Every supported token, in display order. */
    val supported: List<String> = listOf(YOJSU, LEGACY, CUSTOM, HIDDEN)
}
