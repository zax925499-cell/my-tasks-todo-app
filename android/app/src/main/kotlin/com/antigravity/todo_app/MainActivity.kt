package com.antigravity.todo_app

import android.content.Context
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.antigravity.todo_app/storage"
    private val prefsName = "todo_app_prefs"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val prefs = getSharedPreferences(prefsName, Context.MODE_PRIVATE)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getString" -> {
                        val key = call.argument<String>("key")
                        if (key == null) {
                            result.error("INVALID_ARGS", "Missing key", null)
                        } else {
                            result.success(prefs.getString(key, null))
                        }
                    }

                    "setString" -> {
                        val key = call.argument<String>("key")
                        val value = call.argument<String>("value")
                        if (key == null || value == null) {
                            result.error("INVALID_ARGS", "Missing key or value", null)
                        } else {
                            prefs.edit().putString(key, value).apply()
                            result.success(true)
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }
}
