package fr.remiverhaeghe.home

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.widget.RemoteViews
import org.json.JSONObject
import java.io.File
import java.util.Locale

/**
 * Widget d'écran d'accueil du plan : les pièces d'un étage dessinées de dessus, chacune colorée
 * par sa température (bleu au froid, ambre au chaud), avec son nom et sa température.
 *
 * Il ne lit que `plan-widget.json`, écrit par le relevé en arrière-plan (la couleur est déjà
 * calculée côté Dart). Aucun réseau. Android le rafraîchit toutes les 30 minutes au mieux ; un
 * toucher ouvre Home.
 */
class PlanWidget : AppWidgetProvider() {

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val bitmap = readRooms(context)?.let { draw(it) }
        val open = context.packageManager.getLaunchIntentForPackage(context.packageName)?.let {
            PendingIntent.getActivity(context, 4, it, PendingIntent.FLAG_IMMUTABLE)
        }
        for (id in ids) {
            val views = RemoteViews(context.packageName, R.layout.plan_widget)
            if (bitmap == null) {
                views.setImageViewBitmap(R.id.plan_image, null)
                views.setTextViewText(R.id.plan_empty, context.getString(R.string.plan_widget_empty))
            } else {
                views.setImageViewBitmap(R.id.plan_image, bitmap)
                views.setTextViewText(R.id.plan_empty, "")
            }
            if (open != null) {
                views.setOnClickPendingIntent(R.id.plan_root, open)
            }
            manager.updateAppWidget(id, views)
        }
    }

    private class Room(val name: String, val temp: Double?, val color: Int, val zones: List<IntArray>)

    private fun readRooms(context: Context): List<Room>? {
        val file = File(context.dataDir, "app_flutter/plan-widget.json")
        if (!file.exists()) {
            return null
        }
        return try {
            val rooms = JSONObject(file.readText()).getJSONArray("pieces")
            (0 until rooms.length()).map {
                val room = rooms.getJSONObject(it)
                val zones = room.getJSONArray("zones")
                Room(
                    room.getString("nom"),
                    if (room.isNull("temp")) null else room.getDouble("temp"),
                    room.getLong("couleur").toInt(),
                    (0 until zones.length()).map { z ->
                        val zone = zones.getJSONArray(z)
                        IntArray(4) { i -> zone.getInt(i) }
                    },
                )
            }.takeIf { it.isNotEmpty() }
        } catch (e: Exception) {
            null
        }
    }

    /** Pièces mises à l'échelle dans une image de 600 × 600, les plus petites lisibles aussi. */
    private fun draw(rooms: List<Room>): Bitmap {
        val size = 600
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val zones = rooms.flatMap { it.zones }
        val left = zones.minOf { it[0] }
        val top = zones.minOf { it[1] }
        val width = zones.maxOf { it[0] + it[2] } - left
        val depth = zones.maxOf { it[1] + it[3] } - top
        val margin = 8f
        val scale = (size - 2 * margin) / maxOf(width, depth)
        val offsetX = (size - width * scale) / 2
        val offsetY = (size - depth * scale) / 2
        val fill = Paint(Paint.ANTI_ALIAS_FLAG)
        val edge = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 4f
            color = Color.parseColor("#1C1B1F")
        }
        val text = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#1C1B1F")
            textAlign = Paint.Align.CENTER
        }
        for (room in rooms) {
            fill.color = room.color
            var biggest = RectF()
            for (zone in room.zones) {
                val rect = RectF(
                    offsetX + (zone[0] - left) * scale,
                    offsetY + (zone[1] - top) * scale,
                    offsetX + (zone[0] + zone[2] - left) * scale,
                    offsetY + (zone[1] + zone[3] - top) * scale,
                )
                canvas.drawRect(rect, fill)
                canvas.drawRect(rect, edge)
                if (rect.width() * rect.height() > biggest.width() * biggest.height()) {
                    biggest = rect
                }
            }
            if (room.temp != null) {
                text.textSize = 34f
                text.isFakeBoldText = true
                canvas.drawText(
                    String.format(Locale.FRANCE, "%.1f°", room.temp),
                    biggest.centerX(),
                    biggest.centerY() + 6f,
                    text,
                )
            }
            text.textSize = 24f
            text.isFakeBoldText = false
            canvas.drawText(room.name, biggest.centerX(), biggest.centerY() + 38f, text)
        }
        return bitmap
    }
}
