package com.momentlab.share_moment

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.view.View
import android.widget.RemoteViews

/**
 * Виджет №1 — чистый нативный стиль.
 */
class ProfileWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val pendingResult = goAsync()

        // 1) Сразу рисуем из кэша/плейсхолдера — без ожидания сети.
        render(context, appWidgetManager, appWidgetIds)

        val data = ProfileWidgetHelper.readData(context)
        if (ProfileWidgetHelper.hasAllImages(context, data)) {
            pendingResult.finish()
            return
        }

        // 2) Аватарки/баннера ещё нет в кэше — качаем в фоне и перерисовываем.
        Thread {
            try {
                ProfileWidgetHelper.downloadMissing(context, data)
                Handler(Looper.getMainLooper()).post {
                    render(context, appWidgetManager, appWidgetIds)
                }
            } finally {
                pendingResult.finish()
            }
        }.start()
    }

    private fun render(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val data = ProfileWidgetHelper.readData(context)
        val density = context.resources.displayMetrics.density
        val avatarSizePx = (54 * density).toInt()
        val avatar = ProfileWidgetHelper.avatarBitmap(
            context = context,
            data = data,
            sizePx = avatarSizePx,
            placeholderBg = 0xFFFFC1AD.toInt(),
            placeholderFg = 0xFF162137.toInt(),
        )
        val banner = ProfileWidgetHelper.bannerBitmap(context, data)
        val bannerColor = ProfileWidgetHelper.bannerColorInt(data.bannerColor)
        val clickIntent = ProfileWidgetHelper.launchAppIntent(context)

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.profile_widget).apply {
                setTextViewText(R.id.tv_display_name, data.displayName)
                setTextViewText(R.id.tv_uploads_count, data.uploads)
                setTextViewText(R.id.tv_followers_count, data.followers)
                setTextViewText(R.id.tv_following_count, data.following)
                setTextViewText(R.id.tv_views_count, "${data.totalViews} views")
                setImageViewBitmap(R.id.iv_avatar, avatar)
                // Обложка: сплошной цвет, поверх — фото баннера, если оно есть.
                setInt(R.id.banner_color, "setBackgroundColor", bannerColor)
                if (banner != null) {
                    setViewVisibility(R.id.iv_banner, View.VISIBLE)
                    setImageViewBitmap(R.id.iv_banner, banner)
                } else {
                    setViewVisibility(R.id.iv_banner, View.GONE)
                }
                setOnClickPendingIntent(R.id.widget_root, clickIntent)
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
