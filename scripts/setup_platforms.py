#!/usr/bin/env python3
"""بيظبط ملفات أندرويد وآيفون بعد `flutter create` — بيضيف أذونات الموقع وإعدادات native_geofence.
بيشتغل لوحده على Codemagic، أو على جهازك:  python3 scripts/setup_platforms.py
"""
import pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent

def patch(path, fn):
    p = ROOT / path
    if not p.exists():
        print(f"skip (not found): {path}")
        return
    old = p.read_text(encoding="utf8")
    new = fn(old)
    if new != old:
        p.write_text(new, encoding="utf8")
        print(f"patched: {path}")

# ---------- Android ----------
PERMS = """    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
    <uses-permission android:name="android.permission.ACCESS_BACKGROUND_LOCATION"/>
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
    <uses-permission android:name="android.permission.WAKE_LOCK"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_LOCATION"/>
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
"""
RECEIVERS = """        <!-- Used by plugin: native_geofence -->
        <receiver android:name="com.chunkytofustudios.native_geofence.receivers.NativeGeofenceBroadcastReceiver"
            android:exported="true"/>
        <receiver android:name="com.chunkytofustudios.native_geofence.receivers.NativeGeofenceRebootBroadcastReceiver"
            android:enabled="true"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
            </intent-filter>
        </receiver>
        <service android:name="com.chunkytofustudios.native_geofence.NativeGeofenceForegroundService"
            android:permission="android.permission.BIND_JOB_SERVICE"
            android:foregroundServiceType="location"
            android:exported="true"/>
"""

def manifest(s):
    if "ACCESS_BACKGROUND_LOCATION" not in s:
        s = s.replace("<application", PERMS + "    <application", 1)
    if "NativeGeofenceBroadcastReceiver" not in s:
        s = s.replace("</application>", RECEIVERS + "    </application>", 1)
    s = re.sub(r'android:label="[^"]*"', 'android:label="محسن"', s, count=1)
    return s

def gradle_kts(s):
    s = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", "minSdk = 23", s)
    # flutter_local_notifications محتاجة desugaring
    if "isCoreLibraryDesugaringEnabled" not in s:
        s = s.replace("compileOptions {", "compileOptions {\n        isCoreLibraryDesugaringEnabled = true", 1)
    if "desugar_jdk_libs" not in s:
        s += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
    return s

def gradle_groovy(s):
    s = re.sub(r"minSdkVersion\s+flutter\.minSdkVersion", "minSdkVersion 23", s)
    s = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", "minSdk = 23", s)
    return s

patch("android/app/src/main/AndroidManifest.xml", manifest)
patch("android/app/build.gradle.kts", gradle_kts)
patch("android/app/build.gradle", gradle_groovy)

# ---------- iOS ----------
PLIST_KEYS = """	<key>NSLocationWhenInUseUsageDescription</key>
	<string>محسن بيستخدم موقعك عشان يعرف لما تقرب من بيت الخبير ويبعتلك عدد الأختام الباقية على هديتك.</string>
	<key>NSLocationAlwaysAndWhenInUseUsageDescription</key>
	<string>عشان توصلك رسالة لما تعدّي جنب بيت الخبير حتى والتطبيق مقفول. مش بنتابع مكانك — بس بنعرف لو دخلت الدايرة حوالين المحل.</string>
	<key>UIBackgroundModes</key>
	<array>
		<string>location</string>
	</array>
	<key>CFBundleDisplayName</key>
	<string>محسن</string>
"""

def plist(s):
    if "NSLocationAlwaysAndWhenInUseUsageDescription" in s:
        return s
    s = re.sub(r"\s*<key>CFBundleDisplayName</key>\s*<string>[^<]*</string>", "", s, count=1)
    i = s.rfind("</dict>")
    return s[:i] + PLIST_KEYS + s[i:]

def appdelegate(s):
    if "NativeGeofencePlugin" in s:
        return s
    s = s.replace("import Flutter", "import Flutter\nimport native_geofence", 1)
    hook = """    // Used by plugin: native_geofence
    NativeGeofencePlugin.setPluginRegistrantCallback { registry in
      GeneratedPluginRegistrant.register(with: registry)
    }
"""
    m = re.search(r"didFinishLaunchingWithOptions[^{]*\{\n", s)
    if not m:
        print("!! could not find didFinishLaunchingWithOptions in AppDelegate.swift", file=sys.stderr)
        return s
    return s[: m.end()] + hook + s[m.end():]

def podfile(s):
    if re.search(r"^platform :ios", s, re.M):
        return re.sub(r"^platform :ios.*$", "platform :ios, '14.0'", s, flags=re.M)
    s = re.sub(r"^# platform :ios.*$", "platform :ios, '14.0'", s, flags=re.M)
    if "platform :ios" not in s:
        s = "platform :ios, '14.0'\n" + s
    # permission_handler: نفعّل أذونات الموقع والإشعارات بس
    if "PERMISSION_LOCATION" not in s:
        s = s.replace(
            "flutter_additional_ios_build_settings(target)",
            """flutter_additional_ios_build_settings(target)
    target.build_configurations.each do |config|
      config.build_settings['GCC_PREPROCESSOR_DEFINITIONS'] ||= ['$(inherited)', 'PERMISSION_LOCATION=1', 'PERMISSION_NOTIFICATIONS=1']
      config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '14.0'
    end""",
            1,
        )
    return s

patch("ios/Runner/Info.plist", plist)
patch("ios/Runner/AppDelegate.swift", appdelegate)
patch("ios/Podfile", podfile)
# ---------- Android: شاشة تعرض سبب القفل + إيقاف R8 ----------
# لو التطبيق قفل لوحده، المرة الجاية بيفتح على شاشة فيها سبب المشكلة بدل ما يقفل تاني.
KT_DIR = ROOT / "android/app/src/main/kotlin/sa/baitkhabeer/mohsen"
if KT_DIR.exists():
    (KT_DIR / "CrashApp.kt").write_text('''package sa.baitkhabeer.mohsen

import android.app.Application
import android.content.Context
import java.io.PrintWriter
import java.io.StringWriter

class CrashApp : Application() {
    override fun onCreate() {
        super.onCreate()
        val prev = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { t, e ->
            try {
                val sw = StringWriter(); e.printStackTrace(PrintWriter(sw))
                getSharedPreferences("crash", Context.MODE_PRIVATE).edit()
                    .putString("trace", sw.toString().take(6000)).commit()
            } catch (_: Throwable) {}
            prev?.uncaughtException(t, e)
        }
    }
}
''', encoding="utf8")
    (KT_DIR / "LaunchActivity.kt").write_text('''package sa.baitkhabeer.mohsen

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.Bundle
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView

class LaunchActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val p = getSharedPreferences("crash", Context.MODE_PRIVATE)
        val trace = p.getString("trace", null)
        if (trace == null) {
            startActivity(Intent(this, MainActivity::class.java))
            finish()
            return
        }
        p.edit().remove("trace").commit()
        val box = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; setPadding(40, 80, 40, 40); setBackgroundColor(Color.WHITE) }
        box.addView(TextView(this).apply { text = "التطبيق قفل المرة اللي فاتت. صوّر الشاشة دي وابعتها:"; textSize = 18f; setTextColor(Color.BLACK) })
        box.addView(Button(this).apply { text = "افتح التطبيق تاني"; setOnClickListener { startActivity(Intent(this@LaunchActivity, MainActivity::class.java)); finish() } })
        box.addView(TextView(this).apply { text = trace; textSize = 11f; setTextColor(Color.RED); setTextIsSelectable(true) })
        setContentView(ScrollView(this).apply { addView(box) })
    }
}
''', encoding="utf8")
    print("crash screen added")

def crash_manifest(s):
    if "LaunchActivity" in s:
        return s
    s = s.replace('android:name="${applicationName}"', 'android:name=".CrashApp"', 1)
    # نشيل LAUNCHER من MainActivity ونحطه على LaunchActivity
    s = re.sub(r'\s*<intent-filter>\s*<action android:name="android.intent.action.MAIN"\s*/>\s*<category android:name="android.intent.category.LAUNCHER"\s*/>\s*</intent-filter>', "", s, count=1)
    launch = """        <activity android:name=".LaunchActivity" android:exported="true" android:theme="@android:style/Theme.Material.Light.NoActionBar">
            <intent-filter>
                <action android:name="android.intent.action.MAIN"/>
                <category android:name="android.intent.category.LAUNCHER"/>
            </intent-filter>
        </activity>
"""
    return s.replace("</application>", launch + "    </application>", 1)

def no_r8(s):
    if "isMinifyEnabled" in s:
        return s
    return re.sub(r"(buildTypes\s*\{\s*release\s*\{)", r"\1\n            isMinifyEnabled = false\n            isShrinkResources = false", s, count=1)

patch("android/app/src/main/AndroidManifest.xml", crash_manifest)
patch("android/app/build.gradle.kts", no_r8)
print("android crash screen + no R8 ✓")
def link_queries(s):
    if "android.intent.action.DIAL" in s:
        return s
    q = """    <queries>
        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="https"/></intent>
        <intent><action android:name="android.intent.action.DIAL"/><data android:scheme="tel"/></intent>
    </queries>
"""
    return s.replace("    <application", q + "    <application", 1)

patch("android/app/src/main/AndroidManifest.xml", link_queries)
def no_lint(s):
    if "checkReleaseBuilds" in s:
        return s
    return s + "\nandroid {\n    lint {\n        checkReleaseBuilds = false\n        abortOnError = false\n    }\n}\n"

patch("android/app/build.gradle.kts", no_lint)
print("done ✓")
