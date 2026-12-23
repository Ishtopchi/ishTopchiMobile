import '../../../common/widgets/ishtopchi_logo.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../common/widgets/glass_tab_bar.dart';
import '../../../config/theme/app_colors.dart';
import '../../../controllers/api_controller.dart';
import '../../../controllers/funcController.dart';
import '../../favorites/views/favorites_screen.dart';
import '../../ad_posting/views/ad_posting_screen.dart';
import '../../profile/views/my_profile_screen.dart';
import '../../messages/views/messages_screen.dart';
import '../../messages/controllers/messages_controller.dart';
import 'main_content.dart';

/// Ilovaning karkasi: yuqori panel, boʻlimlar va pastki navigatsiya.
///
/// Yuqori panel avval `PreferredSize` ichidagi `margin-top: 80` bilan
/// qurilgan edi — status paneli balandligi qoʻlda taxmin qilingan.
/// Endi oddiy [AppBar]: u chekkalarni oʻzi hisoblaydi va mavzudagi
/// `appBarTheme` ga boʻysunadi.
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  /// Asosiy navigatsiya: Asosiy, Saqlanganlar, e’lon qo‘shish, Chatlar, profil.
  static const List<GlassTab> _tabs = [
    GlassTab(LucideIcons.house, LucideIcons.house500, 'Asosiy'),
    GlassTab(LucideIcons.heart, LucideIcons.heart, 'Saqlanganlar'),
    GlassTab(LucideIcons.plus, LucideIcons.plus, 'E’lon qo‘shish'),
    GlassTab(LucideIcons.messageCircle, LucideIcons.messageCircle, 'Chatlar'),
    GlassTab(LucideIcons.user, LucideIcons.user500, 'Profil'),
  ];

  final FuncController funcController = Get.find<FuncController>();
  final ApiController apiController = Get.find<ApiController>();

  /// Boʻlimlar bir marta quriladi: ilgari ular har bir qayta qurishda
  /// yangidan yaratilardi va `IndexedStack` ularni qaytadan qurishga
  /// majbur boʻlardi.
  late final List<Widget> _pages = [
    const MainContent(),
    const FavoritesScreen(embedded: true),
    const AdPostingScreen(),
    MessagesScreen(key: const ValueKey('messages-tab')),
    const MyProfileScreen(embedded: true),
  ];

  /// Bir marta ochilgan boʻlimlar.
  ///
  /// `IndexedStack` avval barcha toʻrttasini birdan qurardi: xarita,
  /// suhbatlar va profil ilova ochilishida tayyorlanardi — sovuq start
  /// shu sababdan sekin edi. Endi boʻlim faqat birinchi marta bosilganda
  /// quriladi va keyin tirik qoladi (holat, scroll va forma saqlanadi).
  final Set<int> _visited = <int>{0};

  @override
  void initState() {
    super.initState();
    // FCM tokenini yozib qoʻyamiz (bir marta).
    funcController.logFcmToken();

    // Foydalanuvchi ma'lumotlarini yuklash. Ilgari bu `build` ichida
    // edi — har bir qayta qurishda tarmoqqa soʻrov ketardi.
    final token = funcController.getToken();
    if (token != null && token.isNotEmpty) {
      apiController.getMe();
    } else {
      apiController.fetchPosts(search: funcController.searchQuery.value);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final navyHeader = const [
        0,
        1,
        3,
        4,
      ].contains(funcController.barIndex.value);
      return Scaffold(
        // Kontent pastki panel ostidan ham oʻtadi — panel shisha kabi
        // xiralashtirib koʻrsatadi. Roʻyxatlar oxiriga panel balandligicha
        // boʻshliq qoʻshilgan (`MediaQuery.paddingOf(context).bottom`),
        // shuning uchun oxirgi element panel ostida qolib ketmaydi.
        extendBody: true,
        appBar:
            funcController.barIndex.value == 2
                ? null
                : AppBar(
                  titleTextStyle:
                      navyHeader
                          ? Theme.of(
                            context,
                          ).appBarTheme.titleTextStyle?.copyWith(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          )
                          : null,
                  actionsIconTheme:
                      navyHeader
                          ? const IconThemeData(color: Colors.white)
                          : null,
                  surfaceTintColor: navyHeader ? Colors.transparent : null,
                  backgroundColor:
                      navyHeader
                          ? AppColors.primaryNavy
                          : Theme.of(context).colorScheme.surface,
                  foregroundColor:
                      navyHeader
                          ? Colors.white
                          : Theme.of(context).colorScheme.onSurface,
                  titleSpacing: 12,
                  title: Obx(
                    () =>
                        funcController.barIndex.value == 4
                            ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Orqaga'.tr,
                                  onPressed:
                                      () => funcController.setBarIndex(0),
                                  icon: const Icon(
                                    LucideIcons.arrowLeft,
                                    color: Colors.white,
                                  ),
                                ),
                                Flexible(
                                  child: Text(
                                    'Mening profilim'.tr,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            )
                            : funcController.barIndex.value == 1
                            ? Text('Saqlanganlar'.tr)
                            : funcController.barIndex.value == 3
                            ? Text('Chatlar'.tr)
                            : _Wordmark(
                              onDark: true,
                              onTap: () => funcController.setBarIndex(0),
                            ),
                  ),
                  actions: [
                    Obx(() {
                      final barIndex = funcController.barIndex.value;
                      final showBell = barIndex == 0 || barIndex == 4;
                      final showRefresh = barIndex == 1 || barIndex == 3;
                      if (!showBell && !showRefresh) {
                        return const SizedBox.shrink();
                      }
                      return IconButton(
                        icon: Icon(
                          showBell ? LucideIcons.bell : LucideIcons.refreshCw,
                        ),
                        tooltip:
                            showBell
                                ? 'Bildirishnomalar'.tr
                                : barIndex == 1
                                ? 'Saqlanganlarni yangilash'.tr
                                : 'Xabarlarni yangilash'.tr,
                        onPressed: () {
                          if (showBell) {
                            Get.toNamed('/notifications');
                          } else {
                            if (barIndex == 3) {
                              Get.find<MessagesController>().fetchMessages();
                            } else if (barIndex == 1) {
                              Get.find<ApiController>().fetchWishlist();
                            }
                          }
                        },
                      );
                    }),
                    Obx(
                      () =>
                          funcController.barIndex.value == 4
                              ? IconButton(
                                icon: const Icon(LucideIcons.settings),
                                tooltip: 'Sozlamalar'.tr,
                                onPressed: () => Get.toNamed('/settings'),
                              )
                              : const SizedBox.shrink(),
                    ),
                    const SizedBox(width: 4),
                  ],
                ),
        body: Obx(() {
          final index = funcController.barIndex.value;
          _visited.add(index);

          return IndexedStack(
            index: index,
            children: [
              for (var i = 0; i < _pages.length; i++)
                if (_visited.contains(i))
                  // Koʻrinmayotgan boʻlimda animatsiyalar (masalan, xarita
                  // siljishi) toʻxtaydi — orqa fonda kadr talab qilmaydi.
                  TickerMode(enabled: i == index, child: _pages[i])
                else
                  const SizedBox.shrink(),
            ],
          );
        }),
        bottomNavigationBar: Obx(
          () => GlassTabBar(
            tabs: _tabs,
            currentIndex: funcController.barIndex.value,
            onSelect: (index) {
              funcController.setBarIndex(index);
              if (index == 3 && Get.isRegistered<MessagesController>()) {
                Get.find<MessagesController>().fetchMessages();
              }
            },
          ),
        ),
      );
    });
  }
}

/// Yuqori paneldagi brend nomi. Bosilganda birinchi boʻlimga qaytaradi.
class _Wordmark extends StatelessWidget {
  const _Wordmark({required this.onTap, this.onDark = false});

  final VoidCallback onTap;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const IshtopchiLogo(36),
              const SizedBox(width: 9),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ishtopchi',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontSize: 19,
                        letterSpacing: -0.4,
                        color:
                            onDark ? Colors.white : theme.colorScheme.onSurface,
                      ),
                    ),
                    if (MediaQuery.textScalerOf(context).scale(14) < 16)
                      Text(
                        'Ish, xizmat va imkoniyatlar platformasi'.tr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
