package nl.brick.app

import android.content.Context
import android.util.AtomicFile
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.FileNotFoundException
import java.time.LocalDate

/**
 * Het ene bestand met alle gegevens. De app schrijft het, en rekent daarbij vooruit welke taak
 * op welke dag valt. Zo hoeft de widget niets van herhalingen te weten.
 */
object Store {
    var onChange: (() -> Unit)? = null

    private fun file(context: Context) = AtomicFile(File(context.filesDir, "brick.json"))

    @Synchronized
    fun read(context: Context): String? = try {
        String(file(context).readFully())
    } catch (_: FileNotFoundException) {
        null
    }

    @Synchronized
    fun write(context: Context, text: String) {
        val file = file(context)
        val stream = file.startWrite()
        try {
            stream.write(text.toByteArray())
            file.finishWrite(stream)
        } catch (e: Exception) {
            file.failWrite(stream)
            throw e
        }
    }

    fun json(context: Context): JSONObject? = read(context)?.let { JSONObject(it) }

    /** De taken van een dag, of null als er niet zo ver vooruit is gerekend. */
    fun tasksOn(json: JSONObject, day: LocalDate): List<JSONObject>? {
        val ids = json.getJSONObject("days").optJSONArray(day.toString()) ?: return null
        val byId = json.getJSONArray("tasks").objects().associateBy { it.getString("id") }
        return (0 until ids.length()).mapNotNull { byId[ids.getString(it)] }
    }

    fun log(task: JSONObject, day: LocalDate): JSONObject? =
        task.getJSONObject("log").optJSONObject(day.toString())

    /** Zelfde regels als Task.tap in lib/model.dart. */
    @Synchronized
    fun tap(context: Context, id: String, day: LocalDate, onlyOpen: Boolean = false) {
        val json = json(context) ?: return
        val task = json.getJSONArray("tasks").objects().find { it.getString("id") == id } ?: return
        val logs = task.getJSONObject("log")
        val key = day.toString()
        val old = logs.optJSONObject(key)
        val state = old?.optString("state").orEmpty()
        if (onlyOpen && state.isNotEmpty()) return
        val goal = task.optInt("goal", 0)
        when {
            state.isNotEmpty() -> logs.remove(key)
            goal > 1 -> {
                val count = (old?.optInt("count") ?: 0) + 1
                logs.put(key, (old ?: JSONObject()).put("count", count).apply {
                    if (count >= goal) put("state", "done")
                })
            }
            else -> {
                val subs = JSONArray()
                task.getJSONArray("subs").objects().forEach { subs.put(it.getString("id")) }
                logs.put(key, JSONObject().put("state", "done").put("subs", subs))
            }
        }
        write(context, json.toString())
        onChange?.invoke()
    }
}

fun JSONArray.objects(): List<JSONObject> = (0 until length()).map { getJSONObject(it) }
