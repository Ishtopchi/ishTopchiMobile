/// Suggest a spelling without rewriting the submitted query.
String? homeSuggestion(String query) {
  final suggestion = query
      .replaceAllMapped(
        RegExp(r"\b[kq]o['‘’ʻʼ`]?qon(da|dan)?\b", caseSensitive: false),
        (m) => "Qo‘qon${m[1] ?? ''}",
      )
      .replaceAll(RegExp(r'\bsantxnik\b', caseSensitive: false), 'santexnik');
  return query == suggestion ? null : suggestion;
}

/// Strip common location endings only on a recognized place name.
/// The UI asks the user to accept this version before searching with it.
String? homeSearchProposal(String input, Iterable<String> places) {
  final corrected = homeSuggestion(input) ?? input;
  final roots = {
    'qo‘qon',
    for (final place in places)
      place.toLowerCase().replaceFirst(
        RegExp(r' (shahri?|viloyati|tumani)$'),
        '',
      ),
  };
  final words = corrected.trim().split(RegExp(r'\s+'));
  if (words.length < 2) return homeSuggestion(input);
  final tokens = <String>[];
  for (final word in words) {
    if (RegExp(
      r'^(bormi|kerak|toping|topib|bering|menga)[?!.]?$',
      caseSensitive: false,
    ).hasMatch(word)) {
      continue;
    }
    final root = word.replaceFirst(
      RegExp(r'(dan|da)$', caseSensitive: false),
      '',
    );
    tokens.add(roots.contains(root.toLowerCase()) ? root : word);
  }
  final result = tokens.join(' ');
  return result.isEmpty || result == input.trim() ? null : result;
}

List<Map<String, dynamic>> areaQueries(
  Map<String, dynamic> base,
  List<({int region, int? district, String name})> areas,
  int? region,
  int? district,
) {
  if (areas.isEmpty) return [base];
  final selections = {
    for (final a in areas) (a.region, a.district),
    if (region != null && region > 0) (region, district),
  };
  final common =
      Map.of(base)
        ..remove('district_id')
        ..remove('region_id');
  return [
    for (final (r, d) in selections)
      if (d == null || !selections.contains((r, null)))
        {...common, if (d == null) 'region_id': r else 'district_id': d},
  ];
}
