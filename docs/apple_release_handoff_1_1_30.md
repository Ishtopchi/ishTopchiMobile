# Ishtopchi iOS — dasturchiga topshirish (1.1.30+43)

Bu hujjat GitHub'dagi mobil ilovani Apple TestFlight va App Store'ga tayyorlash uchun. Windows muhitida iOS IPA yig'ilmadi va iPhone'da sinov o'tkazilmadi. App Store'ga yuklangan deb hisoblamang.

## GitHub'dan yangilanadigan qismlar

Mobil repozitoriy: `Ishtopchi/ishTopchiMobile`, branch: `codex/apple-release-1.1.30`. Dasturchi shu branchdagi **butun Flutter loyihasini** olishi kerak: faqat `ios/` papkasini almashtirish yetarli emas. `pubspec.yaml` versiyasi `1.1.30+43` va oxirgi dizayn, xarita, bildirishnoma hamda e'lon kartalari tuzatishlari birga keladi. Backend repozitoriyasi va server bu o'zgarishlar uchun yangilanmadi.

## Kodda tayyorlanganlar

- `ios/Runner/Assets.xcassets/AppIcon.appiconset/`: yangi ko'k-oq Ishtopchi logosi. 1024×1024 marketing PNG RGB formatga o'tkazildi (alpha kanalisiz).
- `ios/Runner/Info.plist`: joylashuv ruxsati mavjud; galereyadan rasm olish uchun `NSPhotoLibraryUsageDescription` qo'shildi.
- `ios/Runner/RunnerRelease.entitlements` va `ios/Runner.xcodeproj/project.pbxproj`: Release uchun APNs `production`, Debug/Profile uchun avvalgi `development` qoldi. Apple Developer provisioning bunga mos kelishini Xcode'da tekshirish shart.
- `lib/controllers/init_notification.dart`: iOS foreground push'ning tizim banneri va ilova snackbar'i bir xabarni ikki marta ko'rsatmasligi uchun notification payload'da snackbar chiqarilmaydi. Data-only xabar ilova ichida ko'rsatiladi.
- Bundle ID `torex.top.ishtopchi`, iOS deployment target 15.6, Apple Team ID va iOS Google URL scheme avvalgidek.

## Mac'da bajariladigan ishlar

1. GitHub branch/PR'dagi kodni oling; `flutter pub get`, `cd ios && pod install`, so'ng `Runner.xcworkspace`ni Xcode'da oching.
2. Signing & Capabilities'da `torex.top.ishtopchi`, to'g'ri Apple Developer Team, **Sign in with Apple**, **Push Notifications**, **Background Modes → Remote notifications** va mos Distribution provisioning profile'ni tekshiring. Release entitlement `aps-environment=production` profilga mos bo'lishi kerak.
3. Firebase loyihasida iOS app bundle ID'ni tekshiring. `firebase_options.dart`da iOS konfiguratsiyasi bor, lekin repozitoriyda `GoogleService-Info.plist` yo'q. iOS SDK integratsiyasi uni talab qilsa, tegishli Firebase iOS app'dan yangisini yuklab `ios/Runner/`ga qo'shing va Xcode target membership'ni tekshiring. Begona loyihaning plist faylini ishlatmang.
4. Firebase Cloud Messaging uchun Apple Developer'dagi APNs authentication key Firebase Console'ning Cloud Messaging sozlamasiga ulanganini tekshiring. Kalitni GitHub'ga qo'ymang.
5. Google Login: `Info.plist`dagi URL scheme, `firebase_options.dart`dagi iOS client ID, Google OAuth iOS client bundle ID va backend qabul qiladigan token audience'ni **real iPhone**da tekshiring. Apple Login ham real qurilmada sinovdan o'tsin. Bu yerda ushbu tashqi sozlamalar tasdiqlanmagan.
6. `flutter analyze` va `flutter test`ni Mac'da qayta bajaring. So'ng production API bilan `flutter build ipa --release --dart-define=ISHTOPCHI_API_BASE_URL=https://ishtopchi.uz/api --dart-define=ISHTOPCHI_LOCAL_TEST_AUTH=false` orqali archive/IPA yarating. App Store Connect'da 43 build raqami ishlatilgan bo'lsa, keyingi raqamga oshiring.
7. IPA'ni Xcode'da Validate qiling, TestFlight'ga yuboring. Login, Google/Apple kirish, rasm tanlash, e'lon va xizmat yuborish, xarita/joylashuv, chat, foreground/background push hamda dark mode'ni iPhone'da sinang. Keyin App Store listing, maxfiylik ma'lumotlari va haqiqiy qurilma skrinshotlarini to'ldirib review'ga yuboring.

## Tekshirilmagan va ehtiyot qismlar

- Bu Windows mashinasida Xcode, CocoaPods va iPhone sinovi yo'q; IPA imzosi va App Store Connect holati tasdiqlanmadi.
- `GoogleService-Info.plist` repozitoriyda yo'q. Firebase native iOS ishlashi Mac'da alohida tasdiqlansin.
- `RunnerRelease.entitlements`dagi production APNs qiymati Distribution provisioning bilan tekshirilsin; Debug/Profile sertifikatlarini almashtirmang.
- iOS Google Login `serverClientId` sifatida iOS OAuth client ID'dan foydalanadi. Backend token tekshiruvi mavjud, lekin real qurilmada audience mosligi tekshirilmagan. Tasdiqsiz OAuth ID yoki backendni o'zgartirmang.
- App Store'ning 1024 px ikonkasi fayl darajasida tekshirildi, Xcode asset validation hali bajarilmadi.

Rasmiy yo'riqnomalar: [Flutter iOS release](https://docs.flutter.dev/deployment/ios), [Apple build upload](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds), [Firebase iOS FCM](https://firebase.google.com/docs/cloud-messaging/flutter/get-started).
