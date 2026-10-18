import 'package:flutter/material.dart';

import '../../models/country_model.dart';
import '../../services/country_local_cache.dart';
import '../../services/country_service.dart';
import '../widgets/country_detail_sheet.dart';
import '../widgets/country_list.dart';
import '../widgets/header_widget.dart';
import '../widgets/loading_widget.dart';
import '../widgets/statistics_widget.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.countryService,
    this.countryCache,
  });

  final CountryService? countryService;
  final CountryLocalCache? countryCache;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final CountryService _countryService = widget.countryService ??
      CountryService(cache: widget.countryCache ?? CountryLocalCache());
  final TextEditingController _searchController = TextEditingController();

  List<CountryModel> _countries = const [];
  bool _isLoading = true;
  bool _fromCache = false;
  bool _animateEntrance = false;
  bool _allowEntranceAnimation = true;
  String? _errorMessage;
  String _searchQuery = '';
  String _selectedRegion = 'Semua wilayah';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadCountries());
  }

  @override
  void dispose() {
    _searchController.dispose();
    if (widget.countryService == null) {
      _countryService.close();
    }
    super.dispose();
  }

  Future<void> _loadCountries({bool isRefresh = false}) async {
    if (!isRefresh) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final result = await _countryService.fetchCountries();
      if (!mounted) {
        return;
      }
      final shouldAnimate =
          _allowEntranceAnimation && !isRefresh && !result.fromCache;
      setState(() {
        _countries = result.countries;
        _fromCache = result.fromCache;
        _isLoading = false;
        _errorMessage = null;
        _animateEntrance = shouldAnimate;
        if (!_regions.contains(_selectedRegion) &&
            _selectedRegion != 'Semua wilayah') {
          _selectedRegion = 'Semua wilayah';
        }
      });
      if (shouldAnimate) {
        _allowEntranceAnimation = false;
      }
    } on Exception catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = error.toString();
        _isLoading = false;
        if (!isRefresh) {
          _fromCache = false;
        }
      });
    }
  }

  List<String> get _regions {
    final regions = _countries.map((country) => country.region).toSet().toList()
      ..sort();
    return regions;
  }

  List<CountryModel> get _visibleCountries {
    final query = _searchQuery.trim().toLowerCase();
    return _countries.where((country) {
      final matchesQuery = query.isEmpty ||
          country.name.toLowerCase().contains(query) ||
          country.code.toLowerCase().contains(query) ||
          (country.capital?.toLowerCase().contains(query) ?? false);
      final matchesRegion = _selectedRegion == 'Semua wilayah' ||
          country.region == _selectedRegion;
      return matchesQuery && matchesRegion;
    }).toList();
  }

  void _showCountryDetails(CountryModel country) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF111C2D),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => CountryDetailSheet(country: country),
    );
  }

  @override
  Widget build(BuildContext context) {
    final countries = _visibleCountries;

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF101D31),
              Color(0xFF0A1220),
              Color(0xFF101B2A),
            ],
            stops: [0, 0.53, 1],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: RefreshIndicator(
                color: const Color(0xFF63DCC8),
                backgroundColor: const Color(0xFF18263A),
                onRefresh: () => _loadCountries(isRefresh: true),
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: HeaderWidget(countryCount: _countries.length),
                    ),
                    if (_fromCache && !_isLoading && _errorMessage == null)
                      const SliverToBoxAdapter(
                        child: _OfflineBanner(),
                      ),
                    if (_isLoading)
                      const SliverToBoxAdapter(
                        child: SizedBox(height: 310, child: LoadingWidget()),
                      )
                    else if (_errorMessage != null)
                      SliverToBoxAdapter(
                        child: _ErrorState(
                          message: _errorMessage!,
                          onRetry: _loadCountries,
                        ),
                      )
                    else ...[
                      SliverToBoxAdapter(
                        child: StatisticsWidget(countries: _countries),
                      ),
                      CountryList(
                        countries: countries,
                        allCountriesCount: _countries.length,
                        regions: _regions,
                        selectedRegion: _selectedRegion,
                        searchController: _searchController,
                        animateEntrance: _animateEntrance,
                        onSearchChanged: (value) {
                          setState(() {
                            _searchQuery = value;
                            _animateEntrance = false;
                          });
                        },
                        onRegionChanged: (value) {
                          setState(() {
                            _selectedRegion = value;
                            _animateEntrance = false;
                          });
                        },
                        onCountryTap: _showCountryDetails,
                      ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                          child: Text(
                            'Sumber data: World Bank Open Data · Bendera: FlagCDN',
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: Colors.white.withValues(alpha: 0.38),
                                ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      child: Semantics(
        liveRegion: true,
        label: 'Menampilkan data tersimpan karena offline',
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0x33FFC77D),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0x66FFC77D)),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.cloud_off_outlined,
                size: 18,
                color: Color(0xFFFFD9A8),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Menampilkan data tersimpan. Tarik ke bawah untuk menyegarkan.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.86),
                        height: 1.35,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 56),
      child: Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0x1FFF7676),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0x55FF9292)),
          ),
          child: Column(
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 38,
                color: Color(0xFFFFA5A5),
              ),
              const SizedBox(height: 13),
              Text(
                'Data belum bisa dimuat',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 7),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.72),
                      height: 1.45,
                    ),
              ),
              const SizedBox(height: 19),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba Lagi'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF63DCC8),
                  foregroundColor: const Color(0xFF0B1B26),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
