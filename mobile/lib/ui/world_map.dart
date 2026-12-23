import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../data/content.dart';
import '../data/model.dart';
import '../data/world.dart';
import '../theme.dart';

/// The app's own map: countries as shapes, with the ones that matter coloured.
class WorldMap extends StatelessWidget {
  const WorldMap({super.key, this.controller, this.fills = const {}, this.markers = const [], this.center = const LatLng(47, 22), this.zoom = 2.7, this.onTap});
  final MapController? controller;

  /// Colours by ISO code.
  final Map<String, Color> fills;
  final List<Marker> markers;
  final LatLng center;
  final double zoom;

  /// Gets the country that was touched. Without it the map is only a picture.
  final ValueChanged<Country>? onTap;

  static List<Polygon> _shapes(Iterable<Country> countries, Color Function(Country) fill, Color border) => [
    for (final c in countries)
      for (final part in c.parts)
        Polygon(points: part.first, holePointsList: part.length > 1 ? part.sublist(1) : null, color: fill(c), borderColor: border, borderStrokeWidth: 0.7),
  ];

  /// All countries in one colour are the same for every map, so they are made once for each theme.
  static final _plain = <Color, List<Polygon>>{};

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: World.loaded,
    builder: (context, world, _) {
      final look = context.look;
      if (world == null) return ColoredBox(color: look.water);
      final tap = onTap;
      return FlutterMap(
        mapController: controller,
        options: MapOptions(
          initialCenter: center,
          initialZoom: zoom,
          minZoom: 1.5,
          maxZoom: 7,
          backgroundColor: look.water,
          backgroundGridOptions: null,
          cameraConstraint: const CameraConstraint.containLatitude(80, -60),
          interactionOptions: InteractionOptions(flags: tap == null ? InteractiveFlag.none : InteractiveFlag.all & ~InteractiveFlag.rotate),
          onTap: tap == null
              ? null
              : (_, point) {
                  if (world.at(point) case final country?) tap(country);
                },
        ),
        children: [
          PolygonLayer(polygons: _plain[look.land] ??= _shapes(world.countries.values, (_) => look.land, look.border), polygonLabels: false),
          PolygonLayer(polygons: _shapes(fills.keys.map((code) => world.countries[code]).nonNulls, (c) => fills[c.code]!, look.card), polygonLabels: false),
          if (markers.isNotEmpty) MarkerLayer(markers: markers),
        ],
      );
    },
  );
}

/// Open openings by country, the country with the most of them first. Online ones are under "".
Map<String, List<Opportunity>> byCountry(Iterable<Opportunity> open) {
  final found = <String, List<Opportunity>>{};
  for (final o in open) {
    final where = o.isOnline ? '' : o.country;
    if (where.isEmpty && !o.isOnline) continue;
    found.putIfAbsent(where, () => []).add(o);
  }
  final names = found.keys.toList()..sort((a, b) => a.isEmpty != b.isEmpty ? (a.isEmpty ? 1 : -1) : found[b]!.length - found[a]!.length);
  return {for (final n in names) n: found[n]!};
}

String? codeOf(String country) => Content.all.places[country]?.code;

/// Darker with more openings.
Color countryColor(BuildContext context, int count) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return switch (count) {
    1 => dark ? const Color(0xFF3568B0) : const Color(0xFF8FBDF7),
    2 => dark ? const Color(0xFF4A86DB) : const Color(0xFF4A94EE),
    _ => dark ? const Color(0xFF6BA5F8) : const Color(0xFF006CE4),
  };
}

/// Flag and number on the map.
class CountryPin extends StatelessWidget {
  const CountryPin({super.key, required this.country, required this.count, this.chosen = false, this.onTap});
  final String country;
  final int count;
  final bool chosen;
  final VoidCallback? onTap;

  static const size = Size(76, 48);

  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    selected: chosen,
    label: '$country, $count fürsət',
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Center(
        child: AnimatedScale(
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 220),
          curve: Curves.easeOutBack,
          scale: chosen ? 1.18 : 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: chosen ? sun : context.look.card,
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 5, offset: Offset(0, 1.5))],
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: MediaQuery.withNoTextScaling(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(Content.all.places[country]?.flag ?? '', style: const TextStyle(fontSize: 14)),
                    const SizedBox(width: 5),
                    Text('$count', style: context.text.labelMedium!.copyWith(color: chosen ? const Color(0xFF1A1A1A) : null)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
