package com.momentlab.share_moment

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews

class ProfileWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        val prefs = context.getSharedPreferences("ProfileWidgetPrefs", Context.MODE_PRIVATE)
        val displayname = prefs.getString("displayname", "User") ?: "User"
        val uploads = prefs.getString("uploads", "0") ?: "0"
        val followers = prefs.getString("followers", "0") ?: "0"
        val following = prefs.getString("following", "0") ?: "0"
        val totalViews = prefs.getString("totalViews", "0") ?: "0"

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.profile_widget).apply {
                setTextViewText(R.id.tv_display_name, displayname)
                setTextViewText(R.id.tv_uploads_count, uploads)
                setTextViewText(R.id.tv_followers_count, followers)
                setTextViewText(R.id.tv_following_count, following)
                setTextViewText(R.id.tv_views_count, "$totalViews Total Views")
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
