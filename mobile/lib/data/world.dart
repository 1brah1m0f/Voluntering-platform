import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

/// Shapes of the countries, made by tool/world.mjs. Part of the app, so the map needs no internet.
class World {
  World._(this.countries);

  /// Null until the shapes are read; the maps wait for it.
  static final loaded = ValueNotifier<World?>(null);

  static void load(String text) {
    final json = jsonDecode(text) as Map<String, dynamic>;
    loaded.value = World._({
      for (final MapEntry(key: code, :value) in json.entries)
        code: Country(code, (value as Map)['name'] as String, [
          for (final part in value['parts'] as List)
            [
              for (final ring in part as List) [for (var i = 0; i < (ring as List).length; i += 2) LatLng((ring[i + 1] as int) / 100, (ring[i] as int) / 100)],
            ],
        ]),
    });
  }

  /// By ISO code.
  final Map<String, Country> countries;

  Country? at(LatLng point) => countries.values.where((c) => c.contains(point)).firstOrNull;
}

class Country {
  Country(this.code, this.name, this.parts);
  final String code;
  final String name;

  /// Each part is its outline, then the holes in it.
  final List<List<List<LatLng>>> parts;

  /// The largest part, without far islands and overseas lands.
  late final (LatLng, LatLng) _main = parts.map((p) => _box(p.first)).reduce((a, b) => _size(a) >= _size(b) ? a : b);

  /// The largest part and what lies next to it, for drawing the country alone.
  (LatLng, LatLng) get box => _main;
  Iterable<List<List<LatLng>>> get shape => parts.where((p) {
    final (a, b) = _box(p.first);
    return a.latitude <= _main.$2.latitude && b.latitude >= _main.$1.latitude && a.longitude <= _main.$2.longitude && b.longitude >= _main.$1.longitude;
  });

  static (LatLng, LatLng) _box(List<LatLng> ring) {
    var (south, west, north, east) = (90.0, 180.0, -90.0, -180.0);
    for (final p in ring) {
      south = min(south, p.latitude);
      north = max(north, p.latitude);
      west = min(west, p.longitude);
      east = max(east, p.longitude);
    }
    return (LatLng(south, west), LatLng(north, east));
  }

  static double _size((LatLng, LatLng) b) => (b.$2.latitude - b.$1.latitude) * (b.$2.longitude - b.$1.longitude);

  /// Where the map has to look, and how close, to show the country with its neighbours.
  LatLng get center => LatLng((_main.$1.latitude + _main.$2.latitude) / 2, (_main.$1.longitude + _main.$2.longitude) / 2);
  double get zoom {
    final span = max(_main.$2.longitude - _main.$1.longitude, (_main.$2.latitude - _main.$1.latitude) * 1.6);
    return (log(200 / max(span, 1)) / ln2 + 0.6).clamp(2.4, 5.2);
  }

  bool contains(LatLng p) => parts.any((rings) => _inside(rings.first, p) && !rings.skip(1).any((hole) => _inside(hole, p)));

  static bool _inside(List<LatLng> ring, LatLng p) {
    var inside = false;
    for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
      final (a, b) = (ring[i], ring[j]);
      if ((a.latitude > p.latitude) != (b.latitude > p.latitude) &&
          p.longitude < (b.longitude - a.longitude) * (p.latitude - a.latitude) / (b.latitude - a.latitude) + a.longitude) {
        inside = !inside;
      }
    }
    return inside;
  }
}
