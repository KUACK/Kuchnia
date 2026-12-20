package com.example.kuchnia;

import android.app.AlarmManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Build;
import android.util.Log;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.util.Calendar;
import java.util.Iterator;

/** One inexact alarm at a time. Never reads Firebase or needs a running Flutter engine. */
public final class ExpiryReceiver extends BroadcastReceiver {
    private static final String CHANNEL = "pantry_dates";
    private static final String ALARM = "com.example.kuchnia.EXPIRY";
    private static final int ID = 510;
    private static final int FLAGS = PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT;

    private static SharedPreferences store(Context c) {
        return c.getSharedPreferences("kitchen_reminders", Context.MODE_PRIVATE);
    }

    static boolean allowed(Context c) {
        NotificationManager manager = c.getSystemService(NotificationManager.class);
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(new NotificationChannel(
                CHANNEL, "Terminy produktów", NotificationManager.IMPORTANCE_DEFAULT));
            if (manager.getNotificationChannel(CHANNEL).getImportance() == NotificationManager.IMPORTANCE_NONE) {
                return false;
            }
        }
        return Build.VERSION.SDK_INT < 24 || manager.areNotificationsEnabled();
    }

    private static PendingIntent alarm(Context c) {
        return PendingIntent.getBroadcast(c, ID, new Intent(c, ExpiryReceiver.class).setAction(ALARM), FLAGS);
    }

    static void replace(Context c, String plan) throws JSONException {
        SharedPreferences prefs = store(c);
        if (plan == null) {
            c.getSystemService(AlarmManager.class).cancel(alarm(c));
            c.getSystemService(NotificationManager.class).cancel(ID);
            prefs.edit().clear().apply();
            return;
        }
        String account = new JSONObject(plan).getString("account");
        if (!account.equals(prefs.getString("account", ""))) {
            c.getSystemService(NotificationManager.class).cancel(ID);
            prefs.edit().clear().apply();
        }
        prefs.edit().putString("account", account).putString("plan", plan).apply();
        refresh(c, false);
    }

    @Override public void onReceive(Context c, Intent intent) {
        try {
            refresh(c, ALARM.equals(intent.getAction()));
        } catch (JSONException e) {
            Log.w("Kuchnia", "Niepoprawny plan przypomnień", e);
        }
    }

    private static void refresh(Context c, boolean ringing) throws JSONException {
        SharedPreferences prefs = store(c);
        String plan = prefs.getString("plan", null);
        if (plan == null) return;
        JSONObject data = new JSONObject(plan);
        JSONObject groups = data.getJSONObject("groups");
        int minutes = data.getInt("minutes");
        Calendar now = Calendar.getInstance();
        int today = now.get(Calendar.YEAR) * 10000 + (now.get(Calendar.MONTH) + 1) * 100 + now.get(Calendar.DAY_OF_MONTH);
        int delivered = prefs.getInt("delivered", 0);
        int pending = prefs.getInt("pending", 0);
        long next = Long.MAX_VALUE;
        int nextDay = 0;
        for (Iterator<String> it = groups.keys(); it.hasNext();) {
            String key = it.next();
            int date = Integer.parseInt(key);
            if (date < today || date == delivered) continue;
            Calendar when = Calendar.getInstance();
            when.clear();
            when.set(date / 10000, date / 100 % 100 - 1, date % 100, minutes / 60, minutes % 60);
            long time = when.getTimeInMillis();
            if (time <= now.getTimeInMillis()) {
                // A sync or reboot can happen while Android is deferring an alarm.
                if (date == pending) {
                    if (ringing) {
                        if (allowed(c)) show(c, groups.getJSONObject(key));
                        prefs.edit().putInt("delivered", date).apply();
                    } else {
                        next = now.getTimeInMillis() + 1000;
                        nextDay = date;
                    }
                }
            } else if (time < next) {
                next = time;
                nextDay = date;
            }
        }
        AlarmManager alarms = c.getSystemService(AlarmManager.class);
        prefs.edit().putInt("pending", nextDay).apply();
        if (nextDay == 0) alarms.cancel(alarm(c));
        else alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, alarm(c));
    }

    @SuppressWarnings("deprecation")
    private static void show(Context c, JSONObject group) throws JSONException {
        int count = group.getInt("count");
        JSONArray lines = group.getJSONArray("lines");
        Notification.Builder builder = Build.VERSION.SDK_INT >= 26
            ? new Notification.Builder(c, CHANNEL) : new Notification.Builder(c);
        Notification.InboxStyle style = new Notification.InboxStyle();
        for (int i = 0; i < lines.length(); i++) style.addLine(lines.getString(i));
        if (count > lines.length()) style.setSummaryText("Pozostałe produkty: " + (count - lines.length()));
        Intent launch = new Intent(c, MainActivity.class).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        Notification notification = builder.setSmallIcon(R.drawable.ic_reminder)
            .setContentTitle("Najbliższe terminy · " + count)
            .setContentText(lines.getString(0))
            .setStyle(style)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setAutoCancel(true)
            .setContentIntent(PendingIntent.getActivity(c, ID, launch, FLAGS))
            .build();
        c.getSystemService(NotificationManager.class).notify(ID, notification);
    }
}
