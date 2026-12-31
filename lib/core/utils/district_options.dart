List<Map<String, dynamic>> districtOptions(
  int regionId,
  Iterable<Map<String, dynamic>> regions, [
  Iterable<dynamic>? fallback,
]) {
  final source =
      fallback ??
      regions.where((r) => r['id'] == regionId).firstOrNull?['districts'];
  final rows = <int, Map<String, dynamic>>{};
  if (source is Iterable) {
    for (final row in source) {
      if (row is! Map ||
          row['id'] is! int ||
          (row['name'] ?? '').toString().trim().isEmpty)
        continue;
      final parent =
          row['region'] is Map ? row['region']['id'] : row['region_id'];
      if (parent != null && parent.toString() != regionId.toString()) continue;
      rows[row['id'] as int] = Map<String, dynamic>.from(row);
    }
  }
  return rows.values.toList()
    ..sort((a, b) => a['name'].toString().compareTo(b['name'].toString()));
}
