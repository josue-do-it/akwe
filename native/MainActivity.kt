package bj.akwe.akwe

import android.app.*
import android.content.*
import android.os.Build
import android.os.Bundle
import android.provider.Telephony
import io.flutter.embedding.android.FlutterActivity
import java.util.Calendar

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        remind(this)
    }
}

fun remind(c: Context) {
    val at = Calendar.getInstance().apply {
        set(Calendar.HOUR_OF_DAY, 20); set(Calendar.MINUTE, 0)
        if (timeInMillis < System.currentTimeMillis()) add(Calendar.DATE, 1)
    }
    val pi = PendingIntent.getBroadcast(c, 1, Intent(c, Alerts::class.java).setAction("REMIND"), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
    (c.getSystemService(Context.ALARM_SERVICE) as AlarmManager).setInexactRepeating(AlarmManager.RTC_WAKEUP, at.timeInMillis, AlarmManager.INTERVAL_DAY, pi)
}

class Alerts : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        when (i.action) {
            Intent.ACTION_BOOT_COMPLETED -> remind(c)
            "REMIND" -> show(c, 2, "Ton journal du soir", "Détaille tes dépenses du jour.")
            Telephony.Sms.Intents.SMS_RECEIVED_ACTION -> {
                val sms = Telephony.Sms.Intents.getMessagesFromIntent(i)
                val from = sms.firstOrNull()?.originatingAddress?.lowercase() ?: return
                if (from.contains("momo") || from.contains("mobilemoney"))
                    show(c, 3, "Nouveau SMS MoMo", "Touche pour voir ce qu'il te reste.")
            }
        }
    }

    private fun show(c: Context, id: Int, title: String, text: String) {
        val nm = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val b = if (Build.VERSION.SDK_INT >= 26) {
            nm.createNotificationChannel(NotificationChannel("akwe", "Akwɛ", NotificationManager.IMPORTANCE_HIGH))
            Notification.Builder(c, "akwe")
        } else Notification.Builder(c)
        val open = PendingIntent.getActivity(c, 0, Intent(c, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
        nm.notify(id, b.setSmallIcon(c.applicationInfo.icon).setContentTitle(title).setContentText(text).setContentIntent(open).setAutoCancel(true).build())
    }
}
