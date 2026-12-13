# دليل تشغيل مشروع Flutter في Visual Studio Code

هذا المشروع مبني بالكامل بلغة **Dart / Flutter** لتشغيله وتعديله مباشرةً من **Visual Studio Code** دون الحاجة إلى Android Studio.

---

## 1. التشغيل وبناء APK من VS Code

1. فك ضغط ملف `AlMudirFlutter.zip` ثم افتح المجلد داخل **VS Code** (`File > Open Folder`).
2. افتح الـ Terminal في VS Code (`Ctrl + ~`) ونفّذ:
   ```bash
   flutter pub get
   ```
3. لتشغيل التطبيق مباشرةً على هاتفك (الموصول عبر USB):
   ```bash
   flutter run
   ```
4. لبناء ملف تثبيت `APK` لنقله وتثبيته على أي هاتف أندرويد:
   ```bash
   flutter build apk --release
   ```
   ستجد الملف الناتج في:
   `build/app/outputs/flutter-apk/app-release.apk`

---

## 2. تفعيل النسخ الاحتياطي على Google Drive (مرة واحدة)

1. ادخل إلى [Google Cloud Console](https://console.cloud.google.com/) وأنشئ مشروعًا أو اختر مشروعًا قائمًا.
2. فعّل **Google Drive API** من **APIs & Services > Library**.
3. من **APIs & Services > OAuth consent screen** اختر **External** وأضف بريدك في **Test users**.
4. لاستخراج بصمة **SHA-1** من طرفية VS Code دون Android Studio، انتقل إلى مجلد `android` ونفّذ:
   - على ويندوز (Command Prompt / PowerShell):
     ```powershell
     keytool -list -v -keystore "$env:USERPROFILE\.android\debug.keystore" -alias androiddebugkey -storepass android -keypass android
     ```
   - انسخ قيمة **SHA1**.
5. من **APIs & Services > Credentials > Create Credentials > OAuth client ID**:
   - النوع: **Android**
   - **Package name**: `com.hamsa.almudir.admin`
   - **SHA-1 certificate fingerprint**: الصق البصمة.

---

## 3. نقل المفتاح الخاص والنسخ الاحتياطي المشفر

- من تبويب **«النسخ والإعدادات»** استورد ملف المفتاح الخاص (`.key` أو `.pem`).
- لتضمين المفتاح الخاص داخل النسخة الاحتياطية على Google Drive بأمان، فعّل خيار التشفير بكلمة مرور (`AES-256-GCM`) حتى لا يُرفع المفتاح بصيغة مكشوفة أبدًا.
