package com.momentlab.share_moment

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.momentlab.shareMoments/greeting"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "getGreeting") {
                val displayname = call.argument<String>("displayname") ?: "User"
                val followers = call.argument<Any>("followers")?.toString() ?: "0"
                val following = call.argument<Any>("following")?.toString() ?: "0"
                val uploads = call.argument<Any>("uploads")?.toString() ?: "0"
                val totalViews = call.argument<Any>("totalViews")?.toString() ?: "0"

                // Save data so the home screen widget can access it anytime
                val prefs = getSharedPreferences("ProfileWidgetPrefs", Context.MODE_PRIVATE)
                prefs.edit().apply {
                    putString("displayname", displayname)
                    putString("followers", followers)
                    putString("following", following)
                    putString("uploads", uploads)
                    putString("totalViews", totalViews)
                    apply()
                }

                // Tell Android to redraw all active instances of this widget
                val intent = Intent(this, ProfileWidgetProvider::class.java).apply {
                    action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                    val ids = AppWidgetManager.getInstance(application)
                        .getAppWidgetIds(ComponentName(application, ProfileWidgetProvider::class.java))
                    putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
                }
                sendBroadcast(intent)

                result.success("Widget updated for $displayname")
            } else {
                result.notImplemented()
            }
        }
    }
}
