package com.momentlab.share_moment

import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.momentlab.shareMoments/greeting"

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // В debug-сборке при каждом запуске гарантируем включённый alias
        // `.Icon_classic`: flutter_tools статически запускает именно его, и
        // если на устройстве остался включённым другой стиль (состояние alias
        // переживает переустановку APK), запуск из IDE падает с Error type 3.
        val debuggable =
            (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
        if (debuggable) {
            AppIconManager.apply(this, AppIconManager.DEFAULT_KEY)
        }
    }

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

                "setAppIcon" -> {
                    AppIconManager.apply(this, call.argument<String>("iconKey") ?: AppIconManager.DEFAULT_KEY)
                    result.success(true)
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

/**
 * Сменные иконки приложения (см. <activity-alias> в AndroidManifest.xml):
 * ключ стиля логотипа -> имя alias-компонента. Включён ровно один alias —
 * тогда launcher показывает нужную иконку на рабочем столе.
 */
object AppIconManager {
    const val DEFAULT_KEY = "classic"

    private const val PREFS = "app_icon_prefs"
    private const val KEY_SELECTED = "selected_icon"

    val aliases = mapOf(
        "classic" to ".Icon_classic",
        "papercraft" to ".Icon_papercraft",
        "dark_mode" to ".Icon_dark_mode",
        "premium_gold" to ".Icon_premium_gold",
        "neon" to ".Icon_neon",
        "stealth" to ".Icon_stealth",
        "sunset" to ".Icon_sunset",
        "aqua_emerald" to ".Icon_aqua_emerald",
        "vintage" to ".Icon_vintage",
    )

    // Включает alias выбранного стиля и выключает остальные.
    //
    // В debug-сборке alias `classic` не выключаем никогда: flutter_tools
    // статически выбирает из манифеста именно `.Icon_classic` и падает с
    // `Error type 3 ... does not exist`, если на устройстве включён другой
    // alias (состояние компонентов сохраняется между переустановками APK).
    // Поэтому запуск из IDE всегда должен находить classic включённым.
    fun apply(context: Context, iconKey: String) {
        val key = if (aliases.containsKey(iconKey)) iconKey else DEFAULT_KEY
        val target = aliases.getValue(key)
        val classicAlias = aliases.getValue(DEFAULT_KEY)
        val debuggable =
            (context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
        val pm = context.packageManager
        for (alias in aliases.values) {
            val enabled = alias == target || (debuggable && alias == classicAlias)
            val state = if (enabled) {
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED
            } else {
                PackageManager.COMPONENT_ENABLED_STATE_DISABLED
            }
            // Имя alias нужно развернуть в полное имя класса, иначе
            // PackageManager не найдёт компонент и иконка не переключится.
            val fqName = if (alias.startsWith(".")) context.packageName + alias else alias
            pm.setComponentEnabledSetting(
                ComponentName(context.packageName, fqName),
                state,
                PackageManager.DONT_KILL_APP
            )
        }
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putString(KEY_SELECTED, key).apply()
    }

    fun savedKey(context: Context): String =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY_SELECTED, DEFAULT_KEY) ?: DEFAULT_KEY
}

/**
 * Состояние activity-alias, изменённое через setComponentEnabledSetting,
 * сохраняется на устройстве между переустановками APK. Из-за этого
 * flutter_tools, статически выбирающий `.Icon_classic` из манифеста, падает
 * с `Error type 3: Activity class ... .Icon_classic does not exist`, когда на
 * устройстве включён другой alias.
 *
 * При обновлении пакета (в т.ч. `flutter run`) синхронизируем состояние:
 * в debug возвращаем дефолтную иконку, чтобы запуск из IDE всегда работал,
 * в release — восстанавливаем выбор пользователя.
 */
class InstallResetReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_MY_PACKAGE_REPLACED) return
        val debuggable =
            (context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
        val key = if (debuggable) AppIconManager.DEFAULT_KEY else AppIconManager.savedKey(context)
        AppIconManager.apply(context, key)
    }
}
