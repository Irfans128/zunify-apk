package com.fannz.zunifyg.ui

import android.Manifest
import android.content.ComponentName
import android.content.pm.PackageManager
import android.graphics.Typeface
import android.os.Build
import android.os.Bundle
import android.text.Editable
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.TextWatcher
import android.text.style.ForegroundColorSpan
import android.view.View
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import android.widget.EditText
import android.widget.ImageButton
import android.widget.ImageView
import android.widget.ProgressBar
import android.widget.TextView
import android.widget.Toast
import androidx.appcompat.app.AppCompatActivity
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import androidx.media3.session.MediaController
import androidx.media3.session.SessionToken
import androidx.recyclerview.widget.LinearLayoutManager
import androidx.recyclerview.widget.RecyclerView
import com.fannz.zunifyg.R
import com.fannz.zunifyg.data.ImageLoader
import com.fannz.zunifyg.model.LiteSong
import com.fannz.zunifyg.model.PlaybackSnapshot
import com.fannz.zunifyg.player.MusicEngine
import com.fannz.zunifyg.player.PlaybackService
import com.google.common.util.concurrent.ListenableFuture
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

class MainActivity : AppCompatActivity() {

    private val uiScope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private var controllerFuture: ListenableFuture<MediaController>? = null
    private var progressTickJob: Job? = null
    private var suggestJob: Job? = null

    private var activeTab = 0 // 0 = Cari, 1 = Pustaka
    private var searchResults: List<LiteSong> = emptyList()
    private var suggestions: List<String> = emptyList()
    private var lastQuery: String = ""
    private var searching = false
    private var hasSearched = false
    private var searchFailed = false
    private var searchSeq = 0
    private var suggestSeq = 0
    private var suppressSearchWatcher = false
    private var lastMiniArtUrl: String? = null
    private var requestedNotifOnce = false

    // Views
    private lateinit var btnGameMix: View
    private lateinit var dotGameMix: View
    private lateinit var tvGameMix: TextView
    private lateinit var btnQuality: TextView

    private lateinit var tabSearch: View
    private lateinit var tabLibrary: View
    private lateinit var etSearch: EditText
    private lateinit var btnClearSearch: View
    private lateinit var progressSearch: View
    private lateinit var rvSuggestions: RecyclerView
    private lateinit var rvSearchResults: RecyclerView
    private lateinit var layoutSearchEmpty: View
    private lateinit var ivSearchEmpty: ImageView
    private lateinit var tvSearchEmpty: TextView
    private lateinit var btnSearchRetry: View
    private lateinit var layoutHistory: View
    private lateinit var rvHistory: RecyclerView
    private lateinit var tvIdleHint: View

    private lateinit var tvOfflineCount: TextView
    private lateinit var btnPlayOfflineDirect: View
    private lateinit var ivOfflineChevron: View
    private lateinit var tvEmptyPlaylists: View
    private lateinit var rvPlaylists: RecyclerView

    private lateinit var miniPlayerCard: View
    private lateinit var miniProgress: ProgressBar
    private lateinit var ivMiniArt: ImageView
    private lateinit var tvMiniTitle: TextView
    private lateinit var tvMiniSub: TextView
    private lateinit var miniLoading: View
    private lateinit var btnMiniPlayPause: ImageButton
    private lateinit var btnMiniNext: ImageButton

    private lateinit var ivNavSearch: ImageView
    private lateinit var tvNavSearch: TextView
    private lateinit var ivNavLibrary: ImageView
    private lateinit var tvNavLibrary: TextView

    private lateinit var searchAdapter: SongAdapter
    private lateinit var suggestAdapter: SimpleTextAdapter
    private lateinit var historyAdapter: SimpleTextAdapter
    private lateinit var playlistAdapter: PlaylistAdapter

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        MusicEngine.init(applicationContext)
        setContentView(R.layout.activity_main)

        setupEdgeToEdge()
        bindViews()
        setupAdapters()
        setupListeners()
        observeEngine()
    }

    override fun onStart() {
        super.onStart()
        val token = SessionToken(this, ComponentName(this, PlaybackService::class.java))
        controllerFuture = MediaController.Builder(this, token).buildAsync()
        startMiniProgressTicker()
    }

    override fun onStop() {
        super.onStop()
        progressTickJob?.cancel()
        progressTickJob = null
        controllerFuture?.let { MediaController.releaseFuture(it) }
        controllerFuture = null

        if (!isChangingConfigurations) {
            // Free decoded bitmap memory immediately when switching into a game
            ImageLoader.clearMemory()
            MusicEngine.onAppBackgrounded()
        }
    }

    override fun onDestroy() {
        uiScope.cancel()
        super.onDestroy()
    }

    private fun setupEdgeToEdge() {
        WindowInsetsControllerCompat(window, window.decorView).apply {
            isAppearanceLightStatusBars = false
            isAppearanceLightNavigationBars = false
        }
        val root: View = findViewById(R.id.rootContainer)
        val bottomNav: View = findViewById(R.id.bottomNav)
        val baseNavHeight = (54 * resources.displayMetrics.density).toInt()

        ViewCompat.setOnApplyWindowInsetsListener(root) { v, insets ->
            val sys = insets.getInsets(WindowInsetsCompat.Type.systemBars())
            val ime = insets.getInsets(WindowInsetsCompat.Type.ime())
            v.setPadding(sys.left, sys.top, sys.right, ime.bottom)
            bottomNav.setPadding(0, 0, 0, if (ime.bottom > 0) 0 else sys.bottom)
            bottomNav.layoutParams = bottomNav.layoutParams.apply {
                height = baseNavHeight + if (ime.bottom > 0) 0 else sys.bottom
            }
            insets
        }
    }

    private fun bindViews() {
        val tvWordmark: TextView = findViewById(R.id.tvWordmark)
        val accent = ContextCompat.getColor(this, R.color.accent)
        val white = ContextCompat.getColor(this, R.color.text_primary)
        tvWordmark.text = SpannableStringBuilder("ZunifyG").apply {
            setSpan(ForegroundColorSpan(white), 0, 6, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
            setSpan(ForegroundColorSpan(accent), 6, 7, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
        }

        btnGameMix = findViewById(R.id.btnGameMix)
        dotGameMix = findViewById(R.id.dotGameMix)
        tvGameMix = findViewById(R.id.tvGameMix)
        btnQuality = findViewById(R.id.btnQuality)

        tabSearch = findViewById(R.id.tabSearch)
        tabLibrary = findViewById(R.id.tabLibrary)
        etSearch = findViewById(R.id.etSearch)
        btnClearSearch = findViewById(R.id.btnClearSearch)
        progressSearch = findViewById(R.id.progressSearch)
        rvSuggestions = findViewById(R.id.rvSuggestions)
        rvSearchResults = findViewById(R.id.rvSearchResults)
        layoutSearchEmpty = findViewById(R.id.layoutSearchEmpty)
        ivSearchEmpty = findViewById(R.id.ivSearchEmpty)
        tvSearchEmpty = findViewById(R.id.tvSearchEmpty)
        btnSearchRetry = findViewById(R.id.btnSearchRetry)
        layoutHistory = findViewById(R.id.layoutHistory)
        rvHistory = findViewById(R.id.rvHistory)
        tvIdleHint = findViewById(R.id.tvIdleHint)

        tvOfflineCount = findViewById(R.id.tvOfflineCount)
        btnPlayOfflineDirect = findViewById(R.id.btnPlayOfflineDirect)
        ivOfflineChevron = findViewById(R.id.ivOfflineChevron)
        tvEmptyPlaylists = findViewById(R.id.tvEmptyPlaylists)
        rvPlaylists = findViewById(R.id.rvPlaylists)

        miniPlayerCard = findViewById(R.id.miniPlayerCard)
        miniProgress = findViewById(R.id.miniProgress)
        ivMiniArt = findViewById(R.id.ivMiniArt)
        ivMiniArt.clipToOutline = true
        tvMiniTitle = findViewById(R.id.tvMiniTitle)
        tvMiniSub = findViewById(R.id.tvMiniSub)
        miniLoading = findViewById(R.id.miniLoading)
        btnMiniPlayPause = findViewById(R.id.btnMiniPlayPause)
        btnMiniNext = findViewById(R.id.btnMiniNext)

        ivNavSearch = findViewById(R.id.ivNavSearch)
        tvNavSearch = findViewById(R.id.tvNavSearch)
        ivNavLibrary = findViewById(R.id.ivNavLibrary)
        tvNavLibrary = findViewById(R.id.tvNavLibrary)
    }

    private fun setupAdapters() {
        searchAdapter = SongAdapter(
            showAddToPlaylist = true,
            onSongClick = { song ->
                requestNotifPermissionIfNeeded()
                MusicEngine.playSong(song)
            },
            onDownloadClick = { song -> MusicEngine.downloadSong(song) },
            onCancelDownloadClick = { song -> MusicEngine.cancelDownload(song.videoId) },
            onAddPlaylistClick = { song ->
                AppSheets.showAddToPlaylistSheet(this, song) { showToast(it) }
            }
        )
        rvSearchResults.layoutManager = LinearLayoutManager(this)
        rvSearchResults.setHasFixedSize(true)
        rvSearchResults.adapter = searchAdapter

        suggestAdapter = SimpleTextAdapter(
            iconRes = R.drawable.ic_north_west,
            showRemove = false,
            onClick = { runSearch(it) }
        )
        rvSuggestions.layoutManager = LinearLayoutManager(this)
        rvSuggestions.adapter = suggestAdapter

        historyAdapter = SimpleTextAdapter(
            iconRes = R.drawable.ic_history,
            showRemove = true,
            onClick = { runSearch(it) },
            onRemove = { MusicEngine.removeSearchHistory(it) }
        )
        rvHistory.layoutManager = LinearLayoutManager(this)
        rvHistory.adapter = historyAdapter

        playlistAdapter = PlaylistAdapter(
            onOpen = { pl -> AppSheets.showPlaylistDetailSheet(this, pl.id) },
            onPlay = { pl ->
                if (pl.songs.isNotEmpty()) {
                    requestNotifPermissionIfNeeded()
                    MusicEngine.playSong(pl.songs.first(), queueList = pl.songs)
                }
            },
            onDelete = { pl ->
                AppSheets.showConfirmDelete(
                    context = this,
                    title = "Hapus playlist?",
                    message = "Playlist \"${pl.name}\" akan dihapus permanen."
                ) {
                    MusicEngine.deletePlaylist(pl.id)
                }
            }
        )
        rvPlaylists.layoutManager = LinearLayoutManager(this)
        rvPlaylists.adapter = playlistAdapter
    }

    private fun setupListeners() {
        btnGameMix.setOnClickListener {
            val enabled = MusicEngine.toggleGameMixMode()
            showToast(
                if (enabled) "Mode Game aktif — musik tetap jalan bareng game"
                else "Mode Game mati — jeda otomatis saat app lain bersuara"
            )
        }
        btnQuality.setOnClickListener { AppSheets.showAudioSettings(this) }

        findViewById<View>(R.id.navSearch).setOnClickListener { selectTab(0) }
        findViewById<View>(R.id.navLibrary).setOnClickListener { selectTab(1) }

        findViewById<View>(R.id.btnClearHistory).setOnClickListener {
            MusicEngine.clearSearchHistory()
        }
        btnSearchRetry.setOnClickListener { runSearch(lastQuery) }

        btnClearSearch.setOnClickListener {
            etSearch.setText("")
        }
        etSearch.setOnEditorActionListener { _, actionId, _ ->
            if (actionId == EditorInfo.IME_ACTION_SEARCH) {
                runSearch(etSearch.text.toString())
                true
            } else false
        }
        etSearch.addTextChangedListener(object : TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, start: Int, count: Int, after: Int) {}
            override fun onTextChanged(s: CharSequence?, start: Int, before: Int, count: Int) {}
            override fun afterTextChanged(s: Editable?) {
                onSearchTextChanged(s?.toString() ?: "")
            }
        })

        findViewById<View>(R.id.cardOfflineVault).setOnClickListener {
            AppSheets.showOfflineSheet(this) { showToast(it) }
        }
        btnPlayOfflineDirect.setOnClickListener {
            val list = MusicEngine.state.value.downloadedSongs
            if (list.isNotEmpty()) {
                requestNotifPermissionIfNeeded()
                MusicEngine.playSong(list.first(), queueList = list)
            }
        }
        findViewById<View>(R.id.btnNewPlaylist).setOnClickListener {
            AppSheets.showCreatePlaylistDialog(this)
        }

        miniPlayerCard.setOnClickListener {
            NowPlayingSheet(this) { song ->
                AppSheets.showAddToPlaylistSheet(this, song) { showToast(it) }
            }.show()
        }
        btnMiniPlayPause.setOnClickListener {
            requestNotifPermissionIfNeeded()
            MusicEngine.togglePlayPause()
        }
        btnMiniNext.setOnClickListener { MusicEngine.playNext(userInitiated = true) }
    }

    private fun observeEngine() {
        uiScope.launch {
            MusicEngine.state.collect { snap ->
                renderSnapshot(snap)
            }
        }
        uiScope.launch {
            MusicEngine.downloadProgress.collect { prog ->
                searchAdapter.updateDownloadProgress(prog)
            }
        }
        uiScope.launch {
            MusicEngine.toastEvents.collect { msg ->
                showToast(msg)
            }
        }
    }

    private fun renderSnapshot(snap: PlaybackSnapshot) {
        val primary = ContextCompat.getColor(this, R.color.text_primary)
        val sub = ContextCompat.getColor(this, R.color.text_sub)

        // Header controls
        btnGameMix.setBackgroundResource(
            if (snap.gameMixMode) R.drawable.bg_pill_raised else R.drawable.bg_pill_surface
        )
        dotGameMix.setBackgroundResource(
            if (snap.gameMixMode) R.drawable.bg_dot_accent else R.drawable.bg_dot_muted
        )
        tvGameMix.setTextColor(if (snap.gameMixMode) primary else sub)
        btnQuality.text = snap.qualityTier.shortLabel

        // Library tab
        val dlCount = snap.downloadedSongs.size
        tvOfflineCount.text = if (dlCount == 0) {
            "Belum ada lagu tersimpan"
        } else {
            "$dlCount lagu · 0 kuota"
        }
        btnPlayOfflineDirect.visibility = if (dlCount > 0) View.VISIBLE else View.GONE
        ivOfflineChevron.visibility = if (dlCount == 0) View.VISIBLE else View.GONE

        tvEmptyPlaylists.visibility = if (snap.playlists.isEmpty()) View.VISIBLE else View.GONE
        rvPlaylists.visibility = if (snap.playlists.isEmpty()) View.GONE else View.VISIBLE
        playlistAdapter.submit(snap.playlists)

        // Search history & search row active states
        historyAdapter.submit(snap.searchHistory)
        searchAdapter.updatePlaybackMeta(snap.currentSong?.videoId, snap.downloadedIds)
        renderSearchBody(snap)

        // Mini-Player
        val cur = snap.currentSong
        if (cur == null) {
            miniPlayerCard.visibility = View.GONE
        } else {
            miniPlayerCard.visibility = View.VISIBLE
            tvMiniTitle.text = cur.title
            val offline = snap.isDownloaded(cur.videoId)
            tvMiniSub.text = if (offline) {
                "${cur.artist} · Offline"
            } else {
                "${cur.artist} · ${snap.activeBitrateKbps}k"
            }
            if (lastMiniArtUrl != cur.thumbnailUrl) {
                lastMiniArtUrl = cur.thumbnailUrl
                ImageLoader.load(ivMiniArt, cur.thumbnailUrl, 110)
            }
            if (snap.isLoading) {
                btnMiniPlayPause.visibility = View.GONE
                miniLoading.visibility = View.VISIBLE
            } else {
                miniLoading.visibility = View.GONE
                btnMiniPlayPause.visibility = View.VISIBLE
                btnMiniPlayPause.setImageResource(
                    if (snap.isPlaying) R.drawable.ic_pause else R.drawable.ic_play
                )
            }
            updateMiniProgressNow()
        }
    }

    private fun startMiniProgressTicker() {
        progressTickJob?.cancel()
        progressTickJob = uiScope.launch {
            while (isActive) {
                if (MusicEngine.state.value.currentSong != null) {
                    updateMiniProgressNow()
                }
                delay(500L)
            }
        }
    }

    private fun updateMiniProgressNow() {
        val dur = MusicEngine.currentDurationMs().coerceAtLeast(1000L)
        val pos = MusicEngine.currentPositionMs().coerceIn(0L, dur)
        miniProgress.progress = ((pos * 1000L) / dur).toInt().coerceIn(0, 1000)
    }

    private fun selectTab(idx: Int) {
        activeTab = idx
        tabSearch.visibility = if (idx == 0) View.VISIBLE else View.GONE
        tabLibrary.visibility = if (idx == 1) View.VISIBLE else View.GONE

        val primary = ContextCompat.getColor(this, R.color.text_primary)
        val sub = ContextCompat.getColor(this, R.color.text_sub)
        ivNavSearch.setColorFilter(if (idx == 0) primary else sub)
        tvNavSearch.setTextColor(if (idx == 0) primary else sub)
        tvNavSearch.setTypeface(null, if (idx == 0) Typeface.BOLD else Typeface.NORMAL)

        ivNavLibrary.setColorFilter(if (idx == 1) primary else sub)
        tvNavLibrary.setTextColor(if (idx == 1) primary else sub)
        tvNavLibrary.setTypeface(null, if (idx == 1) Typeface.BOLD else Typeface.NORMAL)
    }

    private fun onSearchTextChanged(raw: String) {
        if (suppressSearchWatcher) return
        suggestJob?.cancel()
        val trimmed = raw.trim()
        btnClearSearch.visibility = if (trimmed.isNotEmpty()) View.VISIBLE else View.GONE

        if (trimmed.isEmpty()) {
            suggestSeq++
            searchSeq++
            suggestions = emptyList()
            searchResults = emptyList()
            lastQuery = ""
            searching = false
            hasSearched = false
            searchFailed = false
            renderSearchBody(MusicEngine.state.value)
            return
        }

        val seq = ++suggestSeq
        suggestJob = uiScope.launch {
            delay(260L)
            val list = MusicEngine.ytm.getSuggestions(trimmed)
            if (seq != suggestSeq || etSearch.text.toString().trim() != trimmed) return@launch
            suggestions = list
            suggestAdapter.submit(list)
            renderSearchBody(MusicEngine.state.value)
        }
    }

    private fun runSearch(query: String) {
        val q = query.trim()
        if (q.isEmpty()) return
        suggestJob?.cancel()
        suggestSeq++
        val seq = ++searchSeq

        hideKeyboard()
        if (etSearch.text.toString() != q) {
            suppressSearchWatcher = true
            etSearch.setText(q)
            etSearch.setSelection(q.length)
            suppressSearchWatcher = false
        }
        btnClearSearch.visibility = View.VISIBLE

        searching = true
        hasSearched = true
        searchFailed = false
        lastQuery = q
        suggestions = emptyList()
        renderSearchBody(MusicEngine.state.value)

        MusicEngine.addSearchHistory(q)

        uiScope.launch {
            val (list, hadError) = MusicEngine.ytm.searchSongs(q, limit = 20)
            if (seq != searchSeq) return@launch
            searchResults = list
            searching = false
            searchFailed = list.isEmpty() && hadError
            searchAdapter.submitSongs(list)
            val snap = MusicEngine.state.value
            searchAdapter.updatePlaybackMeta(snap.currentSong?.videoId, snap.downloadedIds)
            searchAdapter.updateDownloadProgress(MusicEngine.downloadProgress.value)
            renderSearchBody(snap)
        }
    }

    private fun renderSearchBody(snap: PlaybackSnapshot) {
        progressSearch.visibility = View.GONE
        rvSuggestions.visibility = View.GONE
        rvSearchResults.visibility = View.GONE
        layoutSearchEmpty.visibility = View.GONE
        layoutHistory.visibility = View.GONE
        tvIdleHint.visibility = View.GONE

        when {
            searching -> progressSearch.visibility = View.VISIBLE
            suggestions.isNotEmpty() -> rvSuggestions.visibility = View.VISIBLE
            searchResults.isNotEmpty() -> rvSearchResults.visibility = View.VISIBLE
            hasSearched -> {
                layoutSearchEmpty.visibility = View.VISIBLE
                ivSearchEmpty.setImageResource(
                    if (searchFailed) R.drawable.ic_wifi_off else R.drawable.ic_search
                )
                tvSearchEmpty.text = if (searchFailed) {
                    "Koneksi bermasalah"
                } else {
                    "Tidak ditemukan hasil untuk \"$lastQuery\""
                }
                btnSearchRetry.visibility = if (searchFailed) View.VISIBLE else View.GONE
            }
            snap.searchHistory.isNotEmpty() -> layoutHistory.visibility = View.VISIBLE
            else -> tvIdleHint.visibility = View.VISIBLE
        }
    }

    private fun hideKeyboard() {
        val imm = getSystemService(INPUT_METHOD_SERVICE) as? InputMethodManager
        imm?.hideSoftInputFromWindow(etSearch.windowToken, 0)
        etSearch.clearFocus()
    }

    private fun requestNotifPermissionIfNeeded() {
        if (requestedNotifOnce) return
        requestedNotifOnce = true
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS)
                != PackageManager.PERMISSION_GRANTED
            ) {
                ActivityCompat.requestPermissions(
                    this,
                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                    7701
                )
            }
        }
    }

    private var activeToast: Toast? = null
    private fun showToast(message: String) {
        activeToast?.cancel()
        activeToast = Toast.makeText(this, message, Toast.LENGTH_SHORT).also { it.show() }
    }
}
