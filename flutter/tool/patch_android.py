"""يضبط مشروع الأندرويد اللي يولّده `flutter create` (يشتغل في GitHub Actions).
- الاسم: فلق | FALAQ — بالطول فقط — الصلاحيات (إنترنت، الموقع، الاهتزاز)
- مفتاح التوقيع التجريبي الثابت عشان التحديث يتثبّت فوق القديم، ومفتاح الرفع لنسخة Google Play"""
import os, re, shutil
T = os.path.dirname(__file__)
A = os.path.join(T, '..', 'android')
man = os.path.join(A, 'app', 'src', 'main', 'AndroidManifest.xml')
s = open(man, encoding='utf-8').read()
s = re.sub(r'android:label="[^"]*"', 'android:label="فلق | FALAQ"', s, count=1)
for perm in ['android.permission.INTERNET', 'android.permission.ACCESS_FINE_LOCATION', 'android.permission.ACCESS_COARSE_LOCATION', 'android.permission.VIBRATE']:
    if perm not in s:
        s = s.replace('<application', f'<uses-permission android:name="{perm}"/>\n    <application', 1)
if 'screenOrientation' not in s:
    s = s.replace('android:name=".MainActivity"', 'android:name=".MainActivity"\n            android:screenOrientation="portrait"', 1)
if 'xmlns:tools' not in s:
    s = s.replace('<manifest ', '<manifest xmlns:tools="http://schemas.android.com/tools" ', 1)
if 'permission.AD_ID' not in s:
    s = s.replace('<application', '<uses-permission android:name="com.google.android.gms.permission.AD_ID" tools:node="remove"/>\n    <application', 1)
# روابط البريد والمتصفح (Android 11+)
if '<queries>' in s and 'mailto' not in s:
    s = s.replace('<queries>', '<queries>\n        <intent><action android:name="android.intent.action.SENDTO"/><data android:scheme="mailto"/></intent>\n        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="https"/></intent>\n        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="market"/></intent>', 1)
# 🔔 تنبيهات الأذان المجدولة على الجوال (flutter_local_notifications): الصلاحيات + المستقبلات (تبقى بعد إعادة التشغيل)
for perm in ['android.permission.POST_NOTIFICATIONS', 'android.permission.RECEIVE_BOOT_COMPLETED', 'android.permission.SCHEDULE_EXACT_ALARM']:
    if perm not in s:
        s = s.replace('<application', f'<uses-permission android:name="{perm}"/>\n    <application', 1)
if 'ScheduledNotificationReceiver' not in s:
    rc = '''        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON"/>
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
'''
    s = s.replace('</application>', rc + '    </application>', 1)
open(man, 'w', encoding='utf-8').write(s)

shutil.copy(os.path.join(T, 'falaq-test.keystore'), os.path.join(A, 'app', 'falaq-test.keystore'))
g = os.path.join(A, 'app', 'build.gradle.kts')
t = open(g, encoding='utf-8').read()
if 'falaq-test.keystore' not in t:
    t = t.replace('    buildTypes {', '''    signingConfigs {
        create("upload") {
            storeFile = file("upload.jks")
            storePassword = System.getenv("FALAQ_KEYSTORE_PASSWORD") ?: ""
            keyAlias = System.getenv("FALAQ_KEY_ALIAS") ?: ""
            keyPassword = System.getenv("FALAQ_KEY_PASSWORD") ?: ""
        }
        create("falaq") {
            storeFile = file("falaq-test.keystore")
            storePassword = "android"
            keyAlias = "androiddebugkey"
            keyPassword = "android"
        }
    }

    buildTypes {''', 1)
    t = t.replace('signingConfig = signingConfigs.getByName("debug")', 'signingConfig = if (System.getenv("FALAQ_PLAY") == "1") signingConfigs.getByName("upload") else signingConfigs.getByName("falaq")')
t = re.sub(r'minSdk\s*=\s*flutter\.minSdkVersion', 'minSdk = 23', t)
# مكتبة الإشعارات تحتاج core library desugaring
if 'isCoreLibraryDesugaringEnabled' not in t:
    t = re.sub(r'compileOptions\s*\{', 'compileOptions {\n        isCoreLibraryDesugaringEnabled = true', t, count=1)
if 'desugar_jdk_libs' not in t:
    if re.search(r'^dependencies\s*\{', t, re.M):
        t = re.sub(r'^dependencies\s*\{', 'dependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")', t, count=1, flags=re.M)
    else:
        t += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")\n}\n'
open(g, 'w', encoding='utf-8').write(t)
if 'falaq-test.keystore' not in t or 'FALAQ_PLAY' not in t:
    raise SystemExit('✗ gradle patch failed')
print('✓ android patched')
