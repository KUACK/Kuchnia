package com.example.kuchnia;

import android.Manifest;
import android.content.Intent;
import android.os.Build;
import android.provider.Settings;

import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;

public class MainActivity extends FlutterActivity {
    private static final int REQUEST_NOTIFICATIONS = 4932;
    private MethodChannel.Result pending;

    @Override public void configureFlutterEngine(FlutterEngine engine) {
        super.configureFlutterEngine(engine);
        new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), "kuchnia/reminders")
            .setMethodCallHandler((call, result) -> {
                try {
                    switch (call.method) {
                        case "allowed":
                            result.success(ExpiryReceiver.allowed(this));
                            break;
                        case "request":
                            if (Build.VERSION.SDK_INT >= 33 && !ExpiryReceiver.allowed(this) && pending == null) {
                                pending = result;
                                requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS}, REQUEST_NOTIFICATIONS);
                            } else {
                                result.success(ExpiryReceiver.allowed(this));
                            }
                            break;
                        case "settings":
                            Intent settings = Build.VERSION.SDK_INT >= 26
                                ? new Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                    .putExtra(Settings.EXTRA_APP_PACKAGE, getPackageName())
                                : new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                    android.net.Uri.parse("package:" + getPackageName()));
                            startActivity(settings);
                            result.success(true);
                            break;
                        case "schedule":
                            ExpiryReceiver.replace(this, (String) call.arguments);
                            result.success(true);
                            break;
                        case "clear":
                            ExpiryReceiver.replace(this, null);
                            result.success(true);
                            break;
                        default:
                            result.notImplemented();
                    }
                } catch (Exception e) {
                    pending = null;
                    result.error("reminders", e.getMessage(), null);
                }
            });
    }

    @Override public void onRequestPermissionsResult(int code, String[] permissions, int[] results) {
        super.onRequestPermissionsResult(code, permissions, results);
        if (code == REQUEST_NOTIFICATIONS && pending != null) {
            pending.success(ExpiryReceiver.allowed(this));
            pending = null;
        }
    }
}
