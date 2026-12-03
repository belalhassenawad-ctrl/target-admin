#!/usr/bin/env bash
# يولّد مجلد android (لو مش موجود) ويظبط: اسم الحزمة، minSdk، صلاحية الإنترنت، اسم التطبيق.
set -euo pipefail
cd "$(dirname "$0")/.."

APP_ID="${APP_ID:-com.example.target_app}"   # لازم يطابق اسم الحزمة المسجّل في Firebase لو غيّرته
APP_LABEL="${APP_LABEL:-لوحة التحكم}"

if [ ! -d android ]; then
  flutter create --platforms=android --project-name target_admin --org com.example .
fi

python3 - "$APP_ID" "$APP_LABEL" <<'PY'
import re, sys, pathlib
app_id, label = sys.argv[1], sys.argv[2]

for name in ("android/app/build.gradle.kts", "android/app/build.gradle"):
    p = pathlib.Path(name)
    if not p.exists():
        continue
    s = p.read_text(encoding="utf-8")
    s = re.sub(r'applicationId\s*=?\s*"[^"]*"', f'applicationId = "{app_id}"' if name.endswith(".kts") else f'applicationId "{app_id}"', s)
    s = re.sub(r'namespace\s*=?\s*"[^"]*"', f'namespace = "{app_id}"' if name.endswith(".kts") else f'namespace "{app_id}"', s)
    s = re.sub(r'minSdk(Version)?\s*=?\s*flutter\.minSdkVersion', 'minSdk = 23' if name.endswith(".kts") else 'minSdkVersion 23', s)

    # توقيع ثابت للـ release (من متغيّرات البيئة) عشان التحديث يتثبّت فوق النسخة القديمة
    if "KEYSTORE_PATH" not in s:
        if name.endswith(".kts"):
            block = """    signingConfigs {
        create("release") {
            val ks = System.getenv("KEYSTORE_PATH")
            if (!ks.isNullOrEmpty()) {
                storeFile = file(ks)
                storePassword = System.getenv("KEYSTORE_PASSWORD")
                keyAlias = System.getenv("KEY_ALIAS")
                keyPassword = System.getenv("KEY_PASSWORD")
            }
        }
    }

"""
            s = s.replace("    buildTypes {", block + "    buildTypes {", 1)
            s = re.sub(r'signingConfig\s*=\s*signingConfigs\.getByName\("debug"\)',
                       'signingConfig = if (System.getenv("KEYSTORE_PATH").isNullOrEmpty()) signingConfigs.getByName("debug") else signingConfigs.getByName("release")', s)
        else:
            block = """    signingConfigs {
        release {
            if (System.getenv("KEYSTORE_PATH")) {
                storeFile file(System.getenv("KEYSTORE_PATH"))
                storePassword System.getenv("KEYSTORE_PASSWORD")
                keyAlias System.getenv("KEY_ALIAS")
                keyPassword System.getenv("KEY_PASSWORD")
            }
        }
    }

"""
            s = s.replace("    buildTypes {", block + "    buildTypes {", 1)
            s = re.sub(r'signingConfig\s+signingConfigs\.debug',
                       'signingConfig System.getenv("KEYSTORE_PATH") ? signingConfigs.release : signingConfigs.debug', s)

    # core library desugaring (مطلوب لحزمة flutter_local_notifications)
    if "isCoreLibraryDesugaringEnabled" not in s and "coreLibraryDesugaringEnabled" not in s:
        kts = name.endswith(".kts")
        flag = "isCoreLibraryDesugaringEnabled = true" if kts else "coreLibraryDesugaringEnabled true"
        if re.search(r'compileOptions\s*\{', s):
            s = re.sub(r'(compileOptions\s*\{)', r'\1\n        ' + flag, s, count=1)
        else:
            s = s.replace("    buildTypes {", "    compileOptions {\n        " + flag + "\n    }\n\n    buildTypes {", 1)
        dep = 'coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")' if kts else "coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'"
        if re.search(r'^dependencies\s*\{', s, re.M):
            s = re.sub(r'(^dependencies\s*\{)', r'\1\n    ' + dep, s, count=1, flags=re.M)
        else:
            s += "\ndependencies {\n    " + dep + "\n}\n"
    p.write_text(s, encoding="utf-8")

m = pathlib.Path("android/app/src/main/AndroidManifest.xml")
s = m.read_text(encoding="utf-8")
if "android.permission.INTERNET" not in s:
    s = re.sub(r'(<manifest[^>]*>)', r'\1\n    <uses-permission android:name="android.permission.INTERNET"/>', s, count=1)
for perm in ("ACCESS_FINE_LOCATION", "ACCESS_COARSE_LOCATION"):
    if perm not in s:
        s = re.sub(r'(<manifest[^>]*>)', r'\1\n    <uses-permission android:name="android.permission.' + perm + '"/>', s, count=1)
for perm in ("POST_NOTIFICATIONS", "FOREGROUND_SERVICE"):
    if perm not in s:
        s = re.sub(r'(<manifest[^>]*>)', r'\1\n    <uses-permission android:name="android.permission.' + perm + '"/>', s, count=1)
if "REQUEST_INSTALL_PACKAGES" not in s:
    s = re.sub(r'(<manifest[^>]*>)', r'\1\n    <uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES"/>', s, count=1)
s = re.sub(r'android:label="[^"]*"', f'android:label="{label}"', s, count=1)
m.write_text(s, encoding="utf-8")
print("android configured:", app_id)
PY

# إعادة محاولة أقوى لتحميل المكتبات (يقلّل فشل البناء بسبب 429 / انقطاع الشبكة)
GP="android/gradle.properties"
touch "$GP"
grep -q "internal.repository.max.tentatives" "$GP" || {
  printf '\n# network resilience\nsystemProp.org.gradle.internal.repository.max.tentatives=6\nsystemProp.org.gradle.internal.repository.initial.backoff=2000\n' >> "$GP"
}
