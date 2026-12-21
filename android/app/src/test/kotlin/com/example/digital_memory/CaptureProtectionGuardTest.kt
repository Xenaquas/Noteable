package com.example.digital_memory

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Pure JVM unit tests for [CaptureProtectionGuard].
 *
 * Scope boundary: These tests verify the pure Kotlin state machine (lifecycle,
 * focus, monotonic epoch, and lifecycleGeneration rules). They do NOT execute
 * Android WindowManager.FLAG_SECURE, MainActivity.onWindowFocusChanged dispatch,
 * or MethodChannel serialization on a real Android runtime.
 */
class CaptureProtectionGuardTest {

    @Test
    fun startsFailClosedAndResumeOrFocusAloneDoNotClear() {
        val guard = CaptureProtectionGuard()

        assertTrue(guard.isSecure)
        assertFalse(guard.resumed)
        assertFalse(guard.hasFocus)
        assertEquals(0L, guard.lastEpoch)
        assertEquals(0L, guard.lifecycleGeneration)

        // Resume alone must not clear FLAG_SECURE.
        assertTrue(guard.onResume())
        assertTrue(guard.isSecure)
        assertTrue(guard.resumed)
        assertFalse(guard.hasFocus)

        // Focus gain after resume must still remain fail-closed until Dart confirms.
        assertTrue(guard.onWindowFocusChanged(true))
        assertTrue(guard.isSecure)
        assertTrue(guard.resumed)
        assertTrue(guard.hasFocus)
        assertEquals(0L, guard.lifecycleGeneration)
    }

    @Test
    fun pauseStopAndFocusLossForceSecureAndIncrementGeneration() {
        val guard = CaptureProtectionGuard()
        guard.onResume()
        guard.onWindowFocusChanged(true)
        assertFalse(guard.applyRequest(requestedSecure = false, epoch = 1L, generation = 0L))
        assertFalse(guard.isSecure)

        // onPause forces secure and increments generation.
        assertTrue(guard.onPause())
        assertTrue(guard.isSecure)
        assertFalse(guard.resumed)
        assertTrue(guard.hasFocus)
        assertEquals(1L, guard.lifecycleGeneration)

        // Recover foreground and clear again.
        assertTrue(guard.onResume())
        assertFalse(guard.applyRequest(requestedSecure = false, epoch = 2L, generation = 1L))
        assertFalse(guard.isSecure)

        // Focus loss forces secure and increments generation.
        assertTrue(guard.onWindowFocusChanged(false))
        assertTrue(guard.isSecure)
        assertTrue(guard.resumed)
        assertFalse(guard.hasFocus)
        assertEquals(2L, guard.lifecycleGeneration)

        // Recover focus and clear again.
        assertTrue(guard.onWindowFocusChanged(true))
        assertFalse(guard.applyRequest(requestedSecure = false, epoch = 3L, generation = 2L))
        assertFalse(guard.isSecure)

        // onStop clears both resumed & hasFocus, forces secure, and increments generation.
        assertTrue(guard.onStop())
        assertTrue(guard.isSecure)
        assertFalse(guard.resumed)
        assertFalse(guard.hasFocus)
        assertEquals(3L, guard.lifecycleGeneration)
    }

    @Test
    fun clearOnSafeForegroundWithCurrentGenerationClearsAndRecoversAfterCycle() {
        val guard = CaptureProtectionGuard()
        guard.onResume()
        guard.onWindowFocusChanged(true)

        assertFalse(guard.applyRequest(requestedSecure = false, epoch = 1L, generation = 0L))
        assertFalse(guard.isSecure)
        assertEquals(1L, guard.lastEpoch)

        // Full background/foreground cycle.
        assertTrue(guard.onPause())
        assertTrue(guard.onWindowFocusChanged(false))
        assertTrue(guard.onStop())
        assertEquals(3L, guard.lifecycleGeneration)
        assertTrue(guard.isSecure)

        assertTrue(guard.onResume())
        assertTrue(guard.onWindowFocusChanged(true))
        assertTrue(guard.isSecure)

        // Valid post-focus confirmation clears FLAG_SECURE and restores public usability.
        assertFalse(guard.applyRequest(requestedSecure = false, epoch = 2L, generation = 3L))
        assertFalse(guard.isSecure)
        assertEquals(2L, guard.lastEpoch)
    }

    @Test
    fun clearRequestedWhilePausedStoppedOrUnfocusedIsRetainedAsSecure() {
        val guard = CaptureProtectionGuard()

        // Neither resumed nor focused.
        assertTrue(guard.applyRequest(requestedSecure = false, epoch = 1L, generation = 0L))
        assertTrue(guard.isSecure)
        assertEquals(1L, guard.lastEpoch)

        // Resumed but not focused.
        guard.onResume()
        assertTrue(guard.applyRequest(requestedSecure = false, epoch = 2L, generation = 0L))
        assertTrue(guard.isSecure)
        assertEquals(2L, guard.lastEpoch)

        // Focused but not resumed (paused).
        guard.onWindowFocusChanged(true)
        guard.onPause()
        assertFalse(guard.resumed)
        assertTrue(guard.hasFocus)
        assertTrue(guard.applyRequest(requestedSecure = false, epoch = 3L, generation = 1L))
        assertTrue(guard.isSecure)
        assertEquals(3L, guard.lastEpoch)

        // Stopped.
        guard.onStop()
        assertTrue(guard.applyRequest(requestedSecure = false, epoch = 4L, generation = 2L))
        assertTrue(guard.isSecure)
        assertEquals(4L, guard.lastEpoch)
    }

    @Test
    fun stalePrePauseOrPreFocusLossGenerationCannotClearAfterResumeAndFocus() {
        val guard = CaptureProtectionGuard()
        guard.onResume()
        guard.onWindowFocusChanged(true)
        assertFalse(guard.applyRequest(requestedSecure = false, epoch = 1L, generation = 0L))

        // Pause -> generation becomes 1; resume + focus regain keep secure = true.
        assertTrue(guard.onPause())
        assertTrue(guard.onWindowFocusChanged(false))
        assertEquals(2L, guard.lifecycleGeneration)
        assertTrue(guard.onResume())
        assertTrue(guard.onWindowFocusChanged(true))
        assertTrue(guard.isSecure)

        // Stale clear carrying pre-pause generation (0) with newer epoch (2) is rejected.
        assertTrue(guard.applyRequest(requestedSecure = false, epoch = 2L, generation = 0L))
        assertTrue(guard.isSecure)
        assertEquals(1L, guard.lastEpoch)

        // Stale clear carrying intermediate generation (1) is also rejected.
        assertTrue(guard.applyRequest(requestedSecure = false, epoch = 3L, generation = 1L))
        assertTrue(guard.isSecure)
        assertEquals(1L, guard.lastEpoch)

        // Clear with current generation (2) succeeds.
        assertFalse(guard.applyRequest(requestedSecure = false, epoch = 4L, generation = 2L))
        assertFalse(guard.isSecure)
        assertEquals(4L, guard.lastEpoch)
    }

    @Test
    fun equalOrOlderClearEpochRetainsCurrentStateWhetherSecureOrClear() {
        val guard = CaptureProtectionGuard()
        guard.onResume()
        guard.onWindowFocusChanged(true)

        // Advance epoch via secure request (state is currently secure = true).
        assertTrue(guard.applyRequest(requestedSecure = true, epoch = 5L, generation = 0L))
        assertTrue(guard.isSecure)
        assertEquals(5L, guard.lastEpoch)

        // Equal epoch clear retains secure = true.
        assertTrue(guard.applyRequest(requestedSecure = false, epoch = 5L, generation = 0L))
        assertTrue(guard.isSecure)
        assertEquals(5L, guard.lastEpoch)

        // Older epoch clear retains secure = true.
        assertTrue(guard.applyRequest(requestedSecure = false, epoch = 3L, generation = 0L))
        assertTrue(guard.isSecure)
        assertEquals(5L, guard.lastEpoch)

        // Now legitimately clear at epoch 6 (state becomes clear = false).
        assertFalse(guard.applyRequest(requestedSecure = false, epoch = 6L, generation = 0L))
        assertFalse(guard.isSecure)
        assertEquals(6L, guard.lastEpoch)

        // Equal/older clear while already clear retains current state (false) per contract.
        assertFalse(guard.applyRequest(requestedSecure = false, epoch = 6L, generation = 0L))
        assertFalse(guard.isSecure)
        assertFalse(guard.applyRequest(requestedSecure = false, epoch = 2L, generation = 0L))
        assertFalse(guard.isSecure)
        assertEquals(6L, guard.lastEpoch)
    }

    @Test
    fun staleGenerationWithNewerEpochWhileClearForcesFailClosedSecure() {
        val guard = CaptureProtectionGuard()
        guard.onResume()
        guard.onWindowFocusChanged(true)
        guard.onWindowFocusChanged(false)
        guard.onWindowFocusChanged(true)
        assertEquals(1L, guard.lifecycleGeneration)

        // Legitimately clear at generation 1, epoch 2.
        assertFalse(guard.applyRequest(requestedSecure = false, epoch = 2L, generation = 1L))
        assertFalse(guard.isSecure)

        // A clear carrying a newer epoch (3) but older generation (0 < 1) fails closed.
        assertTrue(guard.applyRequest(requestedSecure = false, epoch = 3L, generation = 0L))
        assertTrue(guard.isSecure)
        assertEquals(2L, guard.lastEpoch)
    }

    @Test
    fun secureRequestsAreAlwaysHonoredUnderReorderOrReplayWithoutRegressingEpoch() {
        val guard = CaptureProtectionGuard()
        guard.onResume()
        guard.onWindowFocusChanged(true)
        assertFalse(guard.applyRequest(requestedSecure = false, epoch = 10L, generation = 0L))
        assertFalse(guard.isSecure)

        // Reordered secure=true with an older epoch (4 < 10) still forces secure=true
        // and does NOT regress lastEpoch.
        assertTrue(guard.applyRequest(requestedSecure = true, epoch = 4L, generation = 0L))
        assertTrue(guard.isSecure)
        assertEquals(10L, guard.lastEpoch)

        // Replayed secure=true with equal epoch (10) still forces secure=true.
        assertTrue(guard.applyRequest(requestedSecure = true, epoch = 10L, generation = 0L))
        assertTrue(guard.isSecure)
        assertEquals(10L, guard.lastEpoch)

        // Secure=true with newer epoch (12) advances lastEpoch.
        assertTrue(guard.applyRequest(requestedSecure = true, epoch = 12L, generation = 0L))
        assertTrue(guard.isSecure)
        assertEquals(12L, guard.lastEpoch)
    }

    @Test
    fun nullEpochAndNullGenerationCompatibilityPathsEnforceLifecycle() {
        val guard = CaptureProtectionGuard()

        // Null epoch secure request increments lastEpoch and enforces secure.
        assertTrue(guard.applyRequest(requestedSecure = true, epoch = null, generation = null))
        assertTrue(guard.isSecure)
        assertEquals(1L, guard.lastEpoch)

        // Null epoch/generation clear while unfocused still fails closed and advances epoch.
        guard.onResume()
        assertTrue(guard.applyRequest(requestedSecure = false, epoch = null, generation = null))
        assertTrue(guard.isSecure)
        assertEquals(2L, guard.lastEpoch)

        // Once focused, null epoch/generation clear succeeds and advances epoch.
        guard.onWindowFocusChanged(true)
        assertFalse(guard.applyRequest(requestedSecure = false, epoch = null, generation = null))
        assertFalse(guard.isSecure)
        assertEquals(3L, guard.lastEpoch)
    }

    @Test
    fun activityRecreationWithPreservedDartServiceRecoversWithoutBlockingPublicCapture() {
        // Simulates Android recreating MainActivity (fresh guard at epoch 0, gen 0)
        // while a preserved Dart CaptureProtectionService continues from epoch 15, gen 4.
        val recreatedGuard = CaptureProtectionGuard()
        recreatedGuard.onResume()
        recreatedGuard.onWindowFocusChanged(true)

        assertFalse(
            recreatedGuard.applyRequest(
                requestedSecure = false,
                epoch = 15L,
                generation = 4L,
            ),
        )
        assertFalse(recreatedGuard.isSecure)
        assertEquals(15L, recreatedGuard.lastEpoch)
    }

    @Test
    fun dartServiceRestartAgainstLivingGuardRemainsFailClosedUntilEpochExceedsLastEpoch() {
        // Characterizes engine/Dart restart where MainActivity's guard retains lastEpoch=3
        // while a fresh Dart service starts at epoch=1: guard stays fail-closed (never
        // allows a stale-looking clear) until Dart's epoch exceeds lastEpoch.
        val livingGuard = CaptureProtectionGuard()
        livingGuard.onResume()
        livingGuard.onWindowFocusChanged(true)
        assertTrue(livingGuard.applyRequest(requestedSecure = true, epoch = 3L, generation = 0L))

        assertTrue(livingGuard.applyRequest(requestedSecure = false, epoch = 1L, generation = 0L))
        assertTrue(livingGuard.isSecure)
        assertTrue(livingGuard.applyRequest(requestedSecure = false, epoch = 3L, generation = 0L))
        assertTrue(livingGuard.isSecure)

        assertFalse(livingGuard.applyRequest(requestedSecure = false, epoch = 4L, generation = 0L))
        assertFalse(livingGuard.isSecure)
        assertEquals(4L, livingGuard.lastEpoch)
    }
}
