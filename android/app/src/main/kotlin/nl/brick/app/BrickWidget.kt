package nl.brick.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.ColorStateList
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Typeface
import android.graphics.drawable.Icon
import android.text.SpannableString
import android.text.style.StrikethroughSpan
import android.util.SizeF
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.time.LocalDate
import kotlin.math.asin
import kotlin.math.cos
import kotlin.math.sin

private const val INK = 0xFF14202B.toInt()

private class Palette(
    val background: Int, val text: Int, val muted: Int, val empty: Int, val done: Int,
)

private val LIGHT = Palette(
    background = 0xFFFFFFFF.toInt(), text = INK, muted = 0xFF5B6975.toInt(),
    empty = 0xFFDDE4E9.toInt(), done = 0xFFEDF1F4.toInt(),
)
private val DARK = Palette(
    background = 0xFF141D26.toInt(), text = 0xFFEEF3F6.toInt(), muted = 0xFF9AA8B4.toInt(),
    empty = 0xFF2B3845.toInt(), done = 0xFF1F2A35.toInt(),
)

/**
 * De gekozen kleuren: 'light', 'system' of anders donker. Bij 'system' krijgt Android beide
 * varianten mee en wisselt het startscherm zelf.
 */
private class Look(private val theme: String) {
    private val fixed = if (theme == "light") LIGHT else DARK

    fun text(views: RemoteViews, id: Int, pick: (Palette) -> Int) =
        if (theme == "system") views.setColorInt(id, "setTextColor", pick(LIGHT), pick(DARK))
        else views.setTextColor(id, pick(fixed))

    fun tint(views: RemoteViews, id: Int, method: String, pick: (Palette) -> Int) {
        fun list(palette: Palette) = ColorStateList.valueOf(pick(palette))
        if (theme == "system") views.setColorStateList(id, method, list(LIGHT), list(DARK))
        else views.setColorStateList(id, method, list(fixed))
    }

    fun image(views: RemoteViews, id: Int, draw: (Palette) -> Bitmap) {
        if (theme == "system") {
            views.setIcon(
                id, "setImageIcon",
                Icon.createWithBitmap(draw(LIGHT)), Icon.createWithBitmap(draw(DARK)),
            )
        } else {
            views.setImageViewBitmap(id, draw(fixed))
        }
    }
}

class BrickWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        manager.updateAppWidget(ids, build(context))
    }

    companion object {
        fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, BrickWidget::class.java))
            if (ids.isNotEmpty()) manager.updateAppWidget(ids, build(context))
        }

        /** Smal: een lijst met een muurtje erboven. Breed: een boog met de lijst ernaast. */
        private fun build(context: Context): RemoteViews = RemoteViews(
            mapOf(
                SizeF(140f, 100f) to views(context, R.layout.brick_widget),
                SizeF(270f, 100f) to views(context, R.layout.brick_widget_wide),
            ),
        )

        private fun views(context: Context, layout: Int): RemoteViews {
            val day = LocalDate.now()
            val json = Store.json(context)
            val tasks = json?.let { Store.tasksOn(it, day) }
            val colors = json?.getJSONArray("colors")
            val look = Look(json?.optString("widget").orEmpty())
            fun color(task: JSONObject) = colors!!.getLong(task.getInt("color")).toInt()
            fun state(task: JSONObject) = Store.log(task, day)?.optString("state").orEmpty()

            val views = RemoteViews(context.packageName, layout)
            look.tint(views, android.R.id.background, "setBackgroundTintList") { it.background }
            look.text(views, R.id.empty) { it.muted }

            // Wat je overslaat telt niet mee, net als Store.countedOn in lib/store.dart.
            val counted = tasks.orEmpty().filter { state(it) != "skipped" }
            val filled = counted.filter { state(it) == "done" }.map { color(it) }
            val top = if (layout == R.layout.brick_widget_wide) {
                look.image(views, R.id.gauge) { Gauge.draw(context, filled, counted.size, it) }
                views.setContentDescription(
                    R.id.gauge,
                    if (counted.isEmpty()) context.getString(R.string.widget_free)
                    else context.getString(R.string.widget_progress, filled.size, counted.size),
                )
                R.id.gauge
            } else {
                look.text(views, R.id.name) { it.text }
                look.text(views, R.id.count) { it.text }
                views.setTextViewText(
                    R.id.count, if (counted.isEmpty()) "" else "${filled.size}/${counted.size}",
                )
                views.setViewVisibility(
                    R.id.wall, if (counted.isEmpty()) View.GONE else View.VISIBLE,
                )
                if (counted.isNotEmpty()) {
                    look.image(views, R.id.wall) { wall(filled, counted.size, it.empty) }
                }
                R.id.header
            }
            views.setOnClickPendingIntent(
                top,
                PendingIntent.getActivity(
                    context, 0,
                    Intent(context, MainActivity::class.java)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                    PendingIntent.FLAG_IMMUTABLE,
                ),
            )

            // Open taken bovenaan, wat klaar is zakt naar onderen.
            val items = RemoteViews.RemoteCollectionItems.Builder().setHasStableIds(true)
            tasks.orEmpty().sortedBy { state(it).isNotEmpty() }.forEach { task ->
                items.addItem(
                    task.getString("id").hashCode().toLong(),
                    row(context, look, task, day, state(task), color(task)),
                )
            }
            views.setRemoteAdapter(R.id.list, items.build())
            views.setPendingIntentTemplate(
                R.id.list,
                PendingIntent.getBroadcast(
                    context, 1,
                    Intent(context, ActionReceiver::class.java).setAction(ActionReceiver.TAP),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE,
                ),
            )
            views.setTextViewText(
                R.id.empty,
                context.getString(
                    if (json != null && tasks == null) R.string.widget_stale
                    else R.string.widget_empty,
                ),
            )
            views.setEmptyView(R.id.list, R.id.empty)
            return views
        }

        private fun row(
            context: Context, look: Look, task: JSONObject, day: LocalDate, state: String,
            color: Int,
        ): RemoteViews {
            val open = state.isEmpty()
            val row = RemoteViews(context.packageName, R.layout.brick_widget_row)
            val title = SpannableString(task.getString("title"))
            if (state == "done") title.setSpan(StrikethroughSpan(), 0, title.length, 0)
            row.setTextViewText(R.id.emoji, task.getString("emoji"))
            row.setTextViewText(R.id.title, title)

            val goal = task.optInt("goal", 0)
            val count = Store.log(task, day)?.optInt("count") ?: 0
            val info = listOfNotNull(
                task.optStringOrNull("time"),
                if (goal > 1) "$count/$goal ${task.optString("unit")}".trim() else null,
                if (state == "skipped") context.getString(R.string.skipped) else null,
            ).joinToString("  ")
            row.setTextViewText(R.id.info, info)
            row.setViewVisibility(R.id.info, if (info.isEmpty()) View.GONE else View.VISIBLE)

            look.tint(row, R.id.row, "setBackgroundTintList") { if (open) color else it.done }
            val text = { it: Palette -> if (open) INK else it.muted }
            look.text(row, R.id.title, text)
            look.text(row, R.id.info, text)
            look.tint(row, R.id.check, "setImageTintList", text)
            row.setImageViewResource(
                R.id.check, if (state == "done") R.drawable.ic_check_on else R.drawable.ic_check_off,
            )
            row.setContentDescription(
                R.id.check, context.getString(if (open) R.string.done else R.string.undo),
            )
            row.setOnClickFillInIntent(
                R.id.row,
                Intent().putExtra("id", task.getString("id")).putExtra("day", day.toString()),
            )
            return row
        }

        /** Een laag muur: elke taak een steen, gelegde stenen in hun eigen kleur. */
        private fun wall(filled: List<Int>, total: Int, empty: Int): Bitmap {
            val width = 900
            val height = 36
            val gap = 10f
            val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG)
            val brick = (width - gap * (total - 1)) / total
            repeat(total) { i ->
                paint.color = filled.getOrNull(i) ?: empty
                val x = i * (brick + gap)
                canvas.drawRoundRect(RectF(x, 0f, x + brick, height.toFloat()), 10f, 10f, paint)
            }
            return bitmap
        }
    }
}

/** De dag als een boog van stenen, met het percentage erin. */
private object Gauge {
    private const val SIZE = 420
    private const val START = 135.0
    private const val SWEEP = 270.0
    private val PILE = intArrayOf(
        0xFFFF9CCB.toInt(), 0xFF4FD8B0.toInt(), 0xFF6DBBFF.toInt(),
        0xFFFF8A6E.toInt(), 0xFFFFC233.toInt(),
    )

    private const val OUTER = 206.0
    private const val INNER = 166.0

    /**
     * Steen [i] van [count]: een stuk van de ring met ronde hoeken. De zijkanten lopen evenwijdig
     * aan de voeg, zodat die overal even breed is. tool/gauge.py tekent hetzelfde.
     */
    private fun brick(i: Int, count: Int): Path {
        val step = SWEEP / count
        val from = START + i * step
        val to = from + step
        val width = INNER * Math.toRadians(step)
        val gap = minOf(10.0, width * .25)
        val r = minOf(8.0, (width - gap) * .25)
        // Hoeveel graden het midden van een hoek van de voeg af ligt.
        val outer = Math.toDegrees(asin((gap / 2 + r) / (OUTER - r)))
        val inner = Math.toDegrees(asin((gap / 2 + r) / (INNER + r)))

        val path = Path()
        fun arc(x: Double, y: Double, radius: Double, start: Double, sweep: Double) = path.arcTo(
            (x - radius).toFloat(), (y - radius).toFloat(),
            (x + radius).toFloat(), (y + radius).toFloat(),
            start.toFloat(), sweep.toFloat(), false,
        )
        val middle = SIZE / 2.0
        fun corner(distance: Double, angle: Double, start: Double, sweep: Double) = arc(
            middle + distance * cos(Math.toRadians(angle)),
            middle + distance * sin(Math.toRadians(angle)), r, start, sweep,
        )
        arc(middle, middle, OUTER, from + outer, step - 2 * outer)
        corner(OUTER - r, to - outer, to - outer, 90 + outer)
        corner(INNER + r, to - inner, to + 90, 90 - inner)
        arc(middle, middle, INNER, to - inner, -(step - 2 * inner))
        corner(INNER + r, from + inner, from + inner + 180, 90 - inner)
        corner(OUTER - r, from + outer, from - 90, 90 + outer)
        path.close()
        return path
    }

    fun draw(context: Context, filled: List<Int>, total: Int, palette: Palette): Bitmap {
        val bitmap = Bitmap.createBitmap(SIZE, SIZE, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        val count = maxOf(total, 1)
        repeat(count) { i ->
            paint.color = filled.getOrNull(i) ?: palette.empty
            canvas.drawPath(brick(i, count), paint)
        }

        fun font(name: String) =
            Typeface.createFromAsset(context.assets, "flutter_assets/assets/fonts/$name.ttf")
        paint.textAlign = Paint.Align.CENTER
        paint.typeface = font("Bricolage-800")
        paint.textSize = 100f
        paint.color = palette.text
        val middle = SIZE / 2f
        canvas.drawText(
            if (total == 0) context.getString(R.string.widget_free)
            else "${filled.size * 100 / total}%",
            middle, 226f, paint,
        )
        if (total > 0) {
            paint.typeface = font("Instrument-600")
            paint.textSize = 38f
            paint.color = palette.muted
            canvas.drawText(
                context.getString(R.string.widget_count, filled.size, total), middle, 278f, paint,
            )
        }

        // Het stapeltje uit het icoon, in de opening onderaan.
        val rows = listOf(1, 2, 2)
        var n = 0
        rows.forEachIndexed { y, bricks ->
            val widths = when {
                bricks == 1 -> listOf(56f)
                y == 1 -> listOf(34f, 56f)
                else -> listOf(56f, 34f)
            }
            var x = middle - 47f
            widths.forEach { width ->
                paint.color = PILE[n++]
                val top = 330f + y * 28f
                canvas.drawRoundRect(RectF(x, top, x + width, top + 24f), 6f, 6f, paint)
                x += width + 4f
            }
        }
        return bitmap
    }
}
