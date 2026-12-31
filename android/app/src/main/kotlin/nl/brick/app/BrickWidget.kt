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
import android.graphics.RectF
import android.text.SpannableString
import android.text.style.StrikethroughSpan
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.time.LocalDate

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

        private fun build(context: Context): RemoteViews {
            val day = LocalDate.now()
            val json = Store.json(context)
            val tasks = json?.let { Store.tasksOn(it, day) }
            val colors = json?.getJSONArray("colors")
            fun color(task: JSONObject) = colors!!.getLong(task.getInt("color")).toInt()
            fun state(task: JSONObject) = Store.log(task, day)?.optString("state").orEmpty()

            val views = RemoteViews(context.packageName, R.layout.brick_widget)
            views.setOnClickPendingIntent(
                R.id.header,
                PendingIntent.getActivity(
                    context, 0,
                    Intent(context, MainActivity::class.java)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                    PendingIntent.FLAG_IMMUTABLE,
                ),
            )

            // Wat je overslaat telt niet mee, net als Store.countedOn in lib/store.dart.
            val counted = tasks.orEmpty().filter { state(it) != "skipped" }
            val filled = counted.filter { state(it) == "done" }.map { color(it) }
            views.setTextViewText(
                R.id.count, if (counted.isEmpty()) "" else "${filled.size}/${counted.size}",
            )
            views.setViewVisibility(
                R.id.wall, if (counted.isEmpty()) View.GONE else View.VISIBLE,
            )
            if (counted.isNotEmpty()) {
                views.setImageViewBitmap(
                    R.id.wall, wall(filled, counted.size, context.getColor(R.color.widget_empty)),
                )
            }

            // Open taken bovenaan, wat klaar is zakt naar onderen.
            val items = RemoteViews.RemoteCollectionItems.Builder().setHasStableIds(true)
            tasks.orEmpty().sortedBy { state(it).isNotEmpty() }.forEach { task ->
                items.addItem(
                    task.getString("id").hashCode().toLong(),
                    row(context, task, day, state(task), color(task)),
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
            context: Context, task: JSONObject, day: LocalDate, state: String, color: Int,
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

            row.setColorStateList(
                R.id.row, "setBackgroundTintList",
                ColorStateList.valueOf(
                    if (open) color else context.getColor(R.color.widget_done),
                ),
            )
            val text = context.getColor(if (open) R.color.ink else R.color.widget_muted)
            row.setTextColor(R.id.title, text)
            row.setTextColor(R.id.info, text)
            row.setImageViewResource(
                R.id.check, if (state == "done") R.drawable.ic_check_on else R.drawable.ic_check_off,
            )
            row.setColorStateList(R.id.check, "setImageTintList", ColorStateList.valueOf(text))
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
