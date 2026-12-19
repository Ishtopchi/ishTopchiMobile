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
  const MapPostsScreen({super.key, this.search, this.postType});

  final String? search;
  final String? postType;

  @override
  State<MapPostsScreen> createState() => _MapPostsScreenState();
}

class _MapPostsScreenState extends State<MapPostsScreen> {
  final MapController _map = MapController();
  List<Data> _posts = const [];
  Data? _selected;
  bool _loading = true;
  bool _mapReady = false;
  bool _tilesUnavailable = false;
  bool _locating = false;
  LatLng? _myLocation;
  String? _error;

  @override
  void initState() {
    super.initState();
    // The first frame must show the page chrome even when the API or map
    // controller is unavailable on this device.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  @override
  void dispose() {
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
      if (_point(post) case final point?) (post: post, point: point),
  ];

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final posts = await Get.find<ApiController>().fetchMapPosts(
        search: widget.search,
        postType: widget.postType,
      );
      if (!mounted) return;
      setState(() {
        _posts = posts;
        _selected = null;
        _loading = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => _fitPins());
    } catch (_) {
      if (!mounted) return;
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
      _map.fitCamera(
        CameraFit.coordinates(
          coordinates: points,
          padding: const EdgeInsets.fromLTRB(48, 100, 48, 185),
          maxZoom: 12,
        ),
      );
    }
  }

  Future<void> _locateMe() async {
    if (_locating) return;
    setState(() => _locating = true);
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
      if (!mounted) return;
      final point = LatLng(position.latitude, position.longitude);
      setState(() => _myLocation = point);
      if (_mapReady) _map.move(point, 14);
    } catch (error) {
      if (!mounted) return;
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
    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      appBar: AppBar(title: const Text('Xaritadagi e’lonlar')),
      body: Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: Color(0xFFF2F5FA))),
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: const LatLng(41.3111, 69.2401),
              initialZoom: 5.6,
              onMapReady: () {
                _mapReady = true;
                _fitPins();
              },
              onTap: (_, _) => setState(() => _selected = null),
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
                  headers: {'User-Agent': 'IshTopchi (+https://ishtopchi.uz)'},
                ),
                errorTileCallback: (_, _, _) {
                  if (_tilesUnavailable || !mounted) return;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) setState(() => _tilesUnavailable = true);
                  });
                },
              ),
              MarkerLayer(
                markers: [
                  if (_myLocation case final point?)
                    Marker(
                      point: point,
                      width: 30,
                      height: 30,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: const Color(0xFF2563EB),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 4),
                          boxShadow: const [
                            BoxShadow(color: Color(0x44000000), blurRadius: 8),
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
                        onTap: () => setState(() => _selected = pin.post),
                        child: Container(
                          decoration: BoxDecoration(
                            color:
                                _selected?.id == pin.post.id
                                    ? const Color(0xFF315FB5)
                                    : navy,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x33000000),
                                blurRadius: 7,
                              ),
                            ],
                          ),
                          child: Icon(
                            pin.post.postType == 'SERVICE'
                                ? LucideIcons.wrench
                                : LucideIcons.briefcaseBusiness,
                            color: Colors.white,
                            size: 19,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const AppMapAttribution(alignment: Alignment.topRight),
            ],
          ),
          Positioned(
            top: 12,
            left: 12,
            child: _mapBadge(
              _loading
                  ? 'E’lonlar yuklanmoqda…'
                  : '${pins.length} ta e’lon xaritada',
            ),
          ),
          Positioned(
            right: 12,
            bottom: 170 + bottomSafe,
            child: Column(
              children: [
                _mapControl(
                  LucideIcons.locate,
                  _locating
                      ? 'Joylashuv aniqlanmoqda'
                      : 'Turgan joyimni ko‘rsatish',
                  _locateMe,
                ),
                const SizedBox(height: 8),
                _mapControl(
                  LucideIcons.plus,
                  'Yaqinlashtirish',
                  () => _map.move(_map.camera.center, _map.camera.zoom + 1),
                ),
                const SizedBox(height: 8),
                _mapControl(
                  LucideIcons.minus,
                  'Uzoqlashtirish',
                  () => _map.move(_map.camera.center, _map.camera.zoom - 1),
                ),
                const SizedBox(height: 8),
                _mapControl(
                  LucideIcons.scan,
                  'Barcha belgilarni ko‘rish',
                  _fitPins,
                ),
              ],
            ),
          ),
          if (_tilesUnavailable)
            Positioned(
              top: 58,
              left: 12,
              right: 12,
              child: _messageCard('Xarita yuklanmadi. Internetni tekshiring.'),
            ),
          if (!_loading && (_error != null || pins.isEmpty))
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: _messageCard(
                  _error ??
                      'Bu qidiruvdagi e’lonlarda xarita manzili ko‘rsatilmagan.',
                  retry: _error != null ? _load : null,
                ),
              ),
            ),
          if (_loading) const Center(child: CircularProgressIndicator()),
          if (_selected != null)
            Positioned(
              left: 12,
              right: 12,
              bottom: 12 + bottomSafe,
              child: _postPreview(_selected!),
            ),
          if (!_loading && _selected == null && _posts.length >= 500)
            Positioned(
              left: 12,
              right: 12,
              bottom: 12 + bottomSafe,
              child: _messageCard(
                'Xaritada eng yangi 500 ta e’lon ko‘rsatilmoqda.',
              ),
            ),
        ],
      ),
    );
  }

  Widget _mapBadge(String text) => Material(
    color: const Color(0xFF0A2A66),
    borderRadius: BorderRadius.circular(12),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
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
