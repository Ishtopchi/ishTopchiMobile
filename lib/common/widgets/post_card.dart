import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../config/theme/app_theme.dart';
import '../../config/theme/app_colors.dart';
import 'premium_components.dart';
import '../../core/utils/breakpoints.dart';
import '../../core/utils/salary_format.dart';
import '../../core/models/me_post_model.dart';
import '../../controllers/api_controller.dart';
import '../../controllers/funcController.dart';
import '../../core/models/post_model.dart';
import '../../modules/main/views/post_detail_screen.dart';

/// Eʼlon kartasi — lenta, saralanganlar va "mening eʼlonlarim" ekranlarida.
///
/// Ikki koʻrinishi bor: roʻyxat va katak. Ilgari ikkalasi deyarli bir xil
/// 400 qatordan iborat edi; endi mazmun bitta joyda quriladi, koʻrinish
/// esa faqat joylashuvni belgilaydi.
class PostCard extends StatelessWidget {
  /// `Data` yoki `WishList` — ikkalasi ham bir xil maydonlarni beradi,
  /// shuning uchun tip ataylab ochiq qoldirilgan (avvalgidek).
  final dynamic post;

  final bool mePost;

  final bool? grid;
  const PostCard({
    super.key,
    this.grid,
    required this.post,
    required this.mePost,
  });

  /// Surat nisbati katak koʻrinishida.
  static const double _mediaAspectRatio = 16 / 9;

  /// Roʻyxat koʻrinishidagi kvadrat suratning oʻlchami.
  static const double _thumbSize = 88;

  // Kartadagi qatʼiy oʻlchamlar. Ular kartani chizishda ham, katak
  // balandligini hisoblashda ham ishlatiladi — ikkisi ajralib qolmasin.
  static const EdgeInsets _bodyPadding = EdgeInsets.all(10);
  static const EdgeInsets _chipPadding = EdgeInsets.symmetric(
    horizontal: 10,
    vertical: 4,
  );
  static const double _gapS = 6;
  static const double _gapM = 8;
  static const double _gapL = 10;
  static const double _footerGap = 4;
  static const double _avatarRadius = 11;
  static const double _metaIconSize = 13;

  /// Katak koʻrinishi uchun delegat.
  ///
  /// Katak balandligi taxmin qilinmaydi: mazmun joriy shrift oʻlchami va
  /// mavzu uslublari bilan **oʻlchanadi**. Shuning uchun karta istalgan
  /// ekran kengligida va shrift kattaligida sigʻadi.
  static SliverGridDelegate gridDelegate(
    BuildContext context, {
    bool mePost = false,
  }) {
    const shell = _CardShell.inset;
    const border = _CardShell.borderWidth * 2;

    return AppTileGridDelegate(
      maxTileWidth: AppBreakpoints.tileExtent,
      fixedColumns: AppBreakpoints.fixedGridColumns(context),
      mediaAspectRatio: _mediaAspectRatio,
      mediaInset: shell.horizontal + border,
      // Matn balandligidagi shrift yaxlitlashlari tor ekranda 4–8 px
      // farq qiladi; kichik zaxira pastki qatorning kesilishini oldini oladi.
      extraHeight:
          shell.vertical +
          border +
          _gridBodyHeight(context, mePost: mePost) +
          8,
    );
  }

  /// Katakdagi mazmun (suratdan pastdagi qism) balandligi.
  ///
  /// Eng ogʻir holat olinadi: tavsif ikki qator. Mazmun qisqaroq
  /// boʻlsa, ortgan joy muallif qatori ustiga tushadi.
  /// Oʻlchov natijalari keshi.
  ///
  /// `TextPainter.layout()` har bir qayta qurishda ~10 marta ishlaydi,
  /// natija esa mavzu va shrift oʻlchamiga bogʻliq — ular oʻzgarmaguncha
  /// bir xil qoladi.
  static final Map<String, double> _bodyHeightCache = <String, double>{};

  static double _gridBodyHeight(BuildContext context, {required bool mePost}) {
    final theme = Theme.of(context);
    final cacheKey =
        '${theme.hashCode}|'
        '${MediaQuery.textScalerOf(context).scale(10)}|'
        '${theme.textTheme.bodyMedium?.fontSize}|'
        '${theme.textTheme.bodyMedium?.height}|'
        '${theme.textTheme.bodyMedium?.fontFamily}|'
        '$mePost';

    final cached = _bodyHeightCache[cacheKey];
    if (cached != null) return cached;

    double line(TextStyle? style, [int lines = 1]) =>
        _textHeight(context, style, lines: lines);

    if (!mePost) {
      final meta = math.max(13.0, line(_metaStyle(theme)));
      return _bodyPadding.vertical +
          line(_titleStyle(theme, compact: true), 2) +
          3 * meta +
          line(_salaryStyle(theme), 2) +
          24;
    }
    final summary =
        line(_titleStyle(theme, compact: true)) +
        _gapS +
        math.max(
          line(_chipStyle(theme)) + _chipPadding.vertical,
          line(_jobTypeStyle(theme)),
        ) +
        _gapM +
        line(_descriptionStyle(theme)) +
        _gapL +
        line(_salaryStyle(theme)) +
        _gapS +
        math.max(_metaIconSize, line(_metaStyle(theme)));

    final footer =
        math.max(_avatarRadius * 2, line(_authorNameStyle(theme))) +
        _footerGap +
        line(_statStyle(theme)) +
        (mePost ? _gapL + _editButtonHeight(context) : 0);

    final height = _bodyPadding.vertical + summary + _gapM + footer;
    if (_bodyHeightCache.length > 32) _bodyHeightCache.clear();
    return _bodyHeightCache[cacheKey] = height;
  }

  /// Matnning haqiqiy balandligi — `Text` uni qanday chizsa, shunday.
  static double _textHeight(
    BuildContext context,
    TextStyle? style, {
    int lines = 1,
  }) {
    // Karta ichidagi `Material` standart uslubni `bodyMedium` ga
    // oʻrnatadi, `Text` esa oʻz uslubini shunga qoʻshadi. Hisob ham
    // aynan shunday qilinadi.
    final base = Theme.of(context).textTheme.bodyMedium ?? const TextStyle();
    final painter = TextPainter(
      text: TextSpan(
        text: List.filled(lines, 'Ag').join('\n'),
        style: base.merge(style),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: lines,
    )..layout();
    final height = painter.height;
    painter.dispose();
    return height;
  }

  /// Tahrirlash tugmasi shrift bilan birga oʻsadi.
  static double _editButtonHeight(BuildContext context) =>
      math.max(38.0, _textHeight(context, _editLabelStyle) + 16);

  // ── Matn uslublari ───────────────────────────────────────────────
  static Color _muted(ThemeData theme) =>
      theme.colorScheme.onSurface.withValues(alpha: 0.6);

  static TextStyle? _titleStyle(ThemeData theme, {required bool compact}) =>
      theme.textTheme.titleMedium?.copyWith(fontSize: compact ? 15 : 16);

  static TextStyle _chipStyle(ThemeData theme) => TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    color: theme.colorScheme.primary,
  );

  static TextStyle? _jobTypeStyle(ThemeData theme) =>
      theme.textTheme.bodySmall?.copyWith(fontSize: 11.5, color: _muted(theme));

  static TextStyle? _descriptionStyle(ThemeData theme) => theme
      .textTheme
      .bodySmall
      ?.copyWith(fontSize: 12.5, height: 1.35, color: _muted(theme));

  static TextStyle? _salaryStyle(ThemeData theme) => theme.textTheme.titleSmall
      ?.copyWith(fontSize: 13.5, color: theme.colorScheme.primary);

  static TextStyle? _metaStyle(ThemeData theme) =>
      theme.textTheme.bodySmall?.copyWith(fontSize: 12, color: _muted(theme));

  static TextStyle? _authorNameStyle(ThemeData theme) =>
      theme.textTheme.bodySmall?.copyWith(
        fontSize: 11.5,
        fontWeight: FontWeight.w500,
        color: theme.colorScheme.onSurface,
      );

  static TextStyle? _statStyle(ThemeData theme) =>
      theme.textTheme.bodySmall?.copyWith(fontSize: 10.5, color: _muted(theme));

  static const TextStyle _editLabelStyle = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
  );

  @override
  Widget build(BuildContext context) {
    final ApiController apiController = Get.find<ApiController>();
    final FuncController funcController = Get.find<FuncController>();

    // Koʻrinish rejimi shu yerda reaktiv kuzatilmaydi: roʻyxatni oʻzi
    // qurgan ekran (`Obx`) rejim almashganda kartalarni baribir qayta
    // quradi. Ilgari har bir karta alohida `Obx` ochib, oʻsha signalga
    // obuna boʻlardi — kartalar soniga proporsional ortiqcha ish.
    return (grid ?? funcController.isGridView.value)
        ? _CardShell(
          onTap: () => _openDetail(),
          child: _buildGrid(context, apiController, funcController),
        )
        : _CardShell(
          onTap: () => _openDetail(),
          child: _buildList(context, apiController, funcController),
        );
  }

  void _openDetail() {
    // Mening eʼlonlarim modeli ham umumiy tafsilot ekraniga moslanadi.
    final dataPost =
        post is MeData
            ? Data.fromJson((post as MeData).toJson())
            : post as PostInterface;
    Get.to(() => PostDetailScreen(post: dataPost));
  }

  // ── Koʻrinishlar ──────────────────────────────────────────────────

  (String, Color) get _kindStyle =>
      _isService
          ? ('Xizmat', const Color(0xff008155))
          : switch (post.jobType) {
            'DAILY' => ('Kunlik ish', const Color(0xffbc5100)),
            'REMOTE' => ('Masofaviy ish', const Color(0xff7136c4)),
            _ => (
              post.jobType == null ? 'Ish e’loni' : _jobTypeLabel(post.jobType),
              const Color(0xff124ecd),
            ),
          };

  Widget _publicBody(BuildContext context) {
    final theme = Theme.of(context);
    final tint = _kindStyle.$2;
    final name =
        [
          post.user?.firstName,
          post.user?.lastName,
        ].whereType<String>().join(' ').trim();
    final meta = _metaStyle(theme);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          post.title ?? '',
          style: _titleStyle(
            theme,
            compact: true,
          )?.copyWith(fontWeight: FontWeight.w800),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        if (name.isNotEmpty)
          _buildMetaRow(
            context,
            post.user?.verified == true
                ? LucideIcons.badgeCheck
                : Icons.business_outlined,
            name,
          ),
        if (post.district?.name != null)
          _buildMetaRow(context, LucideIcons.mapPin, post.district.name),
        const Spacer(),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
          decoration: BoxDecoration(
            color: tint.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text(
            priceText(post),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: _salaryStyle(theme)?.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color:
                  theme.brightness == Brightness.dark
                      ? theme.colorScheme.onSurface
                      : tint,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: Text(
                _relativeDate(post.createdAt),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: meta,
              ),
            ),
            Icon(LucideIcons.eye, size: 13, color: _muted(theme)),
            const SizedBox(width: 3),
            Flexible(
              child: Text(
                _groupDigits(post.views ?? 0),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: meta,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildGrid(
    BuildContext context,
    ApiController apiController,
    FuncController funcController,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stack(
          children: [
            AspectRatio(
              aspectRatio: _mediaAspectRatio,
              child: _buildImage(context),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: _buildActionBadge(context, apiController, funcController),
            ),
            if (!mePost && !_isService)
              Positioned(
                left: 6,
                bottom: 5,
                right: 6,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _kindStyle.$2,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      _kindStyle.$1,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            if (mePost)
              Positioned(top: 8, left: 8, child: _buildOwnStatus(context)),
            if (_isService)
              Positioned(bottom: 8, left: 8, child: _serviceBadge()),
          ],
        ),
        // Katak balandligi [gridDelegate] da oʻlchangan — mazmun aynan
        // shu joyni egallaydi.
        Expanded(
          child: Padding(
            padding: _bodyPadding,
            child:
                mePost
                    ? _buildBody(context, funcController)
                    : _publicBody(context),
          ),
        ),
      ],
    );
  }

  /// Roʻyxat koʻrinishi.
  ///
  /// Avval chap tomonda butun balandlik boʻylab 128px surat ustuni bor
  /// edi: surat boʻlmasa, karta yarmi boʻsh kulrang maydon boʻlib qolardi.
  /// Endi surat — ixcham kvadrat, asosiy joyni esa eʼlonning oʻzi
  /// egallaydi: sarlavha, ish beruvchi, maosh, yorliqlar va tavsif.
  ///
  /// Balandlikni mazmun belgilaydi — `IntrinsicHeight` ham, cheksiz
  /// oʻlchamli surat ham yoʻq.
  Widget _buildList(
    BuildContext context,
    ApiController apiController,
    FuncController funcController,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    if (!mePost) {
      final name =
          '${post.user?.firstName ?? ""} ${post.user?.lastName ?? ""}'.trim();
      final (badge, tint) = _kindStyle;
      final detail = theme.textTheme.bodySmall?.copyWith(fontSize: 12);
      Widget line(IconData icon, String text) => Row(
        children: [
          Icon(icon, size: 14),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: detail,
            ),
          ),
        ],
      );
      return Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  children: [
                    _buildThumbnail(context),
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: Container(
                        decoration: BoxDecoration(
                          color: tint,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            badge,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (_isService) _serviceBadge(),
              ],
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          post.title ?? 'E’lon',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      _buildActionBadge(
                        context,
                        apiController,
                        funcController,
                        subtle: true,
                      ),
                    ],
                  ),
                  if (name.isNotEmpty) line(Icons.business_outlined, name),
                  if (post.district?.name != null)
                    line(Icons.location_on_outlined, post.district.name),
                  if (!_isService && post.employmentType != null)
                    line(
                      Icons.schedule,
                      _employmentTypeLabel(post.employmentType),
                    ),
                  Container(
                    margin: const EdgeInsets.symmetric(vertical: 5),
                    padding: const EdgeInsets.symmetric(
                      vertical: 3,
                      horizontal: 7,
                    ),
                    decoration: BoxDecoration(
                      color: tint.withValues(alpha: .11),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      priceText(post),
                      style: detail?.copyWith(
                        fontWeight: FontWeight.w800,
                        color:
                            theme.brightness == Brightness.dark
                                ? colors.onSurface
                                : tint,
                      ),
                    ),
                  ),
                  _buildListStats(context),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildThumbnail(context),
              const SizedBox(width: 12),
              Expanded(child: _buildListHeading(context, funcController)),
              const SizedBox(width: 6),
              _buildActionBadge(
                context,
                apiController,
                funcController,
                subtle: true,
              ),
            ],
          ),
          if (mePost) ...[const SizedBox(height: 8), _buildOwnStatus(context)],
          const SizedBox(height: 12),
          _buildListTags(context),
          const SizedBox(height: 10),
          Text(
            post.content ?? 'Tavsif yo‘q'.tr,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: _descriptionStyle(theme)?.copyWith(fontSize: 13),
          ),
          const SizedBox(height: 12),
          Divider(
            height: 1,
            thickness: 1,
            color: colors.onSurface.withValues(alpha: 0.06),
          ),
          const SizedBox(height: 10),
          _buildListStats(context),
          if (mePost) ...[
            const SizedBox(height: _gapL),
            _buildEditButton(context),
          ],
        ],
      ),
    );
  }

  /// Roʻyxatdagi kvadrat surat. Surat boʻlmasa — brend rangida portfel.
  Widget _buildThumbnail(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // Surat kartada aniq ko‘rinadi; toʻliq oʻlchamda dekodlash ortiqcha xotira.
    final dpr = MediaQuery.devicePixelRatioOf(context);

    Widget placeholder() => _imageFallback(context);

    final url = post.pictureUrl as String?;

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox.square(
        dimension: _thumbSize,
        child:
            url == null || url.isEmpty
                ? placeholder()
                : CachedNetworkImage(
                  imageUrl:
                      url.startsWith('http') ? url : 'https://ishtopchi.uz$url',
                  fit: BoxFit.cover,
                  width: _thumbSize,
                  height: _thumbSize,
                  memCacheWidth: (_thumbSize * dpr).round(),
                  fadeInDuration: const Duration(milliseconds: 220),
                  placeholder:
                      (context, _) => ColoredBox(
                        color: colors.onSurface.withValues(alpha: 0.06),
                      ),
                  errorWidget: (context, _, _) => placeholder(),
                ),
      ),
    );
  }

  /// Sarlavha, ish beruvchi va maosh.
  Widget _buildListHeading(
    BuildContext context,
    FuncController funcController,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = _muted(theme);
    final name =
        '${post.user?.firstName ?? ''} ${post.user?.lastName ?? ''}'.trim();
    // Avatar ekranda 18 dp — shu oʻlchamda dekodlanadi.
    final avatarSize = 18 * MediaQuery.devicePixelRatioOf(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          post.title ?? 'Noma’lum'.tr,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: _titleStyle(theme, compact: false)?.copyWith(height: 1.25),
        ),
        if (name.isNotEmpty) ...[
          const SizedBox(height: 5),
          Row(
            children: [
              CircleAvatar(
                radius: 9,
                backgroundColor: colors.onSurface.withValues(alpha: 0.08),
                // `CachedNetworkImageProvider` — rasm bir marta yuklanadi
                // va keshlanadi; `NetworkImage` kabi qayta soʻralmaydi.
                backgroundImage:
                    post.user?.profilePicture != null
                        ? CachedNetworkImageProvider(
                          funcController.getProfileUrl(
                            post.user?.profilePicture,
                          ),
                          maxWidth: avatarSize.round(),
                          maxHeight: avatarSize.round(),
                        )
                        : null,
                child:
                    post.user?.profilePicture == null
                        ? Icon(LucideIcons.user, size: 10, color: muted)
                        : null,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: muted,
                  ),
                ),
              ),
              if (post.user?.verified == true) ...[
                const SizedBox(width: 4),
                Tooltip(
                  message: 'Tasdiqlangan foydalanuvchi'.tr,
                  child: Icon(
                    LucideIcons.badgeCheck,
                    size: 15,
                    color: colors.primary,
                  ),
                ),
              ],
            ],
          ),
        ],
        const SizedBox(height: 8),
        // Maosh — eʼlonning eng muhim raqami: urgʻu rangida va oʻqish
        // oson boʻlishi uchun uchtalab guruhlangan.
        Text(
          priceText(post),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _salaryStyle(
            theme,
          )?.copyWith(fontSize: 14.5, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }

  /// Toifa, ish turi va tuman — ixcham yorliqlar.
  Widget _buildListTags(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        _buildCategoryChip(context),
        if (_isService) _serviceBadge(),
        if (post.jobType != null)
          _Tag(icon: LucideIcons.briefcase, text: _jobTypeLabel(post.jobType)),
        if (!_isService && post.employmentType != null)
          _Tag(
            icon: LucideIcons.clock,
            text: _employmentTypeLabel(post.employmentType),
          ),
        _Tag(
          icon: LucideIcons.mapPin,
          text: post.district?.name ?? 'Noma’lum'.tr,
        ),
      ],
    );
  }

  /// Qachon joylangani va necha marta koʻrilgani.
  Widget _buildListStats(BuildContext context) {
    final theme = Theme.of(context);
    final muted = _muted(theme);
    final style = theme.textTheme.bodySmall?.copyWith(
      fontSize: 12,
      color: muted,
    );

    Widget item(IconData icon, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: muted),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
      ],
    );

    // Ikkala qism ham moslashuvchan: oddiy holatda toʻliq koʻrinadi, juda
    // tor ekran yoki katta shriftda esa oxiridan qisqaradi — qator hech
    // qachon toshmaydi. Koʻrishlar soniga koʻproq joy beriladi.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              flex: 2,
              child: item(LucideIcons.clock, _relativeDate(post.createdAt)),
            ),
            Flexible(
              flex: 3,
              child: Padding(
                padding: const EdgeInsets.only(left: 12),
                child: item(
                  LucideIcons.eye,
                  '${_groupDigits(post.views ?? 0)} ${'ko‘rish'.tr}',
                ),
              ),
            ),
          ],
        ),
        if (mePost && post is MeData) ...[
          const SizedBox(height: 7),
          item(
            LucideIcons.phone,
            '${(post as MeData).phoneInterestCount ?? 0} ta foydalanuvchi telefon ilovasini ochdi',
          ),
        ],
      ],
    );
  }

  /// "Bugun", "Kecha", "3 kun oldin", "2 hafta oldin", undan keyin sana.
  ///
  /// Eʼlonning yangiligi aniq sanadan koʻra muhimroq — nisbiy
  /// koʻrinish bir qarashda tushuniladi.
  /// Sana matnlari keshi: `DateTime.tryParse` har bir karta uchun har
  /// qayta qurishda takrorlanmaydi.
  static final Map<String, DateTime?> _parsedDates = <String, DateTime?>{};

  static final DateFormat _dateFormat = DateFormat('dd.MM.yyyy');

  static DateTime? _parseIso(String? iso) {
    if (iso == null) return null;
    if (_parsedDates.containsKey(iso)) return _parsedDates[iso];
    if (_parsedDates.length > 256) _parsedDates.clear();
    final parsed = DateTime.tryParse(iso);
    _parsedDates[iso] = parsed;
    return parsed;
  }

  static String _relativeDate(String? iso) {
    final parsed = _parseIso(iso);
    if (parsed == null) return 'Noma’lum'.tr;

    final date = parsed.toLocal();
    final now = DateTime.now();
    final days =
        DateTime(
          now.year,
          now.month,
          now.day,
        ).difference(DateTime(date.year, date.month, date.day)).inDays;

    if (days <= 0) return 'Bugun'.tr;
    if (days == 1) return 'Kecha'.tr;
    if (days < 7) return '$days ${'kun oldin'.tr}';
    if (days < 30) return '${days ~/ 7} ${'hafta oldin'.tr}';
    return _dateFormat.format(date);
  }

  /// "6000000" → "6 000 000". Raqam boʻlmasa — oʻzgarishsiz.
  static String _groupSalary(String? value) {
    if (value == null) return 'Noma’lum'.tr;
    return formatSalary(value);
  }

  static String _moneyLabel(dynamic post) =>
      (post is PostInterface && post.postType == 'SERVICE') ||
              (post is MePostInterface && post.postType == 'SERVICE')
          ? 'Narxi'.tr
          : 'Oylik'.tr;

  bool get _isService =>
      (post is PostInterface &&
          (post as PostInterface).postType == 'SERVICE') ||
      (post is MePostInterface &&
          (post as MePostInterface).postType == 'SERVICE');

  static String priceText(dynamic post) {
    final service =
        (post is PostInterface && post.postType == 'SERVICE') ||
        (post is MePostInterface && post.postType == 'SERVICE');
    if (service) {
      final priceType =
          post is PostInterface
              ? post.servicePriceType
              : (post as MePostInterface).servicePriceType;
      if (priceType == 'NEGOTIABLE' ||
          post.salaryFrom == null ||
          post.salaryFrom!.isEmpty) {
        return 'Narx kelishiladi';
      }
      final from = _groupSalary(post.salaryFrom);
      final to = post.salaryTo;
      return to == null || to.isEmpty || to == post.salaryFrom
          ? 'Narxi: $from UZS'
          : 'Narxi: $from – ${_groupSalary(to)} UZS';
    }
    final from = post.salaryFrom as String?;
    final to = post.salaryTo as String?;
    if ((from == null || from.isEmpty) && (to == null || to.isEmpty)) {
      return 'Kelishiladi';
    }
    if (from == null || from.isEmpty) {
      return '${_moneyLabel(post)}: ${_groupSalary(to)} UZS gacha';
    }
    if (to == null || to.isEmpty) {
      return '${_moneyLabel(post)}: ${_groupSalary(from)} UZS dan';
    }
    if (from == to) return '${_moneyLabel(post)}: ${_groupSalary(from)} UZS';
    return '${_moneyLabel(post)}: ${_groupSalary(from)} – ${_groupSalary(to)} UZS';
  }

  String _employmentTypeLabel(String? type) => switch (type) {
    'FULL_TIME' => 'To‘liq ish kuni',
    'PART_TIME' => 'Yarim stavka',
    'SHIFT_BASED' => 'Smenali ish',
    'FLEXIBLE' => 'Moslashuvchan ish',
    'REGULAR_SCHEDULE' => 'Doimiy jadval',
    _ => type ?? '',
  };

  Widget _serviceBadge() {
    final availability =
        post is PostInterface
            ? (post as PostInterface).serviceAvailability
            : post is MePostInterface
            ? (post as MePostInterface).serviceAvailability
            : null;
    return switch (availability) {
      'AVAILABLE' => const PremiumStatusBadge(
        label: 'Bo‘shman',
        color: AppColors.success,
      ),
      'BUSY' => const PremiumStatusBadge(
        label: 'Bandman',
        color: AppColors.warning,
      ),
      'INACTIVE' => const PremiumStatusBadge(
        label: 'Faol emas',
        color: AppColors.secondaryText,
      ),
      _ => const SizedBox.shrink(),
    };
  }

  /// Raqamni uchtalab guruhlaydi: 12345 → 12 345.
  static String _groupDigits(int number) {
    final digits = number.abs().toString();
    final buffer = StringBuffer(number < 0 ? '-' : '');
    for (var i = 0; i < digits.length; i++) {
      // Uzilmas boʻshliq — raqam ikki qatorga boʻlinib ketmaydi.
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(' ');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  // ── Qismlar ───────────────────────────────────────────────────────

  Widget _buildImage(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final placeholderColor = colors.onSurface.withValues(alpha: 0.06);

    Widget fallback() => _imageFallback(context);

    final url = post.pictureUrl;
    if (url == null || (url as String).isEmpty) return fallback();

    // Katakdagi surat kichik; `LayoutBuilder` haqiqiy kenglikni beradi va
    // surat shu oʻlchamda dekodlanadi (asl fayl emas).
    return LayoutBuilder(
      builder: (context, constraints) {
        final dpr = MediaQuery.devicePixelRatioOf(context);
        final target = constraints.maxWidth * dpr;

        return CachedNetworkImage(
          imageUrl: url.startsWith('http') ? url : 'https://ishtopchi.uz$url',
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          memCacheWidth: target.isFinite && target > 0 ? target.round() : null,
          fadeInDuration: const Duration(milliseconds: 220),
          placeholder: (context, _) => Container(color: placeholderColor),
          errorWidget: (context, _, _) => fallback(),
        );
      },
    );
  }

  Widget _imageFallback(BuildContext context) {
    final accent = _kindStyle.$2;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: .15),
            accent.withValues(alpha: .05),
          ],
        ),
      ),
      child: Center(
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .75),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Icon(
            post.postType == 'SERVICE'
                ? LucideIcons.wrench
                : switch (post.jobType) {
                  'DAILY' => LucideIcons.calendarDays,
                  'REMOTE' => LucideIcons.laptop,
                  _ => LucideIcons.briefcaseBusiness,
                },
            color: accent,
            size: 25,
          ),
        ),
      ),
    );
  }

  /// Katakdagi mazmun.
  Widget _buildBody(BuildContext context, FuncController funcController) {
    // Katak balandligi oldindan oʻlchangan. Ortib qolgan joy mazmun
    // bilan muallif qatori orasiga tushadi — shunda bir qatordagi
    // kartalarning pastki qismi bir chiziqda turadi.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _buildSummary(context, compact: true),
        _buildFooter(context, funcController),
      ],
    );
  }

  /// Sarlavha, toifa, tavsif, maosh va joylashuv.
  Widget _buildSummary(BuildContext context, {required bool compact}) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          post.title ?? 'Noma’lum'.tr,
          maxLines: compact ? 1 : 2,
          overflow: TextOverflow.ellipsis,
          style: _titleStyle(theme, compact: compact),
        ),
        const SizedBox(height: _gapS),
        Row(
          children: [
            Flexible(child: _buildCategoryChip(context)),
            if (post.jobType != null) ...[
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _jobTypeLabel(post.jobType),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _jobTypeStyle(theme),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: _gapM),
        Text(
          post.content ?? 'Tavsif yo‘q'.tr,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _descriptionStyle(theme),
        ),
        const SizedBox(height: _gapL),
        // Maosh — kartaning eng muhim raqami, shuning uchun urgʻu rangida.
        Text(
          priceText(post),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _salaryStyle(theme),
        ),
        const SizedBox(height: _gapS),
        _buildMetaRow(
          context,
          LucideIcons.mapPin,
          post.district?.name ?? 'Noma’lum'.tr,
        ),
      ],
    );
  }

  Widget _buildCategoryChip(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: _chipPadding,
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        post.category?.title ?? 'Noma’lum'.tr,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: _chipStyle(theme),
      ),
    );
  }

  Widget _buildMetaRow(BuildContext context, IconData icon, String text) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Icon(icon, size: _metaIconSize, color: _muted(theme)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _metaStyle(theme),
          ),
        ),
      ],
    );
  }

  /// Muallif va statistika — ikki qatorda.
  ///
  /// Ilgari ism, sana va koʻrishlar soni bitta qatorda edi. Tor katakda
  /// yoki katta shriftda ular sigʻmay, qator oʻngga toshib ketardi.
  Widget _buildFooter(BuildContext context, FuncController funcController) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = _muted(theme);

    final name =
        '${post.user?.firstName ?? ''} ${post.user?.lastName ?? ''}'.trim();
    final date = _relativeDate(post.createdAt);
    final postedAt = _parseIso(post.createdAt)?.toLocal();
    final dateAndTime =
        postedAt == null
            ? date
            : '$date ${DateFormat('HH:mm').format(postedAt)}';
    // Avatar ekranda 22 dp — shu oʻlchamda dekodlanadi.
    final avatarSize =
        _avatarRadius * 2 * MediaQuery.devicePixelRatioOf(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: _avatarRadius,
              backgroundColor: colors.onSurface.withValues(alpha: 0.08),
              backgroundImage:
                  post.user?.profilePicture != null
                      ? CachedNetworkImageProvider(
                        funcController.getProfileUrl(post.user?.profilePicture),
                        maxWidth: avatarSize.round(),
                        maxHeight: avatarSize.round(),
                      )
                      : null,
              child:
                  post.user?.profilePicture == null
                      ? Icon(LucideIcons.user, size: 11, color: muted)
                      : null,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _authorNameStyle(theme),
              ),
            ),
            if (post.user?.verified == true)
              Tooltip(
                message: 'Tasdiqlangan foydalanuvchi'.tr,
                child: Icon(
                  LucideIcons.badgeCheck,
                  size: 16,
                  color: colors.primary,
                ),
              ),
          ],
        ),
        const SizedBox(height: _footerGap),
        // Sana va koʻrishlar bitta matnda: qatʼiy kenglikdagi qismlar
        // yoʻq, shuning uchun eng tor katakda ham toshmaydi — ortiqchasi
        // oxiridan qisqaradi.
        Text(
          mePost && post is MeData
              ? '$dateAndTime · ${_groupDigits(post.views ?? 0)} ${'ko‘rish'.tr} · ${(post as MeData).phoneInterestCount ?? 0} telefon'
              : '$dateAndTime · ${_groupDigits(post.views ?? 0)} ${'ko‘rish'.tr}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _statStyle(theme),
        ),
        if (mePost) ...[
          const SizedBox(height: _gapL),
          _buildEditButton(context),
        ],
      ],
    );
  }

  Widget _buildEditButton(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return SizedBox(
      width: double.infinity,
      // Balandlik shrift bilan birga oʻsadi; katak hisobi ham aynan shu
      // qiymatni ishlatadi.
      height: _editButtonHeight(context),
      child: Row(
        children: [
          Expanded(
            child: TextButton(
              style: TextButton.styleFrom(
                backgroundColor: colors.primary.withValues(alpha: 0.12),
                foregroundColor: colors.primary,
                padding: const EdgeInsets.symmetric(horizontal: 5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () => _editOwnPost(context),
              child: Text('Tahrirlash'.tr, style: _editLabelStyle),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: TextButton(
              style: TextButton.styleFrom(
                backgroundColor: colors.onSurface.withValues(alpha: 0.07),
                foregroundColor: colors.onSurface,
                padding: const EdgeInsets.symmetric(horizontal: 5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () => _togglePostVisibility(context),
              child: Text(
                post.isOpen == true ? 'Yopish'.tr : 'Ochish'.tr,
                style: _editLabelStyle,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOwnStatus(BuildContext context) {
    final status = post.status?.toUpperCase();
    final label =
        post.isOpen != true
            ? 'Yopilgan'
            : status == 'PENDING'
            ? 'Tekshiruvda'
            : status == 'REJECTED'
            ? 'Rad etilgan'
            : 'Faol';
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.outline.withValues(alpha: .25)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Text(label, style: Theme.of(context).textTheme.labelSmall),
      ),
    );
  }

  Future<void> _togglePostVisibility(BuildContext context) async {
    if (post.id == null) return;
    final next = post.isOpen != true;
    final saved = await Get.find<ApiController>().updateMyPost(
      post.id!.toInt(),
      {'is_open': next},
    );
    Get.snackbar(
      saved ? 'Yangilandi'.tr : 'Xatolik'.tr,
      saved
          ? (next ? 'E’lon faol qilindi'.tr : 'E’lon vaqtincha yopildi'.tr)
          : 'E’lon holatini o‘zgartirib bo‘lmadi'.tr,
    );
  }

  /// Surat ustidagi dumaloq tugma: oʻchirish (oʻz eʼloni) yoki
  /// saralanganlarga qoʻshish.
  Widget _buildActionBadge(
    BuildContext context,
    ApiController apiController,
    FuncController funcController, {
    bool subtle = false,
  }) {
    if (mePost) {
      return _BadgeButton(
        subtle: subtle,
        icon: Icons.delete_outline_rounded,
        color: Theme.of(context).colorScheme.error,
        onPressed: () async {
          final confirmed = await showDialog<bool>(
            context: context,
            builder:
                (dialogContext) => AlertDialog(
                  title: Text('E’lonni o‘chirasizmi?'.tr),
                  content: Text('Bu amalni ortga qaytarib bo‘lmaydi.'.tr),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext, false),
                      child: Text('Bekor qilish'.tr),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(dialogContext, true),
                      child: Text('O‘chirish'.tr),
                    ),
                  ],
                ),
          );
          if (confirmed != true || post.id == null) return;
          final deleted = await apiController.deleteMyPost(post.id!.toInt());
          Get.snackbar(
            deleted ? 'Bajarildi'.tr : 'Xatolik'.tr,
            deleted ? 'E’lon o‘chirildi'.tr : 'E’lonni o‘chirib bo‘lmadi'.tr,
          );
        },
      );
    }

    return Obx(() {
      final isFavorite = funcController.wishList.any((w) => w.id == post.id);
      final colors = Theme.of(context).colorScheme;

      return _BadgeButton(
        subtle: subtle,
        icon: isFavorite ? Icons.favorite : Icons.favorite_border,
        color:
            isFavorite
                ? colors.error
                : subtle
                ? colors.onSurface.withValues(alpha: 0.55)
                : colors.onSurface,
        // Bosilganda belgi yengil "urib" qoʻyadi — holat oʻzgargani
        // darhol seziladi.
        bump: isFavorite,
        onPressed: () async {
          if (isFavorite) {
            await apiController.removeFromWishlist(post.id!.toInt());
          } else {
            await apiController.addToWishlist(post.id!.toInt());
          }
        },
      );
    });
  }

  Future<void> _editOwnPost(BuildContext context) async {
    if (post.id == null) return;
    final title = TextEditingController(text: post.title?.toString() ?? '');
    final content = TextEditingController(text: post.content?.toString() ?? '');
    Widget fields() => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: title,
          decoration: InputDecoration(labelText: 'Sarlavha'.tr),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: content,
          minLines: 3,
          maxLines: 6,
          decoration: InputDecoration(labelText: 'Tavsif'.tr),
        ),
      ],
    );
    final shouldSave = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) =>
              _isService
                  ? AlertDialog(
                    title: Text('E’lonni tahrirlash'.tr),
                    content: SingleChildScrollView(child: fields()),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        child: Text('Bekor qilish'.tr),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(dialogContext, true),
                        child: Text('Saqlash'.tr),
                      ),
                    ],
                  )
                  : Dialog(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Ish e’lonini tahrirlash',
                              style:
                                  Theme.of(dialogContext).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 18),
                            fields(),
                            const SizedBox(height: 20),
                            Row(
                              children: [
                                Expanded(
                                  child: PremiumButton(
                                    label: 'Bekor qilish',
                                    kind: PremiumButtonKind.secondary,
                                    onPressed:
                                        () =>
                                            Navigator.pop(dialogContext, false),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: PremiumButton(
                                    label: 'Saqlash',
                                    icon: LucideIcons.save,
                                    onPressed:
                                        () =>
                                            Navigator.pop(dialogContext, true),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
    );
    if (shouldSave == true &&
        title.text.trim().isNotEmpty &&
        content.text.trim().isNotEmpty) {
      final saved = await Get.find<ApiController>().updateMyPost(
        post.id!.toInt(),
        {'title': title.text.trim(), 'content': content.text.trim()},
      );
      Get.snackbar(
        saved ? 'Saqlandi'.tr : 'Xatolik'.tr,
        saved ? 'E’lon yangilandi'.tr : 'E’lon yangilanmadi'.tr,
      );
    }
    title.dispose();
    content.dispose();
  }

  FuncController get funcController => Get.find<FuncController>();

  String _jobTypeLabel(String? type) {
    switch (type) {
      case 'FULL_TIME':
        return 'To‘liq ish kuni'.tr;
      case 'TEMPORARY':
        return 'Vaqtinchalik ish'.tr;
      case 'REMOTE':
        return 'Masofaviy ish'.tr;
      case 'DAILY':
        return 'Kunlik ish'.tr;
      case 'PROJECT_BASED':
        return 'Loyihaviy ish'.tr;
      case 'INTERNSHIP':
        return 'Amaliyot'.tr;
      default:
        return 'Noma’lum'.tr;
    }
  }
}

/// Kartaning tashqi qobigʻi: fon, radius, kontur va bosish javobi.
class _CardShell extends StatefulWidget {
  const _CardShell({required this.child, required this.onTap});

  /// Karta atrofidagi boʻshliq va kontur qalinligi — katak balandligi
  /// hisobi ham shularni ishlatadi.
  static const EdgeInsets inset = EdgeInsets.symmetric(
    horizontal: 8,
    vertical: 6,
  );
  static const double borderWidth = 1;

  final Widget child;
  final VoidCallback onTap;

  @override
  State<_CardShell> createState() => _CardShellState();
}

class _CardShellState extends State<_CardShell> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final radius = BorderRadius.circular(AppTheme.radiusCard);

    return AnimatedScale(
      scale: _pressed ? 0.985 : 1.0,
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      child: Container(
        margin: _CardShell.inset,
        decoration: BoxDecoration(
          color: theme.cardTheme.color ?? colors.surfaceContainer,
          borderRadius: radius,
          // Soya oʻrniga nozik kontur — qorongʻi fonda soya koʻrinmaydi.
          border: Border.all(
            color: colors.onSurface.withValues(alpha: 0.08),
            width: _CardShell.borderWidth,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            onTapDown: (_) => _setPressed(true),
            onTapUp: (_) => _setPressed(false),
            onTapCancel: () => _setPressed(false),
            splashColor: colors.onSurface.withValues(alpha: 0.05),
            highlightColor: colors.onSurface.withValues(alpha: 0.03),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Surat ustidagi dumaloq tugma.
class _BadgeButton extends StatelessWidget {
  const _BadgeButton({
    required this.icon,
    required this.color,
    required this.onPressed,
    this.bump = false,
    this.subtle = false,
  });

  final IconData icon;
  final Color color;
  final VoidCallback onPressed;

  /// Belgi faol holatga oʻtganda yengil kattalashadi.
  final bool bump;

  /// Surat ustida emas, karta fonida turadi — fon deyarli sezilmaydi.
  final bool subtle;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Material(
      color:
          subtle
              ? colors.onSurface.withValues(alpha: 0.05)
              : colors.surface.withValues(alpha: 0.92),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: AnimatedScale(
            scale: bump ? 1.12 : 1.0,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutBack,
            child: Icon(icon, size: 18, color: color),
          ),
        ),
      ),
    );
  }
}

/// Roʻyxatdagi ixcham yorliq: belgi va matn. Matn uzun boʻlsa
/// qisqaradi — yorliq hech qachon qatordan chiqib ketmaydi.
class _Tag extends StatelessWidget {
  const _Tag({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = colors.onSurface.withValues(alpha: 0.65);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: colors.onSurface.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: muted),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
