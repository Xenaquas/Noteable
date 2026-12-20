package com.example.digital_memory

/**
 * Pure Kotlin fail-closed lifecycle and epoch guard for Android FLAG_SECURE.
 *
 * Rules:
 * - Starts fail-closed (secure = true, resumed = false, hasFocus = false).
 * - Any pause, stop, or focus-loss transition immediately forces secure = true.
 * - Resume or focus-gain does NOT clear FLAG_SECURE on its own; Dart must
 *   re-confirm a safe foreground state after transition.
 * - Out-of-order / stale requests (epoch < lastEpoch) are ignored and return
 *   the current retained secure state.
 * - A clear request (secure = false) may ONLY clear FLAG_SECURE when the
 *   activity is both resumed AND holds window focus. Otherwise FLAG_SECURE is
 *   retained and `true` is returned so Dart never assumes an uncleared window
 *   is unprotected.
 */
class CaptureProtectionGuard {
    var resumed: Boolean = false
        private set
    var hasFocus: Boolean = false
        private set
    var isSecure: Boolean = true
        private set
    var lastEpoch: Long = 0L
        private set

    fun onPause(): Boolean {
        resumed = false
        isSecure = true
        return true
    }

    fun onStop(): Boolean {
        resumed = false
        hasFocus = false
        isSecure = true
        return true
    }

    fun onResume(): Boolean {
        resumed = true
        // Fail-closed: remain secure until Flutter explicitly re-confirms.
        return isSecure
    }

    fun onWindowFocusChanged(focused: Boolean): Boolean {
        hasFocus = focused
        if (!focused) {
            isSecure = true
        }
        return isSecure
    }

    /**
     * Evaluates a capture-protection request from Flutter.
     *
     * @param requestedSecure true to enforce FLAG_SECURE, false to request clear.
     * @param epoch optional monotonic sequence number from Dart. When null,
     *   treated as `lastEpoch + 1` for backward compatibility while still
     *   enforcing lifecycle checks.
     * @return the effective FLAG_SECURE state that MUST be applied/reported.
     */
    fun applyRequest(requestedSecure: Boolean, epoch: Long?): Boolean {
        val effectiveEpoch = epoch ?: (lastEpoch + 1L)
        if (effectiveEpoch < lastEpoch) {
            // Stale out-of-order request: retain current state without clearing.
            return isSecure
        }
        lastEpoch = effectiveEpoch
        if (requestedSecure) {
            isSecure = true
            return true
        }
        return if (resumed && hasFocus) {
            isSecure = false
            false
        } else {
            // Fail-closed: retain FLAG_SECURE while paused, stopped, or unfocused.
            isSecure = true
            true
        }
    }
}
