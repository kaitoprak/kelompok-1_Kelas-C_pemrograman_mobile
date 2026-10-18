import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/country_model.dart';

class StatisticsWidget extends StatelessWidget {
  const StatisticsWidget({required this.countries, super.key});

  final List<CountryModel> countries;

  @override
  Widget build(BuildContext context) {
    final countriesWithPopulation =
        countries.where((country) => country.population != null).length;
    final totalPopulation = countries.fold<int>(
      0,
      (total, country) => total + (country.population ?? 0),
    );
    final regions = countries.map((country) => country.region).toSet().length;
    final populationLabel = NumberFormat.compact(locale: 'id').format(
      totalPopulation,
    );
    final missingPopulation = countries.length - countriesWithPopulation;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 26),
      child: Semantics(
        label: 'Statistik dunia',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sekilas dunia',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 13),
            Row(
              children: [
                Expanded(
                  child: _StatisticTile(
                    icon: Icons.flag_rounded,
                    label: 'NEGARA',
                    value: NumberFormat.decimalPattern('id').format(
                      countries.length,
                    ),
                    accent: const Color(0xFF62DCC7),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatisticTile(
                    icon: Icons.groups_rounded,
                    label: 'POPULASI',
                    value: populationLabel,
                    accent: const Color(0xFF91B7FF),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _StatisticTile(
                    icon: Icons.language_rounded,
                    label: 'WILAYAH',
                    value: '$regions',
                    accent: const Color(0xFFFFC77D),
                  ),
                ),
              ],
            ),
            if (missingPopulation > 0) ...[
              const SizedBox(height: 10),
              Text(
                'Populasi dijumlahkan dari $countriesWithPopulation negara berdata. '
                '$missingPopulation negara belum memiliki data populasi.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.55),
                      height: 1.4,
                    ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatisticTile extends StatelessWidget {
  const _StatisticTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.055),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.09)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: accent),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.55),
                  letterSpacing: 0.8,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}
