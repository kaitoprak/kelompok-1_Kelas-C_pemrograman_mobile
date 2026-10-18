import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/country_model.dart';
import 'glass_panel.dart';

class CountryDetailSheet extends StatelessWidget {
  const CountryDetailSheet({required this.country, super.key});

  final CountryModel country;

  @override
  Widget build(BuildContext context) {
    final numberFormat = NumberFormat.decimalPattern('id');

    return SafeArea(
      child: Semantics(
        namesRoute: true,
        label: 'Detail ${country.name}',
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Spacer(),
                  Semantics(
                    button: true,
                    label: 'Tutup detail negara',
                    child: IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.close_rounded),
                      tooltip: 'Tutup',
                    ),
                  ),
                ],
              ),
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: CachedNetworkImage(
                  imageUrl: country.flagUrl,
                  height: 170,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorWidget: (context, url, error) => Container(
                    height: 170,
                    color: Colors.white.withValues(alpha: 0.06),
                    alignment: Alignment.center,
                    child: const Icon(Icons.flag_rounded, size: 40),
                  ),
                ),
              ),
              const SizedBox(height: 19),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      country.name,
                      style:
                          Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                    ),
                  ),
                  _CodeBadge(code: country.code),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                country.region,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: const Color(0xFF81E4D2),
                    ),
              ),
              const SizedBox(height: 20),
              GlassPanel(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                borderRadius: 22,
                color: const Color(0x1BFFFFFF),
                child: Column(
                  children: [
                    _DetailRow(
                      icon: Icons.location_city_rounded,
                      label: 'Ibu kota',
                      value: country.capital ?? 'Tidak tersedia',
                    ),
                    _DetailRow(
                      icon: Icons.groups_rounded,
                      label: 'Populasi',
                      value: country.population == null
                          ? 'Tidak tersedia'
                          : '${numberFormat.format(country.population)} jiwa'
                              '${country.populationYear == null ? '' : ' (${country.populationYear})'}',
                    ),
                    _DetailRow(
                      icon: Icons.square_foot_rounded,
                      label: 'Luas wilayah',
                      value: country.area == null
                          ? 'Tidak tersedia'
                          : '${numberFormat.format(country.area!.round())} km²'
                              '${country.areaYear == null ? '' : ' (${country.areaYear})'}',
                    ),
                    _DetailRow(
                      icon: Icons.public_rounded,
                      label: 'Kode negara',
                      value: country.code,
                      isLast: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Populasi dan luas wilayah mengikuti tahun data terbaru yang tersedia dari World Bank.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.55),
                      height: 1.45,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CodeBadge extends StatelessWidget {
  const _CodeBadge({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0x2675DCCB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x5575DCCB)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        child: Text(
          code,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: const Color(0xFF9AF0E2),
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
              ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.isLast = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        border: isLast
            ? null
            : Border(
                bottom: BorderSide(color: Colors.white.withValues(alpha: 0.09)),
              ),
      ),
      child: Row(
        children: [
          Icon(icon, size: 19, color: const Color(0xFF81E4D2)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.65),
                  ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
