import '../../profile/views/account_ui.dart' show accountBar;
import '../../../common/widgets/post_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../common/widgets/map_attribution.dart';
import '../../../controllers/api_controller.dart';
import '../../../core/models/post_model.dart';
import 'post_detail_screen.dart';

/// Asosiy lenta qidiruvi va filtrlariga mos e'lonlarni xaritada ko'rsatadi.
class MapPostsScreen extends StatefulWidget {
  const MapPostsScreen({
    super.key,
    this.search,
    this.postType,
    this.initialType = 0,
  });

  final String? search;
  final String? postType;
  final int initialType;
  int get category =>
      initialType == 0 && postType == 'SERVICE' ? 2 : initialType;

  @override
  State<MapPostsScreen> createState() => _MapPostsScreenState();
}

class _MapPostsScreenState extends State<MapPostsScreen> {
  final MapController _map = MapController();
  List<Data> _posts = const [];

  bool _loading = true;
  bool _mapReady = false;
  bool _tilesUnavailable = false;
  bool _locating = false;
  LatLng? _myLocation;
  String? _error;
  LatLng? _center;
  final _sheet = DraggableScrollableController();
  int _selection = 0;
  bool _choosing = false, _grid = false;
  int _radius = 0, _type = 0;
  static const _kinds = [
    ('Hammasi', Icons.apps_rounded, Color(0xff062960)),
    ('Ish e’lonlari', LucideIcons.briefcaseBusiness, Color(0xff0754cc)),
    ('Xizmatlar', LucideIcons.wrench, Color(0xff00855e)),
    ('Kunlik ishlar', LucideIcons.calendarDays, Color(0xffea7600)),
    ('Masofaviy', LucideIcons.laptop, Color(0xff7532bc)),
  ];
  int _kind(Data p) =>
      p.postType == 'SERVICE'
          ? 2
          : p.jobType == 'DAILY'
          ? 3
          : p.jobType == 'REMOTE'
          ? 4
          : 1;
  double _km(LatLng p) => const Distance()(_center!, p) / 1000;
  void _focus(LatLng p, {bool manual = false}) {
    _selection++;
    setState(() {
      _center = p;
      _choosing = manual;
    });
    if (_mapReady) {
      _map.move(
        p,
        _radius == 0
            ? 14
            : _radius <= 3
            ? 12
            : _radius <= 10
            ? 10
            : 9,
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _type = widget.category;
    // The first frame must show the page chrome even when the API or map
    // controller is unavailable on this device.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  @override
  void dispose() {
    _sheet.dispose();
    _map.dispose();
    super.dispose();
  }

  LatLng? _point(Data post) {
    final lat = double.tryParse(post.location?.latitude ?? '');
    final lon = double.tryParse(post.location?.longitude ?? '');
    if (lat == null ||
        lon == null ||
        !lat.isFinite ||
        !lon.isFinite ||
        lat < 37 ||
        lat > 46 ||
        lon < 55 ||
        lon > 74) {
      return null;
    }
    return LatLng(lat, lon);
  }

  List<({Data post, LatLng point})> get _pins => [
    for (final post in _posts)
      if (_type == 0 ||
          (_type == 1 && post.postType != 'SERVICE') ||
          _type == _kind(post))
        if (_point(post) case final point?)
          if (_center == null || _radius == 0 || _km(point) <= _radius)
            (post: post, point: point),
  ];

  int _revision = 0;
  Future<void> _load() async {
    final revision = ++_revision;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final posts = await Get.find<ApiController>().fetchMapPosts(
        search: widget.search,
        postType:
            _type == 2
                ? 'SERVICE'
                : _type == 0
                ? null
                : 'JOB',
        changeType: _type != widget.category,
        jobType:
            _type == 3
                ? 'DAILY'
                : _type == 4
                ? 'REMOTE'
                : null,
      );
      if (!mounted || revision != _revision) return;
      setState(() {
        _posts = posts;

        _loading = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_center == null && !_choosing) _fitPins();
      });
    } catch (_) {
      if (!mounted || revision != _revision) return;
      setState(() {
        _loading = false;
        _error =
            'Xaritadagi e’lonlarni yuklab bo‘lmadi. Internetni tekshiring.';
      });
    }
  }

  void _fitPins() {
    if (!mounted || !_mapReady) return;
    final points = _pins.map((pin) => pin.point).toList();
    if (points.isEmpty) return;
    if (points.length == 1) {
      _map.move(points.first, 12);
    } else {
      if (_map.camera.nonRotatedSize.height < 300) return;
      _map.fitCamera(
        CameraFit.coordinates(
          coordinates: points,
          padding: EdgeInsets.fromLTRB(
            48,
            60,
            48,
            _map.camera.nonRotatedSize.height * .32 + 62,
          ),
          maxZoom: 12,
        ),
      );
    }
  }

  Future<void> _locateMe() async {
    if (_locating) return;
    final request = ++_selection;
    setState(() {
      _locating = true;
      _choosing = false;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw StateError('Telefon joylashuv xizmati o‘chirilgan.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw StateError('Joylashuvga ruxsat berilmadi.');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      if (!mounted || request != _selection) return;
      final point = LatLng(position.latitude, position.longitude);
      setState(() => _myLocation = point);
      _focus(point);
    } catch (error) {
      if (!mounted || request != _selection) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is StateError
                ? error.message.toString()
                : 'Joylashuvni aniqlab bo‘lmadi. Qayta urinib ko‘ring.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF0A2A66);
    final pins = _pins;
    if (_center != null) {
      pins.sort((a, b) => _km(a.point).compareTo(_km(b.point)));
    }
    return Scaffold(
      appBar: accountBar(context, 'Xaritadagi e’lonlar'),
      body: SafeArea(
        child: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                children: [
                  for (int i = 0; i < _kinds.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        showCheckmark: false,
                        selectedColor: navy,
                        avatar: Icon(
                          _kinds[i].$2,
                          size: 17,
                          color: i == _type ? Colors.white : _kinds[i].$3,
                        ),
                        label: Text(
                          _kinds[i].$1,
                          style: TextStyle(
                            fontSize: 12,
                            color: i == _type ? Colors.white : null,
                          ),
                        ),
                        selected: i == _type,
                        onSelected: (_) {
                          setState(() {
                            _type = i;
                            _posts = const [];
                          });
                          _load();
                        },
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final height = box.maxHeight;
                  return Stack(
                    children: [
                      const Positioned.fill(
                        child: ColoredBox(color: Color(0xFFF2F5FA)),
                      ),
                      FlutterMap(
                        mapController: _map,
                        options: MapOptions(
                          initialCenter: const LatLng(41.3111, 69.2401),
                          initialZoom: 5.6,
                          onMapReady: () {
                            _mapReady = true;
                            _fitPins();
                          },
                          onTap: (_, point) {
                            _focus(point, manual: true);
                          },
                        ),
                        children: [
                          TileLayer(
                            urlTemplate: const String.fromEnvironment(
                              'ISHTOPCHI_MAP_TILE_URL',
                              defaultValue:
                                  'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                            ),
                            userAgentPackageName: 'torex.top.ishtopchi',
                            tileProvider: NetworkTileProvider(
                              headers: {
                                'User-Agent':
                                    'IshTopchi (+https://ishtopchi.uz)',
                              },
                            ),
                            errorTileCallback: (_, _, _) {
                              if (_tilesUnavailable || !mounted) return;
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (mounted) {
                                  setState(() => _tilesUnavailable = true);
                                }
                              });
                            },
                          ),
                          if (_center != null && _radius > 0)
                            CircleLayer(
                              circles: [
                                CircleMarker(
                                  point: _center!,
                                  radius: _radius * 1000.0,
                                  useRadiusInMeter: true,
                                  color: const Color(0x262576ff),
                                  borderColor: Colors.blue,
                                  borderStrokeWidth: 1.5,
                                ),
                              ],
                            ),
                          MarkerLayer(
                            markers: [
                              if (_center != null && _center != _myLocation)
                                Marker(
                                  point: _center!,
                                  width: 40,
                                  height: 40,
                                  child: const Icon(
                                    Icons.location_pin,
                                    color: Colors.red,
                                    size: 38,
                                  ),
                                ),
                              if (_myLocation case final point?)
                                Marker(
                                  point: point,
                                  width: 30,
                                  height: 30,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF2563EB),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 4,
                                      ),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Color(0x44000000),
                                          blurRadius: 8,
                                        ),
                                      ],
                                    ),
                                    child: const SizedBox.expand(),
                                  ),
                                ),
                              for (final pin in pins)
                                Marker(
                                  point: pin.point,
                                  width: 46,
                                  height: 46,
                                  child: GestureDetector(
                                    onTap: () {
                                      if (_choosing) {
                                        _focus(pin.point, manual: true);
                                      } else {
                                        showModalBottomSheet(
                                          context: context,
                                          useSafeArea: true,
                                          builder:
                                              (_) => SafeArea(
                                                child: SingleChildScrollView(
                                                  child: _postPreview(pin.post),
                                                ),
                                              ),
                                        );
                                      }
                                    },
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: _kinds[_kind(pin.post)].$3,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 3,
                                        ),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Color(0x33000000),
                                            blurRadius: 7,
                                          ),
                                        ],
                                      ),
                                      child: Icon(
                                        _kinds[_kind(pin.post)].$2,
                                        color: Colors.white,
                                        size: 19,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const AppMapAttribution(
                            alignment: Alignment.topRight,
                          ),
                        ],
                      ),
                      Positioned(
                        left: 8,
                        top: 10,
                        bottom: height * .32 + 65,
                        child: SingleChildScrollView(
                          child: Column(
                            children: [
                              _mapControl(
                                LucideIcons.plus,
                                'Yaqinlashtirish',
                                () => _map.move(
                                  _map.camera.center,
                                  _map.camera.zoom + 1,
                                ),
                              ),
                              const SizedBox(height: 5),
                              _mapControl(
                                LucideIcons.minus,
                                'Uzoqlashtirish',
                                () => _map.move(
                                  _map.camera.center,
                                  _map.camera.zoom - 1,
                                ),
                              ),
                              const SizedBox(height: 5),
                              _mapControl(
                                LucideIcons.locate,
                                _locating
                                    ? 'Joylashuv aniqlanmoqda'
                                    : 'Turgan joyimni ko‘rsatish',
                                _locateMe,
                              ),
                              const SizedBox(height: 5),
                              _mapControl(
                                LucideIcons.scan,
                                'Barcha belgilarni ko‘rish',
                                _fitPins,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_loading)
                        const Center(child: CircularProgressIndicator()),
                      if (_tilesUnavailable || _choosing)
                        Positioned(
                          top: 46,
                          left: 68,
                          right: 8,
                          child: IgnorePointer(
                            child: _messageCard(
                              _choosing
                                  ? 'Xaritada kerakli joyni bosing'
                                  : 'Xarita yuklanmadi. Internetni tekshiring.',
                            ),
                          ),
                        ),
                      AnimatedBuilder(
                        animation: _sheet,
                        builder: (_, child) {
                          final extent = _sheet.isAttached ? _sheet.size : .32;
                          return Positioned(
                            left: 0,
                            right: 0,
                            bottom: height * extent + 6,
                            child: Offstage(
                              offstage: height * (1 - extent) < 100,
                              child: child,
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Row(
                            children: [
                              Material(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(30),
                                child: PopupMenuButton<int>(
                                  initialValue: _radius,
                                  itemBuilder:
                                      (_) => [
                                        for (final n in [
                                          0,
                                          1,
                                          3,
                                          5,
                                          10,
                                          25,
                                          50,
                                        ])
                                          PopupMenuItem(
                                            value: n,
                                            child: Text(
                                              n == 0 ? 'Chegarasiz' : '$n km',
                                            ),
                                          ),
                                      ],
                                  onSelected: (r) {
                                    _radius = r;
                                    _focus(
                                      _center ?? _map.camera.center,
                                      manual: _choosing,
                                    );
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 14,
                                    ),
                                    child: Text(
                                      _radius == 0
                                          ? 'Radius ▾'
                                          : '$_radius km ▾',
                                      style: const TextStyle(
                                        color: navy,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    padding: const EdgeInsets.all(7),
                                    minimumSize: const Size(0, 48),
                                  ),
                                  onPressed: _locating ? null : _locateMe,
                                  child: const Text(
                                    'Hozirgi joyim',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: FilledButton.tonal(
                                  style: FilledButton.styleFrom(
                                    padding: const EdgeInsets.all(7),
                                    minimumSize: const Size(0, 48),
                                  ),
                                  onPressed:
                                      () => setState(() {
                                        _selection++;
                                        _choosing = !_choosing;
                                      }),
                                  child: Text(
                                    _choosing
                                        ? 'Tanlashni tugatish'
                                        : 'Boshqa joyni tanlash',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      DraggableScrollableSheet(
                        controller: _sheet,
                        initialChildSize: .32,
                        minChildSize: .16,
                        maxChildSize: .9,
                        builder:
                            (context, scroll) => Material(
                              elevation: 8,
                              color: Theme.of(context).colorScheme.surface,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(26),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: CustomScrollView(
                                controller: scroll,
                                slivers: [
                                  SliverToBoxAdapter(
                                    child: Column(
                                      children: [
                                        Container(
                                          width: 44,
                                          height: 5,
                                          margin: const EdgeInsets.only(top: 9),
                                          decoration: BoxDecoration(
                                            color: Colors.blueGrey,
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                          ),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  '${_center == null ? "Xaritadagi" : "Yaqin atrofdagi"} e’lonlar · ${pins.length}',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w800,
                                                    fontSize: 15,
                                                  ),
                                                ),
                                              ),
                                              for (final g in [false, true])
                                                IconButton(
                                                  isSelected: _grid == g,
                                                  tooltip:
                                                      g ? 'Panjara' : 'Ro‘yxat',
                                                  onPressed:
                                                      () => setState(
                                                        () => _grid = g,
                                                      ),
                                                  icon: Icon(
                                                    g
                                                        ? Icons.grid_view
                                                        : Icons
                                                            .format_list_bulleted,
                                                  ),
                                                  style: IconButton.styleFrom(
                                                    backgroundColor:
                                                        g == _grid
                                                            ? navy
                                                            : null,
                                                    foregroundColor:
                                                        g == _grid
                                                            ? Colors.white
                                                            : null,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        if (_posts.length >= 500)
                                          const Text(
                                            'Har bir hududdan 500 tagacha e’lon yuklanadi.',
                                          ),
                                        if (!_loading && pins.isEmpty)
                                          _messageCard(
                                            _error ??
                                                'Tanlangan hududda mos xaritali e’lon yo‘q.',
                                            retry:
                                                _error == null ? null : _load,
                                          ),
                                      ],
                                    ),
                                  ),
                                  SliverPadding(
                                    padding: const EdgeInsets.all(8),
                                    sliver:
                                        _grid
                                            ? SliverGrid(
                                              gridDelegate:
                                                  PostCard.gridDelegate(
                                                    context,
                                                  ),
                                              delegate:
                                                  SliverChildBuilderDelegate(
                                                    (_, i) => _tile(pins[i]),
                                                    childCount: pins.length,
                                                  ),
                                            )
                                            : SliverList.builder(
                                              itemCount: pins.length,
                                              itemBuilder:
                                                  (_, i) => _tile(pins[i]),
                                            ),
                                  ),
                                ],
                              ),
                            ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(({Data post, LatLng point}) item) => Stack(
    fit: _grid ? StackFit.expand : StackFit.loose,
    children: [
      PostCard(post: item.post, mePost: false, grid: _grid),
      if (_center != null)
        Positioned(
          left: 12,
          top: _grid ? 40 : 36,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black87,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Text(
                  '${_km(item.point).toStringAsFixed(1)} km',
                  style: const TextStyle(color: Colors.white, fontSize: 11),
                ),
              ),
            ),
          ),
        ),
    ],
  );

  Widget _mapControl(IconData icon, String label, VoidCallback onTap) =>
      Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        elevation: 2,
        child: IconButton(
          tooltip: label,
          onPressed: onTap,
          icon: Icon(icon, color: const Color(0xFF0A2A66)),
        ),
      );

  Widget _messageCard(String text, {VoidCallback? retry}) => Material(
    color: Theme.of(context).colorScheme.surface,
    borderRadius: BorderRadius.circular(16),
    elevation: 3,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, textAlign: TextAlign.center),
          if (retry != null)
            TextButton(onPressed: retry, child: const Text('Qayta yuklash')),
        ],
      ),
    ),
  );

  Widget _postPreview(Data post) {
    final area = post.district?.name ?? post.district?.region?.name ?? '';
    return Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(18),
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              post.title ?? 'E’lon',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            Text(PostCard.priceText(post)),
            if (area.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(area, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Get.to(() => PostDetailScreen(post: post)),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0A2A66),
                ),
                child: const Text('E’lonni ko‘rish'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
