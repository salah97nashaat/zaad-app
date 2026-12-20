# دليل رفع تطبيق Zaad على Apple App Store عبر GitHub Actions (من ويندوز ومجاناً)

## 1. في حساب Apple Developer & App Store Connect (مرة واحدة فقط)
1. ادخل على [Apple Developer Identifiers](https://developer.apple.com/account/resources/identifiers/list) ← **`+`** ← اختر **App IDs** ← **App**:
   - **Description:** `Zaad`
   - **Bundle ID (Explicit):** `com.zaad27.app`
   - فعّل صلاحية **Push Notifications** (اختياري) ثم **Register**.
2. من **Profiles** ← **`+`** ← اختر **App Store Connect** ← اختر `com.zaad27.app` ← اختر شهادة **Apple Distribution** الموجودة لديك ← سمّه `Zaad AppStore` وحمّل ملف `.mobileprovision`.
3. ادخل على [App Store Connect](https://appstoreconnect.apple.com) ← **My Apps** ← **`+`** ← **New App**:
   - **Platform:** iOS
   - **Name:** `Zaad`
   - **Bundle ID:** `com.zaad27.app`
   - **SKU:** `com.zaad27.app`

---

## 2. رفع المشروع إلى GitHub وإضافة الـ 6 Secrets
1. أنشئ مستودعاً جديداً (Private) على GitHub باسم `zaad-app` وارفع المشروع إليه:
   ```bash
   git remote add origin https://github.com/YOUR_USERNAME/zaad-app.git
   git branch -M main
   git push -u origin main
   ```
2. في مستودع GitHub اذهب إلى **Settings → Secrets and variables → Actions → New repository secret** وأضف الـ 6 مفاتيح التالية (يمكنك إعادة استخدام شهادة التوزيع ومفتاح API من تطبيقك السابق، والجديد فقط هو ملف البروفايل لـ `com.zaad27.app`):
   - `IOS_DIST_CERT_BASE64`: ملف شهادة `.p12` محوّل إلى Base64
   - `IOS_DIST_CERT_PASSWORD`: كلمة سر ملف `.p12`
   - `IOS_PROVISION_PROFILE_BASE64`: ملف `Zaad_AppStore.mobileprovision` محوّل إلى Base64
   - `APP_STORE_CONNECT_API_KEY_BASE64`: ملف مفتاح `.p8` محوّل إلى Base64
   - `APP_STORE_CONNECT_KEY_ID`: رقم الـ Key ID
   - `APP_STORE_CONNECT_ISSUER_ID`: رقم الـ Issuer ID

*(لتحويل أي ملف إلى Base64 على ويندوز PowerShell في ثانية واحدة:)*
```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("path\to\file")) | Set-Clipboard
```

---

## 3. تشغيل البناء والرفع التلقائي إلى App Store Connect
1. افتح تبويب **Actions** في GitHub ← اختر **`Build & Upload Zaad iOS to App Store Connect`** ← اضغط **`Run workflow`**.
2. خلال ~7 دقائق سيقوم خادم macOS ببناء نسخة `.ipa` موقّعة ورفعها تلقائياً إلى **TestFlight / App Store Connect**!
3. لا تنسَ في **App Store Connect → App Review Information** وضع حساب المراجعة الجاهز والمؤكّد مسبقاً + رابط سياسة الخصوصية (`privacy-policy.html`).
