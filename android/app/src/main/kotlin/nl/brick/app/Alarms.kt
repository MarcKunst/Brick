package nl.brick.app

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import org.json.JSONObject
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.ZoneId

/**
 * Er staat steeds maar een wekker: de eerstvolgende herinnering of middernacht (dan springt de
 * widget naar de nieuwe dag). Gaat hij af, dan zetten we de volgende.
 */
object Alarms {
    const val CHANNEL = "reminders"

    private fun prefs(context: Context) =
        context.getSharedPreferences("alarms", Context.MODE_PRIVATE)

    private fun reminders(context: Context): List<Pair<LocalDateTime, JSONObject>> =
        Store.json(context)?.getJSONArray("reminders")?.objects().orEmpty()
            .map { LocalDateTime.parse(it.getString("at")) to it }

    fun schedule(context: Context) {
        val now = LocalDateTime.now()
        val midnight = now.toLocalDate().plusDays(1).atStartOfDay()
        val next = reminders(context).map { it.first }.filter { it > now }.minOrNull()
        val at = if (next != null && next < midnight) next else midnight
        prefs(context).edit().putString("since", now.toString()).apply()

        val millis = at.atZone(ZoneId.systemDefault()).toInstant().toEpochMilli()
        val manager = context.getSystemService(AlarmManager::class.java)
        val intent = PendingIntent.getBroadcast(
            context, 0,
            Intent(context, ActionReceiver::class.java).setAction(ActionReceiver.ALARM),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        if (manager.canScheduleExactAlarms()) {
            manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, millis, intent)
        } else {
            manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, millis, intent)
        }
    }

    /** Toont wat sinds de vorige keer aan de beurt kwam, hooguit een uur terug. */
    fun fire(context: Context) {
        val now = LocalDateTime.now()
        val since = prefs(context).getString("since", null)
            ?.let { LocalDateTime.parse(it) } ?: now.minusMinutes(1)
        val from = maxOf(since, now.minusHours(1))
        val json = Store.json(context) ?: return
        reminders(context)
            .filter { (at, _) -> at > from && at <= now }
            .forEach { (_, reminder) ->
                val day = LocalDate.parse(reminder.getString("day"))
                val task = json.getJSONArray("tasks").objects()
                    .find { it.getString("id") == reminder.getString("id") }
                val state = task?.let { Store.log(it, day) }?.optString("state").orEmpty()
                if (task != null && state.isEmpty()) notify(context, task, day)
            }
    }

    private fun notify(context: Context, task: JSONObject, day: LocalDate) {
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL, context.getString(R.string.channel_name),
                NotificationManager.IMPORTANCE_HIGH,
            ),
        )
        val id = task.getString("id")
        val open = PendingIntent.getActivity(
            context, 0,
            Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE,
        )
        val done = PendingIntent.getBroadcast(
            context, id.hashCode(),
            ActionReceiver.intent(context, ActionReceiver.DONE, id, day),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val time = task.optStringOrNull("time")
        manager.notify(
            id, 1,
            Notification.Builder(context, CHANNEL)
                .setSmallIcon(R.drawable.ic_brick)
                .setContentTitle("${task.getString("emoji")} ${task.getString("title")}")
                .setContentText(
                    if (time == null) context.getString(R.string.anytime) else "Om $time",
                )
                .setContentIntent(open)
                .setAutoCancel(true)
                .setCategory(Notification.CATEGORY_REMINDER)
                .addAction(
                    Notification.Action.Builder(
                        Icon.createWithResource(context, R.drawable.ic_brick),
                        context.getString(R.string.done), done,
                    ).build(),
                )
                .build(),
        )
    }

    fun cancel(context: Context, id: String) =
        context.getSystemService(NotificationManager::class.java).cancel(id, 1)
}

fun JSONObject.optStringOrNull(key: String): String? = if (isNull(key)) null else getString(key)
