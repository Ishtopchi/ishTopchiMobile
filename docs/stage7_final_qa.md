# Ishtopchi: 7-bosqich yakuniy QA (2026-12-16)

## Holat va doira

Audit `codex/android-test-followup` ishchi katalogidagi 1–6-bosqich o‘zgarishlari ustida bajarildi. O‘zgarishlar ishchi katalogda saqlangan. Commit, push va production deploy bajarilmadi. Backend va baza o‘zgartirilmadi.

## To‘liq bajarilgan tekshiruvlar

| Tekshiruv | Natija va dalil |
| --- | --- |
| Flutter testlar | `flutter test --no-pub`: **71/71 o‘tdi**. `test/` katalogi. |
| Dart tahlili | `dart analyze lib test`: **0 error**, 15 warning, 129 info. Warninglarning 5 tasi `funcController.dart:157–164` dagi ortiqcha null operatorlari; qolganlari ishlatilmagan kod/import va bitta test `onInit` ogohlantirishidir. |
| Diff yaxlitligi | `git -c core.whitespace=cr-at-eol diff --check`: xato yo‘q. |
| Layout avtomatik testlari | `test/home_layout_test.dart`: bosh sahifa 320, 360, 392.7, 430, 768 dp; 1.0 va 1.3 matn masshtabi, yorug‘/qorong‘i mavzu. `test/post_card_layout_test.dart`: kartalar 320–768 dp, 1.0/1.15/1.3, ro‘yxat/katak. `test/ad_posting_flow_test.dart`: 320 dp xizmat formasi va validatsiya. |
| GetX yo‘nalishlarining statik auditi | `lib/config/routes/app_pages.dart` va `app_routes.dart` dagi asosiy route va bindinglar ko‘rib chiqildi. Navigatsiya qurilmada bosib tekshirilmagan. |
| Lifecycle statik auditi | `main_content.dart:149`, `ad_posting_screen.dart:386`, `message_detail_screen.dart:250`, `messages_controller.dart:27` dagi timer, observer, worker va socket listenerlarni tozalash ko‘rib chiqildi. Oqimlarni profiling bilan o‘lchash bajarilmadi. |

## Dizayn va bo‘limlar

Markaziy ranglar `lib/config/theme/app_colors.dart` da saqlanadi. Umumiy komponentlar `lib/common/widgets/premium_components.dart` va `app_ui.dart` da. Bosh sahifa, e’lon kartalari, xizmat tafsilotlari va forma 1–5-bosqichlarda shu tizimga yaqinlashtirilgan. Profil, saqlanganlar, chat va bildirishnomalar mavjud kartalar va mavzu ranglarini ishlatadi. Kodda eski ekranga xos ayrim rang/ikonka qarorlari saqlangan; **butun ilova bo‘yicha vizual izchillik qurilmada tasdiqlanmagan**.

| Bo‘lim | Kod ko‘rigi | Avtomatik test doirasi | Jonli qurilma/API |
| --- | --- | --- | --- |
| Bosh sahifa, qidiruv, filtr, xarita | `main_content.dart`, `main_screen.dart`, `api_controller.dart` | Layout va ayrim tanlovlar | Tekshirilmagan |
| Ish/xizmat kartalari va tafsilotlari | `post_card.dart`, `post_detail_screen.dart`, `service_provider_screen.dart` | Karta, narx, bandlik, tor ekran | Tekshirilmagan |
| E’lon joylashtirish | `ad_posting_screen.dart`, `ad_posting_controller.dart` | Ish turlari, xizmat narxi, qoralama, ortga qaytish | Real upload/moderatsiya tekshirilmagan |
| Profil, sozlamalar, arizalar | `my_profile_screen.dart`, `settings_screen.dart`, `my_applications_screen.dart` | Bilvosita widget testlari | Jonli navigatsiya/API tekshirilmagan |
| Chat | `messages_screen.dart`, `message_detail_screen.dart`, `messages_controller.dart` | Ro‘yxatning qurilmadagi oqimi test qilinmagan | Socket/yuborish/o‘qish tekshirilmagan |
| Saqlanganlar | `favorites_screen.dart`, `api_controller.dart` | Karta testlari | Wishlist qo‘shish/o‘chirish jonli tekshirilmagan |
| Bildirishnomalar | `notifications_screen.dart`, `notification_controller.dart` | `notification_state_test.dart` havola/vaqt saqlanishi | Mark as read API jonli tekshirilmagan |

## Aniqlangan va tuzatilgan xatolar

1. Tor xizmat formasida narx tanlovi 320 dp da 62 px toshardi; `ad_posting_screen.dart` da kenglikka moslash va `isExpanded` bilan tuzatildi. Widget testi o‘tdi.
2. Bildirishnomani o‘qilgan qilishda `postId` yo‘qolardi; `notification_controller.dart` dagi `copyWith` uni va asl sanani saqlaydi. `notification_state_test.dart` bilan tekshirildi.
3. Chat va bildirishnomalar birinchi yuklash xatosini bo‘sh natijadan ajratmasdi; qayta yuklash holati qo‘shildi. Jonli server xatosi bilan end-to-end tekshirilmagan.

## Hali sinovdan o‘tmagan yoki cheklangan funksiyalar

- Google/Telegram login, profil o‘zgartirish, e’lon yaratish/tahrirlash, rasm yuklash, moderatsiya, ariza yuborish, buyurtma statuslari, qo‘ng‘iroq va Socket.IO chat jonli API bilan tekshirilmagan. Unit/widget testlar bularning ishlashini to‘liq isbotlamaydi.
- Xarita markerlari, tile yuklanishi, geolokatsiya ruxsatlari va navigatsiya haqiqiy Android/iOS qurilmada tekshirilmagan.
- 320–768 dp avtomatik layout qamrovi bosh sahifa va e’lon kartalariga tegishli. Profil, chat tafsiloti, sozlamalar va xarita barcha kenglik/masshtablarda sinovdan o‘tmagan.
- `messages_screen.dart` da bir foydalanuvchi bilan bir nechta xona bo‘lsa ro‘yxat bir suhbatni ko‘rsatadi; tarixni backend darajasida birlashtirish tasdiqlanmagan.
- E’lonni tahrirlash hozir ayrim maydonlar oynasi orqali ishlaydi; yaratish formasidagi barcha maydonlar bilan bir xil oqim emas.

## Backend talab qiladigan ochiq masalalar

| Masala | Hozirgi dalil | Talab |
| --- | --- | --- |
| O‘qilmagan xabarlar soni | `core/models/chat_rooms.dart` xonalarida `unread_count` yo‘q | Chat room list API har xona uchun ishonchli unread count va read state qaytarsin. |
| Buyurtmasiz/e’lonsiz yangi chat | `api_controller.dart` chat-room GET, room detail va xabar yuborishda `chat_room_id` ishlatadi | Ishtirokchi ID bilan xona yaratish yoki topish endpointi va huquq qoidalari kerak. |
| Chat/profildan shikoyat | `api_controller.dart:2176` faqat post report oqimini ko‘rsatadi | User/chat konteksti, sabablar va moderatsiya holati uchun endpoint kerak. |
| Alohida talablar va vazifalar | `ad_posting_controller.dart` ish tavsifini `content` orqali yuboradi | Alohida fields, validatsiya va response modeli kerak. |
| Serverda e’lon vaqti filtri | `api_controller.dart` post query parametrlari orasida vaqt oralig‘i yo‘q | `created_from`/`created_to` yoki kelishilgan parametr, server filtri va pagination semantikasi kerak. |
| Xizmat kategoriyalari bo‘sh qaytishi | `api_controller.dart:771` SERVICE category endpointiga so‘rov yuboradi; `main_content.dart:121` uni ishlatadi | Endpoint ma’lumotini va category_type mosligini backend bilan tekshirish kerak. Jonli API natijasi bu auditda o‘lchanmadi. |

## Qurilma va keyingi qadam

`flutter devices --machine` faqat Windows, Chrome va Edge qaytardi. Android/iOS qurilma yoki emulator mavjud emas; haqiqiy screenshot va qo‘l bilan qurilma sinovi bajarilmadi. Keyingi QA uchun Android/iOS test qurilmasida login, e’lon, xizmat buyurtmasi, chat, wishlist, bildirishnoma va xarita oqimlari; 320–768 dp va 1.0–1.3 matn masshtabi bo‘yicha vizual tekshiruv kerak.
