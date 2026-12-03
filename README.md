# Target Admin — تطبيق لوحة التحكم (Flutter / Android)

نفس لوحة تحكم الموقع بالظبط: سايد بار عنابي، نظرة عامة، الفروع (أصناف / عروض / أكثر مبيعًا / أقسام / إعدادات)،
إدارة الحسابات والصلاحيات، التقييمات، سجل الحماية، وتشغيل/إيقاف البوت — كله لايف على نفس Firestore بتاع الموقع.

## التحديث التلقائي (مرة واحدة إعداد، وبعدها كل حاجة أوتوماتيك)
1. اعمل Repository **Public** على GitHub وارفع محتويات المجلد ده.
2. من Settings ← Secrets and variables ← Actions ضيف 4 Secrets بالقيم اللي في `secrets_values.txt` (ومحتوى `keystore_base64.txt`).
3. افتح Actions ← **Build & Release APK** ← Run workflow (أو أي push على main).
4. نزّل `app-release.apk` من صفحة Releases وثبّته على الموبايل **مرة واحدة** (امسح النسخة القديمة الأول — التوقيع اتغيّر).
5. من بعد كده: أي push = بناء + Release جديد، والتطبيق على الموبايل بيفحص لوحده عند الفتح/الرجوع من الخلفية ويظهر «تحديث جديد» → «حدّث الآن» → يحمّل ويثبّت.
   - أندرويد بيطلب تأكيد التثبيت بضغطة واحدة (مفيش طريقة قانونية لتثبيت صامت بدون صلاحيات جهاز).
   - أول مرة هيطلب «السماح بالتثبيت من هذا المصدر» للتطبيق.
   - نص الـ commit بيظهر للمستخدم كـ «ملاحظات التحديث».

## البناء على جهازك
```bash
bash tool/setup_android.sh        # يولّد مجلد android ويظبطه
flutter pub get
dart run flutter_launcher_icons   # أيقونة التطبيق
flutter build apk --release       # الناتج: build/app/outputs/flutter-apk/app-release.apk
```

## ملاحظات مهمة
- **اسم الحزمة**: الافتراضي `com.example.target_app`. لو تطبيق Android المسجّل في Firebase ليه اسم تاني،
  شغّل `APP_ID=اسمك.هنا bash tool/setup_android.sh` (أو عدّل `APP_ID` في الـ workflow).
- الخط (Cairo) بيتحمّل من Google Fonts أول تشغيل ويتخزّن.
- التوقيع: الـ APK بيتوقّع بالـ keystore بتاعك (من الـ Secrets). **احتفظ بنسخة من release.jks** — لو ضاع لازم تمسح التطبيق وتثبّته من جديد.
- رفع/تعديل صور اللوجو والغلاف والإضافة بالصور بيتم من الموقع (محتاج Cloudinary).
- قواعد Firestore لازم تسمح للأدمن بقراءة `ratings` و`guardlog` و`staff` و`pwreq`، زي ما الموقع بيعمل.
