import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../data/dates.dart';
import '../data/filters.dart';
import '../data/model.dart';
import '../data/person.dart';
import '../data/section.dart';
import '../data/store.dart';
import '../theme.dart';
import 'calendar_page.dart';
import 'common.dart';
import 'filter_sheet.dart';
import 'map_page.dart';
import 'opportunity_card.dart';

/// The openings as a timeline of deadlines.
class ListPage extends StatefulWidget {
  const ListPage({super.key});

  @override
  State<ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<ListPage> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  late final Store _store = StoreScope.read(context);
  Filters get _filters => _store.filters;

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _set(Filters filters) {
    _store.setFilters(filters);
    // Otherwise a shorter list could open somewhere in its middle.
    if (_scroll.hasClients && _scroll.offset > 0) _scroll.jumpTo(0);
  }

  void _clear() {
    _search.clear();
    _set(const Filters());
  }

  Future<void> _openFilters() async {
    FocusScope.of(context).unfocus();
    final chosen = await showFilterSheet(context, _filters);
    if (chosen != null && mounted) _set(chosen);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final profile = store.profile;
    final found = _filters.apply(store.opportunities, store.now, interests: profile?.interests ?? const []);
    final margin = sideMargin(context);
    // Filters can also come from a saved search or another page.
    if (_search.text.trim() != _filters.query.trim()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _search.text.trim() != _filters.query.trim()) _search.text = _filters.query;
      });
    }

    // Openings with the same last day stand next to one date.
    final days = <DateTime, List<Opportunity>>{};
    for (final o in found) {
      days.putIfAbsent(o.deadline, () => []).add(o);
    }
    final groups = days.entries.toList();
    final best = _filters.mine ? sortByMatch(found, store.matches) : const <Opportunity>[];

    return RefreshIndicator(
      onRefresh: store.refresh,
      edgeOffset: MediaQuery.paddingOf(context).top + _searchHeight,
      child: CustomScrollView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverAppBar(
            pinned: true,
            toolbarHeight: 0,
            expandedHeight: _logoHeight + _searchHeight,
            flexibleSpace: FlexibleSpaceBar(
              background: SafeArea(
                bottom: false,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(margin, 4, margin - 8, 0),
                    child: Row(
                      children: [
                        Image.asset('assets/brand/logo-white.png', height: 30, semanticLabel: 'Openly'),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Xəritə',
                          onPressed: () => openPage<void>(context, const MapPage()),
                          icon: const Icon(Icons.map_outlined, color: Colors.white),
                        ),
                        IconButton(
                          tooltip: 'Təqvim',
                          onPressed: () => openPage<void>(context, const CalendarPage()),
                          icon: const Icon(Icons.calendar_month_outlined, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            bottom: PreferredSize(
              preferredSize: Size.fromHeight(_searchHeight),
              child: Padding(
                padding: EdgeInsets.fromLTRB(margin, 6, margin, 12),
                child: _SearchField(
                  controller: _search,
                  filterCount: _filters.count,
                  onChanged: (text) => _set(_filters.copyWith(query: text)),
                  onFilters: _openFilters,
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: _QuickFilters(filters: _filters, margin: margin, personal: profile?.interests.isNotEmpty ?? false, onChanged: _set),
          ),
          if (store.loadError != null && store.opportunities.isNotEmpty) SliverToBoxAdapter(child: _OldNote(margin: margin)),
          if (store.opportunities.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: store.loadError == null
                  ? const Center(child: CircularProgressIndicator())
                  : EmptyNote(
                      icon: Icons.wifi_off_rounded,
                      title: 'Fürsətlər yüklənmədi',
                      text: store.loadError,
                      button: 'Yenidən cəhd et',
                      onPressed: store.loading ? null : store.refresh,
                    ),
            )
          else if (found.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyNote(
                icon: Icons.search_off_rounded,
                title: 'Uyğun fürsət tapılmadı',
                text: 'Başqa söz yaz və ya filtrləri təmizlə.',
                button: 'Filtrləri təmizlə',
                onPressed: _clear,
              ),
            )
          else ...[
            SliverPadding(
              padding: EdgeInsets.fromLTRB(margin, 4, margin, 12),
              sliver: SliverToBoxAdapter(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(child: Text(_filtered ? '${found.length} nəticə' : '${found.length} açıq fürsət', style: context.text.bodySmall)),
                    if (_filtered && store.signedIn && !store.searches.any((s) => s.params == _filters.toParams()))
                      TextButton(onPressed: _saveSearch, child: const Text('Axtarışı saxla')),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(margin, 0, margin, 24),
              sliver: _filters.mine
                  // Best match first, so the dates are on the cards.
                  ? SliverList.separated(
                      itemCount: best.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => OpportunityCard(best[i], key: ValueKey(best[i].id), showDeadline: true, showFit: true),
                    )
                  : SliverList.separated(
                      itemCount: groups.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 14),
                      itemBuilder: (_, i) => _DayGroup(day: groups[i].key, items: groups[i].value),
                    ),
            ),
          ],
        ],
      ),
    );
  }

  bool get _filtered => _filters.count > 0 || _filters.query.trim().isNotEmpty;

  Future<void> _saveSearch() async {
    final name = await askText(context, title: 'Axtarışı saxla', label: 'Axtarışın adı', text: _filters.title, action: 'Saxla', max: 60);
    if (name == null || !mounted) return;
    final values = {'name': name, 'params': _filters.toParams()};
    if (await attempt(context, () => _store.change(Change.insert(Section.searches, Store.newId(), values))) && mounted) {
      showMessage(context, 'Saxlanıldı. Axtarış ana səhifəndə görünəcək.');
    }
  }

  static const _logoHeight = 52.0;

  /// The field grows with the text size of the phone.
  double get _searchHeight => 18 + max(52, 26 + MediaQuery.textScalerOf(context).scale(16) * 1.3);
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.filterCount, required this.onChanged, required this.onFilters});
  final TextEditingController controller;
  final int filterCount;
  final ValueChanged<String> onChanged;
  final VoidCallback onFilters;

  @override
  Widget build(BuildContext context) {
    const border = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(12)),
      borderSide: BorderSide(color: sun, width: 2.5),
    );
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: context.text.bodyLarge!.copyWith(height: 1.3),
      decoration: InputDecoration(
        hintText: 'Ölkə, mövzu və ya proqram',
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        prefixIcon: Icon(Icons.search_rounded, color: context.look.muted),
        enabledBorder: border,
        focusedBorder: border,
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListenableBuilder(
              listenable: controller,
              builder: (context, _) => controller.text.isEmpty
                  ? const SizedBox.shrink()
                  : IconButton(
                      tooltip: 'Axtarışı sil',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        controller.clear();
                        onChanged('');
                      },
                    ),
            ),
            IconButton(
              tooltip: filterCount == 0 ? 'Filtrlər' : 'Filtrlər, $filterCount seçilib',
              onPressed: onFilters,
              icon: Badge(
                isLabelVisible: filterCount > 0,
                label: Text('$filterCount'),
                backgroundColor: context.colors.primary,
                textColor: context.colors.onPrimary,
                child: Icon(Icons.tune_rounded, color: context.colors.onSurface),
              ),
            ),
            const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }
}

/// The filters people use most, one tap away. The rest are in the sheet.
class _QuickFilters extends StatelessWidget {
  const _QuickFilters({required this.filters, required this.margin, required this.personal, required this.onChanged});
  final Filters filters;
  final double margin;

  /// Interests are chosen in the profile.
  final bool personal;
  final ValueChanged<Filters> onChanged;

  @override
  Widget build(BuildContext context) {
    final f = filters;
    Widget chip(String label, bool selected, Filters next) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(label: Text(label), selected: selected, onSelected: (_) => onChanged(next)),
    );
    // Chosen in the sheet: shown first, one tap removes it.
    Widget chosen(String label, Filters without) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InputChip(
        label: Text(label),
        selected: true,
        onPressed: () => onChanged(without),
        onDeleted: () => onChanged(without),
        deleteButtonTooltipMessage: 'Filtri sil',
      ),
    );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.fromLTRB(margin, 10, margin - 8, 6),
      child: Row(
        children: [
          if (f.country != null) chosen(f.country!, f.copyWith(country: () => null)),
          if (f.topic != null) chosen(topics[f.topic] ?? f.topic!, f.copyWith(topic: () => null)),
          if (f.program != null) chosen(f.program!, f.copyWith(program: () => null)),
          if (f.closed) chosen('Bağlananlar da', f.copyWith(closed: false)),
          if (personal) chip('Mənə uyğun', f.mine, f.copyWith(mine: !f.mine)),
          chip('7 gün içində bağlanır', f.soon, f.copyWith(soon: !f.soon)),
          chip('Xərclər tam qarşılanır', f.funded, f.copyWith(funded: !f.funded)),
          chip('Onlayn', f.online, f.copyWith(online: !f.online)),
          for (final MapEntry(key: id, value: name) in kinds.entries)
            // "Onlayn" as a kind would be a second chip with the same name.
            if (id != 'online' && id != 'other') chip(name, f.kind == id, f.copyWith(kind: () => f.kind == id ? null : id)),
        ],
      ),
    );
  }
}

/// Said when the last refresh failed and the list comes from the phone.
class _OldNote extends StatelessWidget {
  const _OldNote({required this.margin});
  final double margin;

  @override
  Widget build(BuildContext context) {
    final at = StoreScope.of(context).loadedAt;
    return Padding(
      padding: EdgeInsets.fromLTRB(margin, 6, margin, 8),
      child: IconLine(Icons.cloud_off_rounded, 'Yenilənmədi. Siyahı ${at == null ? 'köhnədir' : '${formatMoment(at)} üçündür'}.', color: context.look.soon),
    );
  }
}

class _DayGroup extends StatelessWidget {
  const _DayGroup({required this.day, required this.items});
  final DateTime day;
  final List<Opportunity> items;

  @override
  Widget build(BuildContext context) {
    final days = daysUntil(day, StoreScope.of(context).now);
    final color = context.look.deadline(days);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          // Wide enough for "sentyabr", also with large text.
          width: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.5).scale(64),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.5,
            child: Semantics(
              label: '${formatDate(day)}, ${daysLeft(days)}',
              excludeSemantics: true,
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${day.day}', style: context.text.headlineSmall!.copyWith(height: 1.1, color: days < 0 ? context.look.muted : null)),
                    Text(monthName(day), style: context.text.bodySmall),
                    const SizedBox(height: 4),
                    Text(
                      daysLeft(days),
                      style: context.text.labelSmall!.copyWith(color: color, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            children: [
              for (final (i, o) in items.indexed) ...[if (i > 0) const SizedBox(height: 10), OpportunityCard(o, key: ValueKey(o.id))],
            ],
          ),
        ),
      ],
    );
  }
}
