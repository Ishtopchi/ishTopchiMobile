# Ishtopchi 1.1.32 (46) • iOS dasturchisi uchun

Butun loyihani yangi papkaga oling. Flutter kodi, rasmlar, ovozli qidiruv, plaginlar va iOS ruxsatlari birgalikda yangilangan. Avvalgi Mac nusxasidagi imzo va mahalliy sozlamalarni saqlang.

```bash
git clone --branch codex/apple-release-1.1.32 --single-branch https://github.com/Ishtopchi/ishTopchiMobile.git Ishtopchi-46
cd Ishtopchi-46
flutter doctor -v
flutter pub get
(cd ios && pod install)
open ios/Runner.xcworkspace
```

## Xcode tekshiruvi

- Runner uchun torex.top.ishtopchi, Apple jamoasi va Distribution profilini tekshiring. Sign in with Apple, Push Notifications va Remote notifications sozlamalarini solishtiring. Release APNs qiymati production.
- Firebase Dart orqali sozlangan. GoogleService-Info.plist GitHub’da yo‘q. Native sozlama talab qilinsa uni shu bundle uchun Firebase’dan olib Runner targetga mahalliy qo‘shing. Google URL sxemasi va OAuth identifikatorlarini tekshiring. Kalit va sertifikatlarni Git’ga qo‘shmang.
- Podfile.lock Windows’da qayta yig‘ilmagan. Mac’da pod install natijasida speech_to_text va package_info_plus ulanganini tekshiring. Info.plist mikrofon va nutqni tanish ruxsatlarini o‘z ichiga oladi.

## Sinov va arxiv

```bash
flutter analyze
flutter test
flutter build ipa --release --build-name=1.1.32 --build-number=46 --dart-define=ISHTOPCHI_API_BASE_URL=https://ishtopchi.uz/api --dart-define=ISHTOPCHI_LOCAL_TEST_AUTH=false
```

App Store Connect’da 46 band bo‘lsa, bo‘sh yuqoriroq raqamni tanlang. Xcode Organizer orqali arxivni tekshiring. Bu buyruqlar do‘konga avtomatik yubormaydi.

iPhone’da Telegram, Google va Apple orqali kirish, mikrofon ruxsatini rad etish, ovoz va klaviaturada ish qidirish, tasdiqlashdan oldin e’lonni ko‘rish, xaritada joyni qayta tanlash, kartalar, xizmat buyurtmalari, chat, bildirishnoma va faol qurilmalarni sinang. Qurilmani ro‘yxatdan olib tashlash seans tokenini bekor qilmaydi. SMS hozircha ulanmagan.

Windows’da Flutter testlari 129/129. Mac’da IPA, imzolash, TestFlight va iPhone tekshiruvi hali bajarilmagan.
