package com.momentlab.share_moment

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray

class NotificationsWidgetProvider : AppWidgetProvider() {

    private data class RowIds(
        val containerId: Int,
        val dotId: Int,
        val titleId: Int,
        val metaId: Int,
        val bodyId: Int,
        val dividerBeforeId: Int?
    )

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        val prefs = context.getSharedPreferences("NotificationsWidgetPrefs", Context.MODE_PRIVATE)
        val unreadCount = prefs.getInt("unreadCount", 0)
        val itemsJson = prefs.getString("items", "[]") ?: "[]"

        val items = try {
            JSONArray(itemsJson)
        } catch (_: Exception) {
            JSONArray()
        }

        val rows = listOf(
            RowIds(
                containerId = R.id.notif_row_1,
                dotId = R.id.iv_notif_dot_1,
                titleId = R.id.tv_notif_title_1,
                metaId = R.id.tv_notif_meta_1,
                bodyId = R.id.tv_notif_body_1,
                dividerBeforeId = null
            ),
            RowIds(
                containerId = R.id.notif_row_2,
                dotId = R.id.iv_notif_dot_2,
                titleId = R.id.tv_notif_title_2,
                metaId = R.id.tv_notif_meta_2,
                bodyId = R.id.tv_notif_body_2,
                dividerBeforeId = R.id.notif_divider_1
            ),
            RowIds(
                containerId = R.id.notif_row_3,
                dotId = R.id.iv_notif_dot_3,
                titleId = R.id.tv_notif_title_3,
                metaId = R.id.tv_notif_meta_3,
                bodyId = R.id.tv_notif_body_3,
                dividerBeforeId = R.id.notif_divider_2
            )
        )

        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            context,
            1002,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val badgeText = when {
            unreadCount <= 0 -> "All read"
            unreadCount >= 15 -> "15+ New"
            else -> "$unreadCount New"
        }

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.notifications_widget)
            views.setOnClickPendingIntent(R.id.notif_widget_root, pendingIntent)
            views.setTextViewText(R.id.tv_unread_badge, badgeText)

            val count = minOf(items.length(), rows.size)
            views.setViewVisibility(
                R.id.tv_notif_empty,
                if (count == 0) View.VISIBLE else View.GONE
            )

            for (i in rows.indices) {
                val row = rows[i]
                if (i < count) {
                    val obj = items.optJSONObject(i)
                    val actorName = obj?.optString("actorName", "Setlog") ?: "Setlog"
                    val message = obj?.optString("message", "") ?: ""
                    val meta = obj?.optString("meta", "") ?: ""
                    val isRead = obj?.optBoolean("isRead", true) ?: true

                    views.setViewVisibility(row.containerId, View.VISIBLE)
                    row.dividerBeforeId?.let { views.setViewVisibility(it, View.VISIBLE) }
                    views.setViewVisibility(
                        row.dotId,
                        if (isRead) View.GONE else View.VISIBLE
                    )
                    views.setTextViewText(row.titleId, actorName)
                    views.setTextViewText(row.bodyId, message)
                    views.setTextViewText(row.metaId, meta)
                } else {
                    views.setViewVisibility(row.containerId, View.GONE)
                    row.dividerBeforeId?.let { views.setViewVisibility(it, View.GONE) }
                }
            }

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}