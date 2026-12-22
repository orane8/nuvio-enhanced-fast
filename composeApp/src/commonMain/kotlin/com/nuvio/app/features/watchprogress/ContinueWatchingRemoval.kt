package com.nuvio.app.features.watchprogress

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

/**
 * Hides a removed card at once but deletes its progress only when the undo time is over. Restoring
 * deleted progress would also have to win a race against the delete already sent to synced services.
 */
internal class ContinueWatchingRemovalQueue(private val scope: CoroutineScope) {
    private class Pending(val key: String, val contentId: String, val commit: () -> Unit, var timer: Job? = null)

    private var pending: Pending? = null
    private val _hiddenKeys = MutableStateFlow<Set<String>>(emptySet())
    val hiddenKeys: StateFlow<Set<String>> = _hiddenKeys.asStateFlow()

    fun remove(key: String, contentId: String, commit: () -> Unit) {
        commitNow()
        val removal = Pending(key, contentId, commit)
        pending = removal
        _hiddenKeys.update { it + key }
        removal.timer = scope.launch {
            delay(UNDO_WINDOW_MS)
            if (pending === removal) commitNow()
        }
    }

    fun undo(key: String) {
        val removal = pending?.takeIf { it.key == key } ?: return
        removal.timer?.cancel()
        pending = null
        _hiddenKeys.update { it - key }
    }

    /** Playing a title again means the user wants it, so its waiting removal is dropped. */
    fun keepIfPlaying(contentId: String) {
        pending?.takeIf { it.contentId == contentId }?.let { undo(it.key) }
    }

    /** Finishes a waiting removal early, for example when the app may be closed before the time is over. */
    fun commitNow() {
        val removal = pending ?: return
        pending = null
        removal.commit()
        scope.launch {
            // The row rebuilds from storage a moment later; unhiding at once would flash the card back.
            delay(SETTLE_MS)
            if (pending?.key != removal.key) _hiddenKeys.update { it - removal.key }
        }
    }

    companion object {
        const val UNDO_WINDOW_MS = 5_000L
        private const val SETTLE_MS = 2_000L
    }
}

internal val ContinueWatchingRemoval = ContinueWatchingRemovalQueue(CoroutineScope(SupervisorJob() + Dispatchers.Main))
