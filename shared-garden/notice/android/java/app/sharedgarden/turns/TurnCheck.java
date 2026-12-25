package app.sharedgarden.turns;

import android.app.ActivityManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.job.JobInfo;
import android.app.job.JobParameters;
import android.app.job.JobScheduler;
import android.app.job.JobService;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Build;
import android.util.Log;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;

/**
 * "Your turn" while the app is closed: about every 15 minutes, ask the match server about this
 * phone's matches and show a notification for news it has not seen. The app writes
 * turn_notice.json (see online/turn_notice.gd) and asks for this job; no push service is used.
 */
public class TurnCheck extends JobService {
    private static final int JOB = 4101;
    private static final long EVERY_MS = 15 * 60 * 1000L;
    private static final String TAG = "TurnCheck";
    private static final String CHANNEL = "turns";

    /** Asks for the job once; asking again keeps the one already waiting. */
    public static void schedule(Context context) {
        JobScheduler scheduler = (JobScheduler) context.getSystemService(Context.JOB_SCHEDULER_SERVICE);
        if (scheduler.getPendingJob(JOB) != null) {
            return;
        }
        scheduler.schedule(new JobInfo.Builder(JOB, new ComponentName(context, TurnCheck.class))
                .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                .setPeriodic(EVERY_MS)
                .setPersisted(true)
                .build());
    }

    public static void cancel(Context context) {
        ((JobScheduler) context.getSystemService(Context.JOB_SCHEDULER_SERVICE)).cancel(JOB);
    }

    @Override
    public boolean onStartJob(final JobParameters parameters) {
        new Thread(() -> {
            try {
                check();
            } catch (Exception error) {
                Log.i(TAG, "not checked: " + error.getClass().getSimpleName());
            } finally {
                jobFinished(parameters, false);
            }
        }).start();
        return true;
    }

    @Override
    public boolean onStopJob(JobParameters parameters) {
        return false;
    }

    private void check() throws Exception {
        ActivityManager.RunningAppProcessInfo process = new ActivityManager.RunningAppProcessInfo();
        ActivityManager.getMyMemoryState(process);
        if (process.importance == ActivityManager.RunningAppProcessInfo.IMPORTANCE_FOREGROUND) {
            return; // the game is on screen and shows it itself
        }
        File file = new File(getFilesDir(), "turn_notice.json");
        if (!file.exists()) {
            return;
        }
        JSONObject told;
        try (InputStream in = new FileInputStream(file)) {
            told = new JSONObject(read(in));
        }
        String server = told.optString("server");
        if (server.isEmpty()) {
            return;
        }
        JSONObject words = told.getJSONObject("words");
        SharedPreferences noted = getSharedPreferences("turn_check", Context.MODE_PRIVATE);

        JSONArray matches = told.optJSONArray("matches");
        for (int i = 0; matches != null && i < matches.length(); i++) {
            JSONObject match = matches.getJSONObject(i);
            String code = match.getString("code");
            JSONObject view = get(server + "/v1/matches/" + code, match.getString("key"));
            if (view == null) {
                continue;
            }
            int rev = view.optInt("rev");
            int seen = Math.max(match.optInt("seen_rev"), noted.getInt(code, 0));
            if (rev <= seen) {
                continue;
            }
            String name = match.optString("name");
            String line = news(view, words, code, name);
            if (line != null) {
                show(words, code.hashCode(), line);
                noted.edit().putInt(code, rev).apply();
            }
        }

        String session = told.optString("session");
        if (session.isEmpty()) {
            return;
        }
        JSONObject me = get(server + "/v1/me", session);
        JSONArray invites = me == null ? null : me.optJSONArray("invites");
        String seen = String.valueOf(told.optJSONArray("seen_invites"));
        for (int i = 0; invites != null && i < invites.length(); i++) {
            JSONObject invite = invites.getJSONObject(i);
            String id = invite.getString("id");
            if (seen.contains(id) || noted.contains("invite " + id)) {
                continue;
            }
            show(words, id.hashCode(), words.getString("invite").replace("{name}", invite.optString("from")));
            noted.edit().putInt("invite " + id, 1).apply();
        }
    }

    /** What to say about a match that changed, or null if it needs nothing from this gardener. */
    private static String news(JSONObject view, JSONObject words, String code, String name) throws Exception {
        String status = view.optString("status");
        int you = view.optInt("you");
        if (status.equals("playing") && view.optInt("turn", -1) == you) {
            return name.isEmpty() ? words.getString("turn").replace("{code}", code)
                    : words.getString("turn_name").replace("{name}", name);
        }
        if (status.equals("over")) {
            JSONObject rematch = view.optJSONObject("rematch");
            if (rematch != null && rematch.optBoolean("friend") && !rematch.optBoolean("you")) {
                return words.getString("rematch");
            }
            if (!view.isNull("resigned") && view.optInt("resigned", you) != you) {
                return words.getString("resigned");
            }
        }
        return null;
    }

    private static JSONObject get(String address, String key) {
        HttpURLConnection connection = null;
        try {
            connection = (HttpURLConnection) new URL(address).openConnection();
            connection.setConnectTimeout(10000);
            connection.setReadTimeout(10000);
            connection.setInstanceFollowRedirects(false);
            connection.setRequestProperty("Authorization", "Bearer " + key);
            if (connection.getResponseCode() != 200) {
                return null;
            }
            try (InputStream in = connection.getInputStream()) {
                return new JSONObject(read(in));
            }
        } catch (Exception error) {
            return null;
        } finally {
            if (connection != null) {
                connection.disconnect();
            }
        }
    }

    private static String read(InputStream in) throws Exception {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        byte[] buffer = new byte[4096];
        int count;
        while ((count = in.read(buffer)) > 0 && out.size() < 1 << 20) {
            out.write(buffer, 0, count);
        }
        return out.toString("UTF-8");
    }

    private void show(JSONObject words, int id, String line) {
        NotificationManager manager = (NotificationManager) getSystemService(Context.NOTIFICATION_SERVICE);
        Notification.Builder builder;
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(new NotificationChannel(CHANNEL,
                    words.optString("channel"), NotificationManager.IMPORTANCE_DEFAULT));
            builder = new Notification.Builder(this, CHANNEL);
        } else {
            builder = new Notification.Builder(this);
        }
        Intent open = getPackageManager().getLaunchIntentForPackage(getPackageName());
        int icon = getResources().getIdentifier("ic_turn", "drawable", getPackageName());
        builder.setSmallIcon(icon != 0 ? icon : getApplicationInfo().icon)
                .setContentTitle(words.optString("title"))
                .setContentText(line)
                .setAutoCancel(true)
                .setContentIntent(PendingIntent.getActivity(this, 0, open, PendingIntent.FLAG_IMMUTABLE));
        manager.notify(id, builder.build());
    }
}
