package com.example.graindryer

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.content.Intent
import android.provider.Settings
import android.net.wifi.WifiManager
import android.content.Context

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.example.graindryer/wifi_settings"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "openWifiSettings" -> {
                    try {
                        val intent = Intent(Settings.ACTION_WIFI_SETTINGS)
                        startActivity(intent)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("UNAVAILABLE", "Gagal membuka pengaturan WiFi: $e", null)
                    }
                }
                "openLocationSettings" -> {
                    try {
                        val intent = Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS)
                        startActivity(intent)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("UNAVAILABLE", "Gagal membuka pengaturan lokasi: $e", null)
                    }
                }
                "isWifiEnabled" -> {
                    try {
                        val wifiManager = getSystemService(Context.WIFI_SERVICE) as WifiManager
                        val isEnabled = wifiManager.isWifiEnabled
                        result.success(isEnabled)
                    } catch (e: Exception) {
                        result.error("UNAVAILABLE", "Gagal memeriksa status WiFi: $e", null)
                    }
                }
                "getCurrentSSID" -> {
                    try {
                        val wifiManager = getSystemService(Context.WIFI_SERVICE) as WifiManager
                        val wifiInfo = wifiManager.connectionInfo
                        val ssid = wifiInfo.ssid?.removeSurrounding("\"") ?: ""
                        result.success(if (ssid == "<unknown ssid>" || ssid.isEmpty()) null else ssid)
                    } catch (e: Exception) {
                        result.error("UNAVAILABLE", "Gagal mendapatkan SSID: $e", null)
                    }
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }
}