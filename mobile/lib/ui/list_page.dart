import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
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

/// All openings, one card for each day something closes on.
class ListPage extends StatefulWidget {
  const ListPage({super.key});

  @override
  State<ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<ListPage> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  final _focus = FocusNode();
  _Order _order = _Order.deadline;
  late final Store _store = StoreScope.read(context);
  Filters get _filters => _store.filters;

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    _focus.dispose();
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

    if (store.startSearch) {
      store.startSearch = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    }

    final canMatch = profile?.interests.isNotEmpty ?? false;
    final order = _filters.mine ? _Order.match : (_order == _Order.match && !canMatch ? _Order.deadline : _order);
    final groups = switch (order) {
      _Order.deadline => _byDay(found, store.now),
      _Order.newest => [
        (day: null, items: [...found]..sort((a, b) => b.createdAt.compareTo(a.createdAt))),
      ],
      // Best match first.
      _Order.match => [(day: null, items: sortByMatch(found, store.matches))],
    };

    final list = RefreshIndicator(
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
                  focus: _focus,
                  filterCount: _filters.count,
                  onChanged: (text) => _set(_filters.copyWith(query: text)),
                  onFilters: _openFilters,
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: _QuickFilters(filters: _filters, margin: margin, personal: canMatch, onChanged: _set),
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
              padding: EdgeInsets.fromLTRB(margin, 2, margin - 8, 0),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(_filtered ? '${found.length} nəticə' : '${found.length} açıq fürsət', style: context.text.bodySmall),
                      ),
                    ),
                    if (_filtered && store.signedIn && !store.searches.any((s) => s.params == _filters.toParams()))
                      Flexible(
                        child: TextButton(onPressed: _saveSearch, child: const Text('Axtarışı saxla')),
                      ),
                    if (!_filters.mine)
                      PopupMenuButton<_Order>(
                        tooltip: 'Sırala: ${order.label}',
                        icon: Icon(Icons.swap_vert_rounded, color: context.colors.primary),
                        initialValue: order,
                        onSelected: (o) => setState(() => _order = o),
                        itemBuilder: (_) => [
                          for (final o in _Order.values)
                            if (o != _Order.match || canMatch) PopupMenuItem(value: o, child: Text(o.label)),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            for (final (:day, :items) in groups)
              if (day == null && order != _Order.deadline)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(margin, 0, margin, 12),
                  sliver: SliverList.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, i) => _SwipeToSave(
                      items[i],
                      key: ValueKey(items[i].id),
                      child: OpportunityCard(items[i], showFit: order == _Order.match),
                    ),
                  ),
                )
              else
                SliverMainAxisGroup(
                  slivers: [
                    PinnedHeaderSliver(child: _DayHeader(day, margin: margin)),
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(margin, 0, margin, 16),
                      sliver: SliverToBoxAdapter(
                        child: OpeningGroup(
                          items,
                          showDeadline: day == null,
                          wrap: (o, row) => _SwipeToSave(o, child: row),
                        ),
                      ),
                    ),
                  ],
                ),
            // Room for the map button.
            const SliverToBoxAdapter(child: SizedBox(height: 72)),
          ],
        ],
      ),
    );
    return Stack(
      children: [
        list,
        Positioned(
          left: 0,
          right: 0,
          bottom: 14,
          child: Center(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(shape: const StadiumBorder(), elevation: 4, padding: const EdgeInsets.symmetric(horizontal: 22)),
              onPressed: () => openPage<void>(context, const MapPage()),
              icon: const Icon(Icons.map_rounded, size: 20),
              label: const Text('Xəritə'),
            ),
          ),
        ),
      ],
    );
  }

  /// The closed ones come last, together, without a day.
  static List<({DateTime? day, List<Opportunity> items})> _byDay(List<Opportunity> found, DateTime now) {
    final groups = <DateTime?, List<Opportunity>>{};
    for (final o in found) {
      groups.putIfAbsent(daysUntil(o.deadline, now) < 0 ? null : o.deadline, () => []).add(o);
    }
    return [for (final MapEntry(key: day, value: items) in groups.entries) (day: day, items: items)];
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
  const _SearchField({required this.controller, required this.focus, required this.filterCount, required this.onChanged, required this.onFilters});
  final TextEditingController controller;
  final FocusNode focus;
  final int filterCount;
  final ValueChanged<String> onChanged;
  final VoidCallback onFilters;

  @override
  Widget build(BuildContext context) {
    const border = OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14)), borderSide: BorderSide.none);
    return TextField(
      controller: controller,
      focusNode: focus,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: context.text.bodyLarge!.copyWith(height: 1.3),
      decoration: InputDecoration(
        hintText: 'Ölkə, mövzu və ya proqram',
        hintStyle: context.text.bodyLarge!.copyWith(height: 1.3, color: context.look.muted),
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

/// The filters people use most, one tap away, with how many openings each would leave. The rest are in the sheet.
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
    final store = StoreScope.of(context);
    int count(Filters next) => next.apply(store.opportunities, store.now, interests: store.profile?.interests ?? const []).length;
    Widget chip(String label, bool selected, Filters next, {IconData? icon, Color? color}) {
      final left = selected ? 0 : count(next);
      // A filter that finds nothing isn't offered.
      if (!selected && left == 0) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: FilterChip(
          avatar: icon == null ? null : Icon(icon, size: 18, color: color),
          label: Text(selected ? label : '$label  $left'),
          selected: selected,
          onSelected: (_) {
            HapticFeedback.selectionClick();
            onChanged(next);
          },
        ),
      );
    }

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
      padding: EdgeInsets.fromLTRB(margin, 10, margin - 8, 2),
      child: Row(
        children: [
          if (f.country != null && f.country != Opportunity.home) chosen(f.country!, f.copyWith(country: () => null)),
          if (f.topic != null) chosen(topics[f.topic] ?? f.topic!, f.copyWith(topic: () => null)),
          if (f.program != null) chosen(f.program!, f.copyWith(program: () => null)),
          if (f.closed) chosen('Bağlananlar da', f.copyWith(closed: false)),
          if (personal) chip('Mənə uyğun', f.mine, f.copyWith(mine: !f.mine)),
          chip('Bu həftə bağlanır', f.soon, f.copyWith(soon: !f.soon)),
          chip('Xərclər qarşılanır', f.funded, f.copyWith(funded: !f.funded)),
          chip('Azərbaycanda', f.country == Opportunity.home, f.copyWith(country: () => f.country == Opportunity.home ? null : Opportunity.home)),
          chip('Onlayn', f.online, f.copyWith(online: !f.online)),
          for (final MapEntry(key: id, value: name) in kinds.entries)
            // "Onlayn" as a kind would be a second chip with the same name.
            if (id != 'online' && id != 'other')
              chip(
                name,
                f.kind == id,
                f.copyWith(kind: () => f.kind == id ? null : id),
                icon: kindLook(context, id).$2,
                color: kindLook(context, id).$1,
              ),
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

enum _Order {
  deadline('Son tarixə görə'),
  newest('Əvvəl yenilər'),
  match('Mənə uyğunluğa görə');

  const _Order(this.label);
  final String label;
}

/// "26 dekabr, şənbə" and how long is left. Stays on top while its openings are read.
class _DayHeader extends StatelessWidget {
  const _DayHeader(this.day, {required this.margin});

  /// Null above the closed ones.
  final DateTime? day;
  final double margin;

  @override
  Widget build(BuildContext context) {
    final day = this.day;
    return ColoredBox(
      color: context.look.page,
      child: Padding(
        padding: EdgeInsets.fromLTRB(margin, 6, margin, 8),
        child: Semantics(
          header: true,
          child: day == null || day.year >= 2090
              ? Text(day == null ? 'Bağlananlar' : 'Daimi qəbul: istənilən vaxt müraciət et', style: context.text.titleMedium)
              : Row(
                  children: [
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          text: '${day.day} ${monthName(day)}',
                          children: [TextSpan(text: '  ${weekday(day)}', style: context.text.bodySmall)],
                        ),
                        style: context.text.titleMedium,
                      ),
                    ),
                    const SizedBox(width: 8),
                    DeadlineTag(day, daysUntil(day, StoreScope.of(context).now), short: true),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Something about an opening that saves it when pulled to the right; its button does the same.
class _SwipeToSave extends StatelessWidget {
  const _SwipeToSave(this.item, {super.key, required this.child});
  final Opportunity item;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final saved = StoreScope.of(context).saved.containsKey(item.id);
    final color = saved ? context.look.muted : context.colors.primary;
    return Dismissible(
      key: ValueKey('swipe ${item.id}'),
      direction: DismissDirection.startToEnd,
      dismissThresholds: const {DismissDirection.startToEnd: 0.25},
      // The card always comes back; only the list changes.
      confirmDismiss: (_) async {
        unawaited(HapticFeedback.mediumImpact());
        unawaited(saved ? removeFromList(context, item.id) : saveToList(context, item.id));
        return false;
      },
      background: ColoredBox(
        color: color,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.only(left: 20),
            child: Icon(saved ? Icons.bookmark_remove_rounded : Icons.bookmark_add_rounded, color: context.look.card, size: 28),
          ),
        ),
      ),
      child: ColoredBox(color: context.look.card, child: child),
    );
  }
}
