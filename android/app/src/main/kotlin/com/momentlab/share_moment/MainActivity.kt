package com.momentlab.share_moment

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.momentlab.shareMoments/greeting"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getGreeting" -> {
                    val displayname = call.argument<String>("displayname") ?: "User"
                    val followers = call.argument<Any>("followers")?.toString() ?: "0"
                    val following = call.argument<Any>("following")?.toString() ?: "0"
                    val uploads = call.argument<Any>("uploads")?.toString() ?: "0"
                    val totalViews = call.argument<Any>("totalViews")?.toString() ?: "0"
                    val photoUrl = call.argument<String>("photoUrl") ?: ""
                    val bannerUrl = call.argument<String>("bannerUrl") ?: ""
                    val bannerColor = call.argument<String>("bannerColor") ?: ""

                    // Save data so the home screen widgets can access it anytime
                    val prefs = getSharedPreferences(ProfileWidgetHelper.PREFS_NAME, Context.MODE_PRIVATE)
                    prefs.edit().apply {
                        putString("displayname", displayname)
                        putString("followers", followers)
                        putString("following", following)
                        putString("uploads", uploads)
                        putString("totalViews", totalViews)
                        putString("photoUrl", photoUrl)
                        putString("bannerUrl", bannerUrl)
                        putString("bannerColor", bannerColor)
                        apply()
                    }

                    // Tell Android to redraw all active instances of both profile widgets
                    refreshWidgets(ProfileWidgetProvider::class.java)
                    refreshWidgets(IosProfileWidgetProvider::class.java)

                    result.success("Widget updated for $displayname")
                }

                "updateNotificationsWidget" -> {
                    val unreadCount = (call.argument<Number>("unreadCount"))?.toInt() ?: 0
                    val rawItems: List<*> = call.argument<List<*>>("items") ?: emptyList<Any>()

                    val jsonArray = JSONArray()
                    for (raw in rawItems.take(3)) {
                        @Suppress("UNCHECKED_CAST")
                        val item = raw as? Map<String, Any?> ?: continue
                        val obj = JSONObject().apply {
                            put("actorName", item["actorName"]?.toString() ?: "Setlog")
                            put("message", item["message"]?.toString() ?: "")
                            put("meta", item["meta"]?.toString() ?: "")
                            put("isRead", item["isRead"] as? Boolean ?: true)
                        }
                        jsonArray.put(obj)
                    }

                    val prefs = getSharedPreferences("NotificationsWidgetPrefs", Context.MODE_PRIVATE)
                    prefs.edit().apply {
                        putInt("unreadCount", unreadCount)
                        putString("items", jsonArray.toString())
                        apply()
                    }

                    refreshWidgets(NotificationsWidgetProvider::class.java)
                    result.success("Notifications widget updated")
                }

                else -> result.notImplemented()
            }
        }
    }

    private fun refreshWidgets(providerClass: Class<*>) {
        val intent = Intent(this, providerClass).apply {
            action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
            val ids = AppWidgetManager.getInstance(application)
                .getAppWidgetIds(ComponentName(application, providerClass))
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
        }
        sendBroadcast(intent)
    }
}
