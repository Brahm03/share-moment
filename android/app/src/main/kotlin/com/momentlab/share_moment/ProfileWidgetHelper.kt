package com.momentlab.share_moment

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.Rect
import android.graphics.Typeface
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL

/**
 * Данные профиля, которые Flutter передаёт в native и которые показывают виджеты.
 */
data class ProfileWidgetData(
    val displayName: String,
    val followers: String,
    val following: String,
    val uploads: String,
    val totalViews: String,
    val photoUrl: String,
    val bannerUrl: String,
    val bannerColor: String,
)

/**
 * Общая логика для обоих виджетов: чтение данных, загрузка и подготовка
 * аватарки и баннера (обложки) профиля.
 */
object ProfileWidgetHelper {

    const val PREFS_NAME = "ProfileWidgetPrefs"

    /** Фирменный цвет обложки по умолчанию (Z.primary), если пользователь ничего не выбрал. */
    const val DEFAULT_BANNER_COLOR = 0xFF2966FF.toInt()

    fun readData(context: Context): ProfileWidgetData {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return ProfileWidgetData(
            displayName = prefs.getString("displayname", "Setlog User") ?: "Setlog User",
            followers = prefs.getString("followers", "0") ?: "0",
            following = prefs.getString("following", "0") ?: "0",
            uploads = prefs.getString("uploads", "0") ?: "0",
            totalViews = prefs.getString("totalViews", "0") ?: "0",
            photoUrl = prefs.getString("photoUrl", "") ?: "",
            bannerUrl = prefs.getString("bannerUrl", "") ?: "",
            bannerColor = prefs.getString("bannerColor", "") ?: "",
        )
    }

    /**
     * Готовая круглая аватарка (из кэша) либо аккуратный плейсхолдер с инициалами.
     * Не ходит в сеть — сеть трогает только [downloadToCache].
     */
    fun avatarBitmap(
        context: Context,
        data: ProfileWidgetData,
        sizePx: Int,
        placeholderBg: Int,
        placeholderFg: Int,
    ): Bitmap {
        val cached = data.photoUrl
            .takeIf { it.isNotBlank() }
            ?.let { avatarCacheFile(context, it) }
            ?.takeIf { it.exists() }
            ?.let { BitmapFactory.decodeFile(it.absolutePath) }

        return if (cached != null) circular(cached, sizePx)
        else initials(data.displayName, sizePx, placeholderBg, placeholderFg)
    }

    fun hasCachedAvatar(context: Context, photoUrl: String): Boolean =
        photoUrl.isNotBlank() && avatarCacheFile(context, photoUrl).exists()

    /** Баннер (обложка) из кэша. `null`, если фото баннера нет или оно ещё не скачано. */
    fun bannerBitmap(context: Context, data: ProfileWidgetData): Bitmap? = data.bannerUrl
        .takeIf { it.isNotBlank() }
        ?.let { bannerCacheFile(context, it) }
        ?.takeIf { it.exists() }
        ?.let { BitmapFactory.decodeFile(it.absolutePath) }

    fun hasCachedBanner(context: Context, bannerUrl: String): Boolean =
        bannerUrl.isNotBlank() && bannerCacheFile(context, bannerUrl).exists()

    /**
     * Разбирает цвет обложки `#RRGGBB` (или `#AARRGGBB`) в ARGB-int.
     * Если строка пустая или некорректная — возвращает фирменный цвет.
     */
    fun bannerColorInt(hex: String): Int {
        val value = hex.trim().removePrefix("#")
        val full = when (value.length) {
            6 -> "FF$value"
            8 -> value
            else -> return DEFAULT_BANNER_COLOR
        }
        return full.toLongOrNull(16)?.toInt() ?: DEFAULT_BANNER_COLOR
    }

    /** Все ли картинки (аватар и баннер) уже лежат в кэше — тогда сеть не нужна. */
    fun hasAllImages(context: Context, data: ProfileWidgetData): Boolean {
        val avatarReady = data.photoUrl.isBlank() || hasCachedAvatar(context, data.photoUrl)
        val bannerReady = data.bannerUrl.isBlank() || hasCachedBanner(context, data.bannerUrl)
        return avatarReady && bannerReady
    }

    /** Скачивает недостающие картинки в кэш (в фоновом потоке). */
    fun downloadMissing(context: Context, data: ProfileWidgetData) {
        if (data.photoUrl.isNotBlank()) downloadToCache(context, data.photoUrl)
        if (data.bannerUrl.isNotBlank()) downloadBannerToCache(context, data.bannerUrl)
    }

    /** Скачивает аватарку по URL и кладёт в кэш, чтобы следующая перерисовка её подхватила. */
    fun downloadToCache(context: Context, photoUrl: String) {
        if (photoUrl.isBlank()) return
        val file = avatarCacheFile(context, photoUrl)
        if (file.exists()) return
        val bitmap = download(photoUrl) ?: return
        runCatching {
            FileOutputStream(file).use { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }
        }
    }

    /**
     * Скачивает баннер и кладёт в кэш уменьшенную копию (JPEG), чтобы не
     * превысить лимит Binder при передаче Bitmap в RemoteViews.
     */
    fun downloadBannerToCache(context: Context, bannerUrl: String) {
        if (bannerUrl.isBlank()) return
        val file = bannerCacheFile(context, bannerUrl)
        if (file.exists()) return
        val bitmap = downloadScaled(bannerUrl, MAX_BANNER_WIDTH) ?: return
        runCatching {
            FileOutputStream(file).use { bitmap.compress(Bitmap.CompressFormat.JPEG, 85, it) }
        }
    }

    /** PendingIntent, открывающий приложение при нажатии на виджет. */
    fun launchAppIntent(context: Context): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        return PendingIntent.getActivity(
            context,
            0,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private const val MAX_BANNER_WIDTH = 720

    private fun avatarCacheFile(context: Context, url: String): File =
        File(context.cacheDir, "widget_avatar_${url.hashCode()}.png")

    private fun bannerCacheFile(context: Context, url: String): File =
        File(context.cacheDir, "widget_banner_${url.hashCode()}.jpg")

    private fun download(url: String): Bitmap? = runCatching {
        val connection = (URL(url).openConnection() as HttpURLConnection).apply {
            connectTimeout = 8000
            readTimeout = 8000
            instanceFollowRedirects = true
            doInput = true
        }
        connection.inputStream.use { BitmapFactory.decodeStream(it) }
    }.getOrNull()

    private fun downloadScaled(url: String, maxWidth: Int): Bitmap? = runCatching {
        val raw = download(url) ?: return@runCatching null
        if (raw.width <= maxWidth) {
            raw
        } else {
            val ratio = maxWidth.toFloat() / raw.width
            val height = (raw.height * ratio).toInt().coerceAtLeast(1)
            Bitmap.createScaledBitmap(raw, maxWidth, height, true)
        }
    }.getOrNull()

    private fun circular(source: Bitmap, sizePx: Int): Bitmap {
        val side = minOf(source.width, source.height)
        val left = (source.width - side) / 2
        val top = (source.height - side) / 2
        val square = Bitmap.createBitmap(source, left, top, side, side)
        val output = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(output)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        canvas.drawCircle(sizePx / 2f, sizePx / 2f, sizePx / 2f, paint)
        paint.xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_IN)
        canvas.drawBitmap(square, null, Rect(0, 0, sizePx, sizePx), paint)
        return output
    }

    private fun initials(name: String, sizePx: Int, bg: Int, fg: Int): Bitmap {
        val output = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(output)
        canvas.drawCircle(sizePx / 2f, sizePx / 2f, sizePx / 2f, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = bg })

        val textPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = fg
            typeface = Typeface.create("sans-serif-medium", Typeface.BOLD)
            textAlign = Paint.Align.CENTER
            textSize = sizePx * 0.40f
        }
        val metrics = textPaint.fontMetrics
        val centerY = sizePx / 2f - (metrics.ascent + metrics.descent) / 2f
        canvas.drawText(initialsOf(name), sizePx / 2f, centerY, textPaint)
        return output
    }

    private fun initialsOf(name: String): String {
        val parts = name.trim().split(" ").filter { it.isNotEmpty() }
        return when {
            parts.isEmpty() -> "?"
            parts.size == 1 -> parts[0].take(1).uppercase()
            else -> (parts[0].take(1) + parts[1].take(1)).uppercase()
        }
    }
}
