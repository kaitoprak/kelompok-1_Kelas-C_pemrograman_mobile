import 'package:flutter/material.dart';

import '../../models/country_model.dart';
import 'country_card.dart';

class CountryList extends StatelessWidget {
  const CountryList({
    required this.countries,
    required this.allCountriesCount,
    required this.regions,
    required this.selectedRegion,
    required this.searchController,
    required this.onSearchChanged,
    required this.onRegionChanged,
    required this.onCountryTap,
    this.animateEntrance = false,
    super.key,
  });

  final List<CountryModel> countries;
  final int allCountriesCount;
  final List<String> regions;
  final String selectedRegion;
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String> onRegionChanged;
  final ValueChanged<CountryModel> onCountryTap;
  final bool animateEntrance;

  @override
  Widget build(BuildContext context) {
    final filterOptions = ['Semua wilayah', ...regions];

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Temukan negara',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 13),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final stacked = constraints.maxWidth < 520;
                    final searchField = Semantics(
                      textField: true,
                      label: 'Cari negara',
                      child: TextField(
                        controller: searchController,
                        onChanged: onSearchChanged,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Cari nama, ibu kota, atau kode…',
                          prefixIcon: const Icon(Icons.search_rounded),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.07),
                          contentPadding:
                              const EdgeInsets.symmetric(vertical: 14),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(17),
                            borderSide: BorderSide(
                              color: Colors.white.withValues(alpha: 0.09),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(17),
                            borderSide: BorderSide(
                              color: Colors.white.withValues(alpha: 0.09),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(17),
                            borderSide: const BorderSide(
                              color: Color(0xFF63DCC8),
                            ),
                          ),
                        ),
                      ),
                    );
                    final regionSelector = _RegionSelector(
                      regions: filterOptions,
                      selectedRegion: selectedRegion,
                      onChanged: onRegionChanged,
                      expanded: stacked,
                    );

                    if (stacked) {
                      return Column(
                        children: [
                          searchField,
                          const SizedBox(height: 10),
                          regionSelector,
                        ],
                      );
                    }

                    return Row(
                      children: [
                        Expanded(child: searchField),
                        const SizedBox(width: 10),
                        SizedBox(width: 190, child: regionSelector),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      '${countries.length} negara',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: const Color(0xFF8EE9D9),
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    Text(
                      ' dari $allCountriesCount',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: Colors.white.withValues(alpha: 0.5),
                          ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (countries.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 60),
              child: _EmptyResults(
                hasSearch: searchController.text.trim().isNotEmpty,
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
            sliver: SliverLayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.crossAxisExtent >= 900
                    ? 4
                    : constraints.crossAxisExtent >= 620
                        ? 3
                        : 2;
                return SliverGrid.builder(
                  itemCount: countries.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: columns == 2 ? 0.88 : 0.96,
                  ),
                  itemBuilder: (context, index) {
                    final country = countries[index];
                    final card = CountryCard(
                      country: country,
                      onTap: () => onCountryTap(country),
                    );
                    if (!animateEntrance || index >= 8) {
                      return card;
                    }
                    return _EntranceFade(
                      delay: Duration(milliseconds: 40 * index),
                      child: card,
                    );
                  },
                );
              },
            ),
          ),
      ],
    );
  }
}

class _EntranceFade extends StatefulWidget {
  const _EntranceFade({
    required this.child,
    required this.delay,
  });

  final Widget child;
  final Duration delay;

  @override
  State<_EntranceFade> createState() => _EntranceFadeState();
}

class _EntranceFadeState extends State<_EntranceFade>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  );
  late final Animation<Offset> _offset = Tween<Offset>(
    begin: const Offset(0, 0.06),
    end: Offset.zero,
  ).animate(
    CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
  );

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(widget.delay, () {
      if (mounted) {
        _controller.forward();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Slide only — keep full opacity so cards stay findable and tappable.
    return SlideTransition(
      position: _offset,
      child: widget.child,
    );
  }
}

class _RegionSelector extends StatelessWidget {
  const _RegionSelector({
    required this.regions,
    required this.selectedRegion,
    required this.onChanged,
    required this.expanded,
  });

  final List<String> regions;
  final String selectedRegion;
  final ValueChanged<String> onChanged;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Filter wilayah',
      value: selectedRegion,
      child: Container(
        height: 54,
        width: expanded ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: Colors.white.withValues(alpha: 0.09)),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: selectedRegion,
            isExpanded: true,
            borderRadius: BorderRadius.circular(16),
            dropdownColor: const Color(0xFF18263A),
            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 19),
            style: Theme.of(context).textTheme.labelMedium,
            items: regions
                .map(
                  (region) => DropdownMenuItem<String>(
                    value: region,
                    child: Text(
                      region == 'Semua wilayah' ? 'Wilayah' : region,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) {
                onChanged(value);
              }
            },
          ),
        ),
      ),
    );
  }
}

class _EmptyResults extends StatelessWidget {
  const _EmptyResults({required this.hasSearch});

  final bool hasSearch;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Column(
        children: [
          Icon(
            hasSearch ? Icons.travel_explore_rounded : Icons.filter_list_off,
            size: 42,
            color: const Color(0xFF78DCCB),
          ),
          const SizedBox(height: 12),
          Text(
            hasSearch
                ? 'Negara tidak ditemukan'
                : 'Belum ada negara di wilayah ini',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 5),
          Text(
            hasSearch
                ? 'Coba kata kunci lain atau ubah filter wilayah.'
                : 'Pilih wilayah lain untuk melihat negara.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.58),
                ),
          ),
        ],
      ),
    );
  }
}
