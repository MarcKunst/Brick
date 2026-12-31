package nl.brick.app

import android.Manifest
import android.app.NotificationManager
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pendingPermission: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "brick")
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "load" -> result.success(Store.read(this))
                "save" -> {
                    Store.write(this, call.arguments as String)
                    BrickWidget.refresh(this)
                    Alarms.schedule(this)
                    result.success(null)
                }
                "askNotifications" -> askNotifications(result)
                "openNotificationSettings" -> {
                    startActivity(
                        Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                            .putExtra(Settings.EXTRA_APP_PACKAGE, packageName),
                    )
                    result.success(null)
                }
                "addWidget" -> {
                    val manager = AppWidgetManager.getInstance(this)
                    result.success(
                        manager.isRequestPinAppWidgetSupported &&
                            manager.requestPinAppWidget(
                                ComponentName(this, BrickWidget::class.java), null, null,
                            ),
                    )
                }
                else -> result.notImplemented()
            }
        }
        // Afgevinkt via widget of melding terwijl de app open is.
        Store.onChange = {
            Handler(Looper.getMainLooper()).post { channel.invokeMethod("changed", null) }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        Store.onChange = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun notificationsOn() =
        getSystemService(NotificationManager::class.java).areNotificationsEnabled()

    private fun askNotifications(result: MethodChannel.Result) {
        val granted = Build.VERSION.SDK_INT < 33 ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        if (granted || pendingPermission != null) {
            result.success(notificationsOn())
            return
        }
        pendingPermission = result
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQUEST)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQUEST) return
        pendingPermission?.success(notificationsOn())
        pendingPermission = null
    }

    private companion object {
        const val REQUEST = 7
    }
}
