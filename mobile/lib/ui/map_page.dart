import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../data/content.dart';
import '../data/dates.dart';
import '../data/filters.dart';
import '../data/model.dart';
import '../data/store.dart';
import '../data/world.dart';
import '../theme.dart';
import 'common.dart';
import 'opportunity_card.dart';
import 'world_map.dart';

const _start = (LatLng(47, 22), 3.0);

/// Openings by country. Touching a country on the map brings its card, and swiping the cards moves the map.
class MapPage extends StatefulWidget {
  const MapPage({super.key});

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> with SingleTickerProviderStateMixin {
  final _map = MapController();
  final _cards = PageController(viewportFraction: 0.88);
  late final _flight = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
  String? _kind;

  /// The country whose card is in front; null while the whole map is shown.
  String? _chosen;

  @override
  void dispose() {
    _flight.dispose();
    _cards.dispose();
    _map.dispose();
    super.dispose();
  }

  void _fly(LatLng to, double zoom) {
    final from = _map.camera;
    _flight.stop();
    if (MediaQuery.disableAnimationsOf(context)) {
      _map.move(to, zoom);
      return;
    }
    final way = CurvedAnimation(parent: _flight, curve: Curves.easeInOutCubic);
    void step() {
      final t = way.value;
      _map.move(
        LatLng(from.center.latitude + (to.latitude - from.center.latitude) * t, from.center.longitude + (to.longitude - from.center.longitude) * t),
        from.zoom + (zoom - from.zoom) * t,
      );
    }

    way.addListener(step);
    _flight.forward(from: 0).whenCompleteOrCancel(way.dispose);
  }

  void _show(String country) {
    setState(() => _chosen = country);
    final shape = World.loaded.value?.countries[codeOf(country)];
    if (shape == null) {
      _fly(_start.$1, _start.$2);
    } else {
      // A little lower, so the cards don't cover it.
      _fly(LatLng((shape.center.latitude - 24 / shape.zoom / shape.zoom).clamp(-55, 75), shape.center.longitude), shape.zoom);
    }
  }

  void _choose(String country, List<String> countries) {
    final at = countries.indexOf(country);
    if (at < 0) return;
    HapticFeedback.selectionClick();
    if (_cards.hasClients && _cards.page?.round() != at) {
      // Its page change shows the country.
      MediaQuery.disableAnimationsOf(context) || ((_cards.page ?? 0) - at).abs() > 3
          ? _cards.jumpToPage(at)
          : _cards.animateToPage(at, duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
    }
    _show(country);
  }

  void _filter(String? kind) {
    setState(() {
      _kind = kind;
      _chosen = null;
    });
    if (_cards.hasClients) _cards.jumpToPage(0);
    setState(() => _chosen = null);
    _fly(_start.$1, _start.$2);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final open = sortByDeadline(store.opportunities.where(store.isOpen), store.now);
    final places = byCountry(open.where((o) => _kind == null || o.kind == _kind));
    final countries = places.keys.toList();
    final used = {for (final o in open) o.kind};
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;

    return Scaffold(
      appBar: AppBar(title: const Text('Xəritə')),
      body: Stack(
        children: [
          Positioned.fill(
            child: WorldMap(
              controller: _map,
              center: _start.$1,
              zoom: _start.$2,
              fills: {
                for (final c in countries)
                  ?codeOf(c): c == _chosen ? sun : countryColor(context, places[c]!.length),
              },
              markers: [
                for (final c in [...countries.where((c) => c != _chosen), if (countries.contains(_chosen)) _chosen!])
                  if (Content.all.places[c] case final place?)
                    Marker(
                      point: LatLng(place.lat, place.lng),
                      width: CountryPin.size.width,
                      height: CountryPin.size.height,
                      child: CountryPin(country: c, count: places[c]!.length, chosen: c == _chosen, onTap: () => _choose(c, countries)),
                    ),
              ],
              onTap: (country) {
                final name = countries.where((c) => codeOf(c) == country.code).firstOrNull;
                if (name != null) return _choose(name, countries);
                showMessage(context, '${country.name}: hazırda açıq fürsət yoxdur');
              },
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                children: [
                  for (final (id, name) in [
                    (null, 'Hamısı'),
                    for (final k in kinds.entries)
                      if (used.contains(k.key)) (k.key, k.value),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(label: Text(name), selected: _kind == id, onSelected: (_) => _filter(id)),
                    ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 12,
            top: 68,
            child: Material(
              color: context.look.card,
              elevation: 2,
              borderRadius: BorderRadius.circular(14),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  IconButton(
                    tooltip: 'Yaxınlaşdır',
                    icon: const Icon(Icons.add_rounded),
                    onPressed: () => _fly(_map.camera.center, (_map.camera.zoom + 1).clamp(1.5, 7)),
                  ),
                  IconButton(
                    tooltip: 'Uzaqlaşdır',
                    icon: const Icon(Icons.remove_rounded),
                    onPressed: () => _fly(_map.camera.center, (_map.camera.zoom - 1).clamp(1.5, 7)),
                  ),
                  IconButton(
                    tooltip: 'Bütün xəritə',
                    icon: const Icon(Icons.zoom_out_map_rounded),
                    onPressed: () {
                      setState(() => _chosen = null);
                      _fly(_start.$1, _start.$2);
                    },
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              minimum: const EdgeInsets.only(bottom: 14),
              child: countries.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Panel(child: Text('Bu növdə hazırda açıq fürsət yoxdur.', style: context.text.bodyMedium)),
                    )
                  : SizedBox(
                      height: 40 + 84 * scale,
                      child: PageView.builder(
                        controller: _cards,
                        onPageChanged: (i) => _show(countries[i]),
                        itemCount: countries.length,
                        itemBuilder: (context, i) => Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          child: _CountryCard(
                            country: countries[i],
                            items: places[countries[i]]!,
                            onTap: () => _openCountry(countries[i], places[countries[i]]!),
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openCountry(String country, List<Opportunity> items) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 640),
    backgroundColor: context.look.page,
    builder: (context) => ListView(
      shrinkWrap: true,
      padding: EdgeInsets.fromLTRB(16, 0, 16, 20 + MediaQuery.paddingOf(context).bottom),
      children: [
        Text(country.isEmpty ? 'Onlayn' : '${Content.all.places[country]?.flag ?? ''} $country'.trim(), style: context.text.titleLarge),
        const SizedBox(height: 12),
        for (final o in items) Padding(padding: const EdgeInsets.only(bottom: 10), child: OpportunityCard(o)),
      ],
    ),
  );
}

class _CountryCard extends StatelessWidget {
  const _CountryCard({required this.country, required this.items, required this.onTap});
  final String country;
  final List<Opportunity> items;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final first = items.first;
    final days = daysUntil(first.deadline, StoreScope.of(context).now);
    return Material(
      color: context.look.card,
      elevation: 3,
      shadowColor: Colors.black45,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
          child: Row(
            children: [
              MediaQuery.withNoTextScaling(
                child: SizedBox(
                  width: 40,
                  child: country.isEmpty
                      ? Icon(Icons.wifi_rounded, size: 32, color: context.colors.primary)
                      : Text(Content.all.places[country]?.flag ?? '🌍', style: const TextStyle(fontSize: 32)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${country.isEmpty ? 'Onlayn' : country}, ${items.length} fürsət',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(first.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall),
                    const SizedBox(height: 4),
                    Text(
                      items.length == 1 ? daysLeft(days) : 'İlk son tarix: ${daysLeft(days).toLowerCase()}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.labelMedium!.copyWith(color: context.look.deadline(days)),
                    ),
                  ],
                ),
              ),
              Icon(Icons.expand_less_rounded, color: context.look.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// A small map that leads to the big one.
class MapCard extends StatelessWidget {
  const MapCard({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final places = byCountry(store.opportunities.where(store.isOpen))..remove('');
    final count = places.values.fold(0, (n, list) => n + list.length);
    return Semantics(
      button: true,
      label: 'Xəritəni aç. ${places.length} ölkədə $count fürsət',
      excludeSemantics: true,
      child: Material(
        color: context.look.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: context.look.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openPage<void>(context, const MapPage()),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 190,
                child: IgnorePointer(
                  child: WorldMap(
                    center: const LatLng(47, 23),
                    zoom: 2.6,
                    fills: {
                      for (final MapEntry(key: c, value: list) in places.entries)
                        ?codeOf(c): countryColor(context, list.length),
                    },
                    markers: [
                      for (final MapEntry(key: c, value: list) in places.entries.take(8))
                        if (Content.all.places[c] case final place?)
                          Marker(
                            point: LatLng(place.lat, place.lng),
                            width: CountryPin.size.width,
                            height: CountryPin.size.height,
                            child: CountryPin(country: c, count: list.length),
                          ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Xəritədə axtar', style: context.text.titleMedium),
                          Text('${places.length} ölkədə $count fürsət', style: context.text.bodySmall),
                        ],
                      ),
                    ),
                    Icon(Icons.arrow_forward_rounded, color: context.colors.primary),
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
