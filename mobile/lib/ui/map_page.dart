import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../data/content.dart';
import '../data/filters.dart';
import '../data/model.dart';
import '../data/store.dart';
import '../theme.dart';
import 'common.dart';
import 'opportunity_card.dart';

const _online = 'Onlayn';

/// The free tile servers the site uses too (src/app/geo.ts).
const _maps = {
  'clean': (
    'Sadə',
    'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Light_Gray_Base/MapServer/tile/{z}/{y}/{x}',
    '© Esri, HERE, © OpenStreetMap contributors',
    16,
  ),
  'standard': ('Standart', 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', '© OpenStreetMap contributors', 19),
  'satellite': ('Peyk', 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}', '© Esri World Imagery', 18),
};
const _cleanDark = 'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Dark_Gray_Base/MapServer/tile/{z}/{y}/{x}';

/// Openings by country. The list under the map says the same, also without internet.
class MapPage extends StatefulWidget {
  const MapPage({super.key});

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  final _map = MapController();
  String _kind = 'clean';

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final byCountry = <String, List<Opportunity>>{};
    for (final o in sortByDeadline(store.opportunities.where(store.isOpen), store.now)) {
      final where = o.isOnline ? _online : o.country;
      if (where.isNotEmpty) byCountry.putIfAbsent(where, () => []).add(o);
    }
    final countries = byCountry.keys.toList()
      ..sort((a, b) => byCountry[a]!.length != byCountry[b]!.length ? byCountry[b]!.length - byCountry[a]!.length : plain(a).compareTo(plain(b)));
    final (_, url, credit, maxZoom) = _maps[_kind]!;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Xəritə'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Xəritə tipi',
            icon: const Icon(Icons.layers_outlined),
            initialValue: _kind,
            onSelected: (kind) => setState(() => _kind = kind),
            itemBuilder: (_) => [for (final MapEntry(key: id, value: map) in _maps.entries) PopupMenuItem(value: id, child: Text(map.$1))],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            flex: 3,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _map,
                  options: MapOptions(
                    initialCenter: const LatLng(46, 22),
                    initialZoom: 3.2,
                    minZoom: 2,
                    maxZoom: maxZoom.toDouble(),
                    backgroundColor: dark ? const Color(0xFF1B273A) : const Color(0xFFD7E3EE),
                    interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: _kind == 'clean' && dark ? _cleanDark : url,
                      userAgentPackageName: 'com.openlyapply.app',
                      maxNativeZoom: maxZoom,
                      // Without internet the pins stay on a plain background.
                      errorTileCallback: (_, _, _) {},
                    ),
                    MarkerLayer(
                      markers: [
                        for (final country in countries)
                          if (Content.all.places[country] case final place?)
                            Marker(
                              point: LatLng(place.lat, place.lng),
                              width: 72,
                              height: 48,
                              child: _Pin(
                                country: country,
                                flag: place.flag,
                                count: byCountry[country]!.length,
                                onTap: () => _show(country, byCountry[country]!),
                              ),
                            ),
                      ],
                    ),
                  ],
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: ColoredBox(
                    color: context.look.card.withValues(alpha: 0.85),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      child: Text(credit, style: context.text.labelSmall!.copyWith(fontSize: 10)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: countries.isEmpty
                ? const Center(
                    child: EmptyNote(icon: Icons.public_off_rounded, title: 'Hazırda açıq fürsət yoxdur'),
                  )
                : ListView.separated(
                    padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
                    itemCount: countries.length,
                    separatorBuilder: (_, _) => const Divider(indent: 60),
                    itemBuilder: (_, i) {
                      final country = countries[i];
                      return ListTile(
                        tileColor: context.look.card,
                        leading: country == _online
                            ? Icon(Icons.wifi_rounded, color: context.colors.primary)
                            : Text(Content.all.places[country]?.flag ?? '🌍', style: const TextStyle(fontSize: 22)),
                        title: Text(country, style: context.text.titleSmall),
                        trailing: Text('${byCountry[country]!.length} fürsət', style: context.text.bodySmall),
                        onTap: () => _show(country, byCountry[country]!),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _show(String country, List<Opportunity> items) {
    if (Content.all.places[country] case final place? when country != _online) _map.move(LatLng(place.lat, place.lng), 4.5);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      backgroundColor: context.look.page,
      builder: (context) => ListView(
        shrinkWrap: true,
        padding: EdgeInsets.fromLTRB(16, 0, 16, 20 + MediaQuery.paddingOf(context).bottom),
        children: [
          Text(country, style: context.text.titleLarge),
          const SizedBox(height: 12),
          for (final o in items) Padding(padding: const EdgeInsets.only(bottom: 10), child: OpportunityCard(o, showDeadline: true)),
        ],
      ),
    );
  }
}

class _Pin extends StatelessWidget {
  const _Pin({required this.country, required this.flag, required this.count, required this.onTap});
  final String country;
  final String flag;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '$country, $count fürsət',
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: context.look.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: context.colors.primary, width: 1.5),
            boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 2))],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            child: MediaQuery.withNoTextScaling(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(flag, style: const TextStyle(fontSize: 15)),
                  const SizedBox(width: 5),
                  Text('$count', style: context.text.labelMedium),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
