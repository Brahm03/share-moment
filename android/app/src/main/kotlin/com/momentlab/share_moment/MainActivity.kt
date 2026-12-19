package com.momentlab.share_moment

import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.momentlab.shareMoments/greeting"

    /**
     * Стиль иконки, выбранный, пока приложение открыто. Применяется в onStop:
     * выключение alias, через который запущена задача, на многих устройствах
     * закрывает приложение даже с DONT_KILL_APP.
     */
    private var pendingIconKey: String? = null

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
                    val key = AppIconManager.normalize(call.argument<String>("iconKey"))
                    // Выбор сохраняем сразу (getAppIcon вернёт его), а сами
                    // компоненты переключаем при уходе приложения в фон.
                    AppIconManager.saveKey(this, key)
                    pendingIconKey = key
                    result.success(true)
                }

                "getAppIcon" -> {
                    result.success(AppIconManager.savedKey(this))
                }

                else -> result.notImplemented()
            }
        }
    }

    override fun onStop() {
        super.onStop()
        pendingIconKey?.let { key ->
            pendingIconKey = null
            AppIconManager.apply(this, key)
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
 * ключ стиля логотипа -> имя alias-компонента.
 *
 * Инвариант: в любой момент включён РОВНО ОДИН alias — и в release, и в debug.
 * Если включено два, launcher показывает два значка приложения.
 */
object AppIconManager {
    const val DEFAULT_KEY = "default"

    private const val PREFS = "app_icon_prefs"
    private const val KEY_SELECTED = "selected_icon"

    private val aliases = mapOf(
        "default" to "Icon_default",
        "film" to "Icon_film",
        "light" to "Icon_light",
        "mint" to "Icon_mint",
        "neon" to "Icon_neon",
        "sunset" to "Icon_sunset",
    )

    /**
     * Пакет Kotlin-классов (= `namespace` в build.gradle), относительно которого
     * манифест разворачивает `.Icon_*`. Не context.packageName — это applicationId,
     * он отличается, если флейвор добавляет applicationIdSuffix.
     */
    private val componentPackage: String =
        MainActivity::class.java.name.substringBeforeLast('.')

    fun normalize(iconKey: String?): String =
        if (iconKey != null && aliases.containsKey(iconKey)) iconKey else DEFAULT_KEY

    private fun component(context: Context, alias: String) =
        ComponentName(context.packageName, "$componentPackage.$alias")

    /** Включает alias выбранного стиля и явно выключает все остальные. */
    fun apply(context: Context, iconKey: String) {
        val key = normalize(iconKey)
        val target = aliases.getValue(key)
        val pm = context.packageManager

        // Сначала включаем нужный, чтобы ни на миг не остаться без иконки...
        setState(pm, component(context, target), PackageManager.COMPONENT_ENABLED_STATE_ENABLED)
        // ...затем выключаем все остальные, включая Icon_default. Только явный
        // DISABLED: COMPONENT_ENABLED_STATE_DEFAULT вернул бы Icon_default в
        // состояние из манифеста (enabled="true") — и появился бы дубль.
        for (alias in aliases.values) {
            if (alias != target) {
                setState(pm, component(context, alias), PackageManager.COMPONENT_ENABLED_STATE_DISABLED)
            }
        }
        saveKey(context, key)
    }

    private fun setState(pm: PackageManager, cn: ComponentName, state: Int) {
        // Не трогаем компонент, если он уже в нужном состоянии, — лишний вызов
        // заставляет launcher перерисовываться.
        if (pm.getComponentEnabledSetting(cn) == state) return
        pm.setComponentEnabledSetting(cn, state, PackageManager.DONT_KILL_APP)
    }

    fun saveKey(context: Context, key: String) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putString(KEY_SELECTED, normalize(key)).apply()
    }

    fun savedKey(context: Context): String =
        normalize(
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .getString(KEY_SELECTED, DEFAULT_KEY)
        )
}

/**
 * Состояние activity-alias, изменённое через setComponentEnabledSetting,
 * сохраняется между переустановками APK. flutter_tools запускает первый
 * LAUNCHER-компонент из манифеста (`.Icon_default`) и падает с Error type 3,
 * если он выключен.
 *
 * Поэтому при обновлении пакета (в т.ч. `flutter run`):
 *  - в debug возвращаем `default` (остальные alias при этом выключаются —
 *    дублей нет);
 *  - в release заново применяем выбор пользователя, чтобы состояние было чистым.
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