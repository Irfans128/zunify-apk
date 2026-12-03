package com.fannz.zunify.data

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import com.fannz.zunify.model.AudioQualityTier
import com.fannz.zunify.model.NetworkQualityInfo
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

/**
 * Live Android ConnectivityManager monitor powering Auto Adaptive Streaming Quality:
 * Wi-Fi/5G -> HIGH (AAC+ 160-256k), 4G/Medium -> STANDARD (128k), Weak -> LOW (64k).
 * Lossless FLAC always stays manual.
 */
class NetworkMonitor(context: Context) {

    private val cm = context.applicationContext
        .getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager

    private val _info = MutableStateFlow(queryNow())
    val info: StateFlow<NetworkQualityInfo> = _info.asStateFlow()

    private val callback = object : ConnectivityManager.NetworkCallback() {
        override fun onAvailable(network: Network) {
            _info.value = queryNow()
        }

        override fun onLost(network: Network) {
            _info.value = queryNow()
        }

        override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) {
            _info.value = evaluateCaps(caps)
        }
    }

    init {
        runCatching { cm?.registerDefaultNetworkCallback(callback) }
    }

    fun refresh(): NetworkQualityInfo {
        val current = queryNow()
        _info.value = current
        return current
    }

    fun queryNow(): NetworkQualityInfo {
        val manager = cm ?: return NetworkQualityInfo()
        return runCatching {
            val net = manager.activeNetwork ?: return NetworkQualityInfo(
                transport = "none",
                isMetered = true,
                downstreamKbps = 0,
                recommendedTier = AudioQualityTier.LOW,
                label = "Offline"
            )
            val caps = manager.getNetworkCapabilities(net) ?: return NetworkQualityInfo()
            evaluateCaps(caps)
        }.getOrDefault(NetworkQualityInfo())
    }

    private fun evaluateCaps(caps: NetworkCapabilities): NetworkQualityInfo {
        val isEth = caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET)
        val isWifi = caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)
        val isCell = caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR)
        val isMetered = !caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED)
        val kbps = runCatching { caps.linkDownstreamBandwidthKbps }.getOrDefault(0)

        val transport = when {
            isEth -> "ethernet"
            isWifi -> "wifi"
            isCell -> "cellular"
            else -> "wifi"
        }

        val (tier, label) = when (transport) {
            "ethernet" -> AudioQualityTier.HIGH to "Ethernet"
            "wifi" -> when {
                kbps in 1..1499 -> AudioQualityTier.LOW to "Wi-Fi Lemah"
                kbps in 1500..4499 -> AudioQualityTier.STANDARD to "Wi-Fi Sedang"
                else -> AudioQualityTier.HIGH to "Wi-Fi"
            }
            "cellular" -> when {
                kbps in 1..1799 -> AudioQualityTier.LOW to "Seluler Lemah"
                kbps in 1800..6999 -> AudioQualityTier.STANDARD to "Seluler 4G"
                kbps >= 7000 -> AudioQualityTier.HIGH to
                    if (kbps >= 35000) "Seluler 5G/4G+" else "Seluler Cepat"
                else -> AudioQualityTier.STANDARD to "Data Seluler"
            }
            else -> AudioQualityTier.STANDARD to "Jaringan"
        }

        return NetworkQualityInfo(
            transport = transport,
            isMetered = isMetered,
            downstreamKbps = kbps,
            recommendedTier = tier,
            label = label
        )
    }
}
