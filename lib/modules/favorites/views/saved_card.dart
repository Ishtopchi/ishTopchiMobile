part of 'favorites_screen.dart';

extension _SavedCard on _FavoritesScreenState {
  Widget card(WishList item, bool tile) {
    final service = item.postType == 'SERVICE';
    final id = item.id;
    final provider = item.serviceProvider?.id;
    final state = _status(item);
    final label =
        service
            ? _services[state]
            : state == 'INACTIVE'
            ? 'Faol emas'
            : null;
    final location = item.district?.name ?? item.district?.region?.name;
    final url = item.pictureUrl ?? '';
    final compact = tile || MediaQuery.textScalerOf(context).scale(14) > 17;
    final fallback = ColoredBox(
      color: service ? const Color(0xffdaf5ed) : const Color(0xffe0ebff),
      child: Icon(
        service ? Icons.build_outlined : Icons.work_outline,
        color: service ? const Color(0xff00765e) : _navy,
        size: 30,
      ),
    );
    final photo = ClipRRect(
      borderRadius: BorderRadius.circular(13),
      child: SizedBox(
        width: compact ? double.infinity : 74,
        height: compact ? 100 : 76,
        child:
            url.isEmpty
                ? fallback
                : CachedNetworkImage(
                  imageUrl:
                      url.startsWith('http') ? url : 'https://ishtopchi.uz$url',
                  fit: BoxFit.cover,
                  memCacheWidth: 480,
                  placeholder: (_, _) => fallback,
                  errorWidget: (_, _, _) => fallback,
                ),
      ),
    );
    void open() => Get.to(() => PostDetailScreen(post: item));
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Saqlanganlardan olib tashlash'.tr,
          onPressed:
              id == null || removing.contains(id) ? null : () => remove(id),
          constraints: const BoxConstraints.tightFor(width: 40, height: 42),
          padding: EdgeInsets.zero,
          icon:
              removing.contains(id)
                  ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                  : const Icon(Icons.favorite, color: Color(0xffed172e)),
        ),
        PopupMenuButton<String>(
          tooltip: 'Amallar'.tr,
          padding: EdgeInsets.zero,
          icon: const Icon(Icons.more_vert),
          iconSize: 21,
          onSelected: (v) {
            if (v == 'open') {
              open();
            } else {
              matchSimilar(item);
            }
          },
          itemBuilder:
              (_) => [
                PopupMenuItem(value: 'open', child: Text('Batafsil'.tr)),
                if (item.category?.id != null || item.district?.id != null)
                  PopupMenuItem(
                    value: 'similar',
                    child: Text('O‘xshashlarini topish'.tr),
                  ),
              ],
        ),
      ],
    );
    final title = Text(
      item.title ?? item.category?.title ?? 'E’lon'.tr,
      style: const TextStyle(
        fontWeight: FontWeight.w800,
        fontSize: 16,
        height: 1.22,
      ),
    );
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (compact)
          title
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: title,
                ),
              ),
              actions,
            ],
          ),
        if (location != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                const Icon(Icons.location_on_outlined, size: 16),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(location, style: const TextStyle(fontSize: 13)),
                ),
              ],
            ),
          ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          runSpacing: 4,
          children: [
            if (service && provider != null)
              FutureBuilder<Map<String, dynamic>>(
                key: ValueKey(provider),
                future: summaries.putIfAbsent(
                  provider,
                  () => api.fetchServiceProviderSummary(provider),
                ),
                builder: (_, snapshot) {
                  final data = snapshot.data;
                  final score = double.tryParse('${data?["average_rating"]}');
                  final count =
                      int.tryParse('${data?["completed_services"]}') ?? 0;
                  final reviews = int.tryParse('${data?["review_count"]}') ?? 0;
                  if (score == null ||
                      !score.isFinite ||
                      score <= 0 ||
                      score > 5 ||
                      count < 1 ||
                      reviews < 1) {
                    return price(item);
                  }
                  return Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        color: Color(0xffffb000),
                        size: 20,
                      ),
                      Text(
                        ' ${score.toStringAsFixed(1)} ',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '($count ${"ta xizmat".tr})',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  );
                },
              )
            else
              price(item),
            if (label != null)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: switch (state) {
                    'AVAILABLE' => const Color(0xffcefacf),
                    'BUSY' => const Color(0xffffeac7),
                    _ => const Color(0xffe5e9ef),
                  },
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(
                  label.tr,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: switch (state) {
                      'AVAILABLE' => const Color(0xff076628),
                      'BUSY' => const Color(0xff824400),
                      _ => _navy,
                    },
                  ),
                ),
              ),
          ],
        ),
      ],
    );
    return Container(
      key: ValueKey(item.id),
      decoration: surface(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: open,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child:
                compact
                    ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Stack(
                          children: [
                            photo,
                            Positioned(
                              right: 3,
                              top: 3,
                              child: Material(
                                color: Theme.of(context).colorScheme.surface,
                                borderRadius: BorderRadius.circular(30),
                                child: actions,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        details,
                      ],
                    )
                    : Row(
                      children: [
                        photo,
                        const SizedBox(width: 10),
                        Expanded(child: details),
                      ],
                    ),
          ),
        ),
      ),
    );
  }

  Widget price(WishList item) => Text(
    PostCard.priceText(item).tr,
    style: TextStyle(
      color: Theme.of(context).colorScheme.primary,
      fontSize: 12,
      fontWeight: FontWeight.w600,
    ),
  );
}
