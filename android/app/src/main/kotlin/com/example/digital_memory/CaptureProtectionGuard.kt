package com.example.digital_memory

/**
 * Pure Kotlin fail-closed lifecycle and epoch guard for Android FLAG_SECURE.
 *
 * Rules:
 * - Starts fail-closed (secure = true, resumed = false, hasFocus = false).
 * - Any pause, stop, or focus-loss transition immediately forces secure = true.
 * - Resume or focus-gain does NOT clear FLAG_SECURE on its own; Dart must
 *   re-confirm a safe foreground state after transition.
 * - Out-of-order or replayed clear requests (epoch <= lastEpoch) are ignored
 *   and return the current retained secure state.
 * - Any pause, stop, or focus-loss increments [lifecycleGeneration]. A clear
 *   request carrying an older generation is ignored even if the activity has
 *   since resumed and regained focus, preventing stale pre-pause clears from
 *   dropping FLAG_SECURE before Flutter re-confirms post-focus state.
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
    var lifecycleGeneration: Long = 0L
        private set

    fun onPause(): Boolean {
        resumed = false
        lifecycleGeneration += 1L
        isSecure = true
        return true
    }

    fun onStop(): Boolean {
        resumed = false
        hasFocus = false
        lifecycleGeneration += 1L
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
            lifecycleGeneration += 1L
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
     * @param generation optional [lifecycleGeneration] echoed back by Dart.
     *   Clear requests from an earlier generation are rejected.
     * @return the effective FLAG_SECURE state that MUST be applied/reported.
     */
    fun applyRequest(
        requestedSecure: Boolean,
        epoch: Long?,
        generation: Long? = null,
    ): Boolean {
        if (requestedSecure) {
            if (epoch == null) {
                lastEpoch += 1L
            } else if (epoch > lastEpoch) {
                lastEpoch = epoch
            }
            // Fail-closed: always honor secure = true requests.
            isSecure = true
            return true
        }
        if (epoch != null && epoch <= lastEpoch) {
            // Stale or replayed clear request: retain current state.
            return isSecure
        }
        if (generation != null && generation < lifecycleGeneration) {
            // Stale pre-pause / pre-focus-loss clear: retain FLAG_SECURE.
            isSecure = true
            return true
        }
        lastEpoch = epoch ?: (lastEpoch + 1L)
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
