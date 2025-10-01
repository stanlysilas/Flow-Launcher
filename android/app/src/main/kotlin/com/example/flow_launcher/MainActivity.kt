package com.example.flow_launcher

import android.app.SearchManager
import android.app.WallpaperManager
import android.appwidget.AppWidgetHost
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.drawable.BitmapDrawable
import android.os.Bundle
import android.util.Log // Correct import for logging
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.example.flow_launcher/launcher"
    private lateinit var appWidgetManager: AppWidgetManager
    private lateinit var appWidgetHost: AppWidgetHost

    private val APPWIDGET_HOST_ID = 1024

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        appWidgetManager = AppWidgetManager.getInstance(this)
        appWidgetHost = AppWidgetHost(this, APPWIDGET_HOST_ID)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler {
                call,
                result ->

            // --- GET WALLPAPER ---
            if (call.method == "getWallpaper") {
                val wallpaperManager = WallpaperManager.getInstance(applicationContext)
                val wallpaperDrawable = wallpaperManager.drawable

                if (wallpaperDrawable != null) {
                    val bitmap = (wallpaperDrawable as BitmapDrawable).bitmap
                    val stream = ByteArrayOutputStream()

                    bitmap.compress(Bitmap.CompressFormat.PNG, 100, stream)

                    val byteArray = stream.toByteArray()
                    result.success(byteArray)
                } else {
                    result.success(null)
                }
            }
            // --- SET WALLPAPER (Launch Picker) ---
            else if (call.method == "setWallpaper") {
                val intent = Intent(Intent.ACTION_SET_WALLPAPER)
                startActivity(Intent.createChooser(intent, "Select Wallpaper"))
                result.success(null)
            }
            // --- ADD WIDGETS (Launch Picker) ---
            else if (call.method == "addWidgets") {
                try {
                    val appWidgetId = appWidgetHost.allocateAppWidgetId()

                    val intent = Intent(AppWidgetManager.ACTION_APPWIDGET_PICK)
                    
                    // Use a Bundle to make the putExtra call unambiguous
                    val extras = Bundle()
                    extras.putInt(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
                    intent.putExtras(extras)

                    startActivity(intent)
                    result.success(null)
                } catch (e: Exception) {
                    Log.e("FlowLauncher_Widgets", "Error launching widget picker: ${e.message}")
                    result.error("WIDGET_LAUNCH_FAILED", "Could not launch widget picker.", e.message)
                }
            }
            // --- LAUNCH GOOGLE SEARCH ---
            else if (call.method == "launchDefaultSearch") {
                val query = call.argument<String>("query")

                if (query.isNullOrEmpty()) {
                    result.error("INVALID_QUERY", "Search query cannot be empty.", null)
                    return@setMethodCallHandler // Use return@setMethodCallHandler to exit lambda
                }

                try {
                    val intent = Intent(Intent.ACTION_WEB_SEARCH).apply {
                        putExtra(SearchManager.QUERY, query)
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(intent)
                    result.success(null)
                } catch (e: Exception) {
                    Log.e("FlowLauncher_Search", "Failed to launch web search: ${e.message}")
                    result.error(
                        "NO_SEARCH_APP",
                        "Could not find a search application to handle the request.",
                        e.message
                    )
                }
            }
            // --- UNIMPLEMENTED METHOD FALLBACK ---
            else {
                result.notImplemented()
            }
        }
    }
}