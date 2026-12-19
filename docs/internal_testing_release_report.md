# Ishtopchi — Google Play Internal Testing release tekshiruvi

Sana: 2026-12-16. Production backend va ma’lumotlar o‘zgartirilmadi. AAB Google Play’ga yuklanmadi. Commit va push bajarilmadi.

## AAB

- Fayl: `build/app/outputs/bundle/release/app-release.aab`
- Hajm: 64 667 366 bayt (Flutter xabari: 61.7 MB)
- SHA-256: `E0A87C08299AB169C6A555E979BAF71AF152E8251655824A0962B395F94354D3`
- Buyruq: `flutter build appbundle --release --dart-define=ISHTOPCHI_API_BASE_URL=https://ishtopchi.uz/api --dart-define=ISHTOPCHI_LOCAL_TEST_AUTH=false`
- Natija: `bundleRelease` muvaffaqiyatli. `jarsigner -verify`: **jar verified**. AAB sertifikati `android/key.properties`dagi release keystore sertifikatiga mos va Android Debug sertifikati emas. `jarsigner` self-signed sertifikat zanjirini PKIX orqali tasdiqlay olmasligi haqida ogohlantirdi; imzo tekshiruvi muvaffaqiyatli yakunlandi.

## Konfiguratsiya

| Tekshiruv | Natija |
| --- | --- |
| Imzo | `android/app/build.gradle.kts` release signingni `key.properties`dan oladi. Barcha kerakli maydon va keystore mavjud. Builddan keyin AAB sertifikati shu keystore bilan solishtirildi. Gradle’da imzo bo‘lmasa debug kalitiga qaytish yo‘li bor; ushbu build undan foydalanmadi. |
| API | `lib/controllers/api_controller.dart` standart manzili `https://ishtopchi.uz/api`. Build shu manzilni `dart-define` bilan aniq belgiladi. Service API uchun alohida override berilmadi, shuning uchun u ham shu manzilga boradi. Server javoblari qurilmada sinovdan o‘tmagan. |
| OTP | `login_screen.dart` va `otp_verification_screen.dart`dagi 123456 lokal sinov ko‘rsatmasi `ISHTOPCHI_LOCAL_TEST_AUTH` compile-time bayrog‘i bilan chegaralangan. Release buildda `false` aniq berildi. Kodda lokal sinov shoxi hanuz bor; boshqa buildda bayroq `true` qilinsa ko‘rinadi. |
| Android identity | `applicationId` va namespace `torex.top.ishtopchi`; release manifest va `google-services.json` paketi ham shu. |
| Versiya | `pubspec.yaml`, `android/local.properties` va release manifest: `1.1.24` / `37`. Play’dagi avvalgi buildning versionCode qiymati bu muhitda tekshirilmagan. |
| Permissions | Release manifest: INTERNET, FINE/COARSE LOCATION, WAKE_LOCK, ACCESS_NETWORK_STATE, POST_NOTIFICATIONS, FCM RECEIVE va Google xizmatlarining READ_GSERVICES ruxsati. `android:debuggable` release manifestda yo‘q. Joylashuv va bildirishnoma ruxsatlarining real qurilmadagi dialoglari tekshirilmagan. |
| Firebase | `google-services.json` va `firebase_options.dart` Android app ID mos. `InitNotification.initialize()` Firebase’ni ishga tushirib FCM token oladi va ruxsat so‘raydi. |
| Google login | `google_sign_in` Android uchun web server client ID ishlatadi. Mahalliy release/upload sertifikati SHA-1 izi `google-services.json`dagi Android OAuth iziga mos kelmadi. Play App Signing sertifikati alohida bo‘lishi mumkin; Internal Testing’da Google login ishlashini Play App Signing SHA-1/SHA-256 bilan Firebase/Google OAuth konfiguratsiyasida tekshirish kerak. Bu audit uni tasdiqlay olmaydi. |
| Push | FCM token va listenerlar bor, lekin `init_notification.dart`dagi `_showNotification` faqat log yozadi. Foreground push uchun tizim bildirishnomasi ko‘rsatilishi kodda tasdiqlanmadi. |

## Build ogohlantirishlari

1. Flutter Gradle 8.13 qo‘llovi kelajakda tugashini bildirdi; kamida 8.14 tavsiya qilindi.
2. Ilova va ayrim pluginlar Kotlin Gradle Plugin qo‘llaydi; Flutter kelajakdagi Built-in Kotlin migratsiyasini talab qiladi.
3. 135 dependency uchun yangiroq, hozirgi cheklovlarga mos kelmaydigan versiyalar mavjud. Buildni to‘xtatmadi.
4. Icon fontlar tree-shaking orqali kichraytirildi; bu odatiy build xabari.
5. `jarsigner` self-signed sertifikat zanjiri uchun PKIX ogohlantirishini berdi; `jar verified` natijasi saqlandi.

## Internal Testing oldidan qo‘lda tekshirish

- Play Console’da versionCode 37 oldingi versiyadan katta ekanini tekshirish.
- Play App Signing sertifikati SHA-1/SHA-256 izlari Firebase/Google OAuth’da ro‘yxatdan o‘tganini va Google loginni Play’dan o‘rnatilgan ilovada sinash.
- Telegram OTP, production API, rasm yuklash, xizmat va e’lon yuborish, FCM push, Android 13+ bildirishnoma ruxsati hamda xaritani haqiqiy qurilmada sinash.
- Foreground push ekranga ko‘rsatilishi talab qilinsa `_showNotification` oqimini alohida amalga oshirish.

## Saqlash holati

AAB lokal `build/` katalogida. Git ishchi katalogidagi avvalgi kod o‘zgarishlari saqlandi; ushbu ishda production konfiguratsiya, backend, commit, push yoki Play Console o‘zgartirilmadi.
