package nl.brick.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import java.time.LocalDate

class ActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ALARM -> {
                Alarms.fire(context)
                Alarms.schedule(context)
            }
            INSTALL -> Updater.status(context, intent)
            TAP, DONE -> {
                val id = intent.getStringExtra("id") ?: return
                val day = LocalDate.parse(intent.getStringExtra("day") ?: return)
                Store.tap(context, id, day, onlyOpen = intent.action == DONE)
                Alarms.cancel(context, id)
            }
        }
        BrickWidget.refresh(context)
    }

    companion object {
        const val ALARM = "nl.brick.app.ALARM"
        const val TAP = "nl.brick.app.TAP"
        const val DONE = "nl.brick.app.DONE"
        const val INSTALL = "nl.brick.app.INSTALL"

        fun intent(context: Context, action: String, id: String, day: LocalDate): Intent =
            Intent(context, ActionReceiver::class.java).setAction(action)
                .putExtra("id", id).putExtra("day", day.toString())
    }
}

class SystemReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED,
            -> {
                Alarms.schedule(context)
                BrickWidget.refresh(context)
                if (intent.action == Intent.ACTION_MY_PACKAGE_REPLACED) Updater.replaced(context)
            }
        }
    }
}
