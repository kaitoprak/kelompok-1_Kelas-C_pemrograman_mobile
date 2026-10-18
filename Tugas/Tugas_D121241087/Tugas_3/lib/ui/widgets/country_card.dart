import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/country_model.dart';
import 'glass_panel.dart';

class CountryCard extends StatelessWidget {
  const CountryCard({
    required this.country,
    required this.onTap,
    super.key,
  });

  final CountryModel country;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Detail ${country.name}',
      hint: 'Ketuk untuk melihat detail negara',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: GlassPanel(
            padding: EdgeInsets.zero,
            borderRadius: 22,
            enableBlur: false,
            color: const Color(0x171C2A3D),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(22)),
                  child: CachedNetworkImage(
                    imageUrl: country.flagUrl,
                    height: 104,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Container(
                      color: Colors.white.withValues(alpha: 0.06),
                      alignment: Alignment.center,
                      child: const Icon(Icons.flag_rounded, size: 24),
                    ),
                    errorWidget: (context, url, error) => Container(
                      color: Colors.white.withValues(alpha: 0.06),
                      alignment: Alignment.center,
                      child: const Icon(Icons.broken_image_outlined, size: 24),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(13, 11, 12, 11),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                country.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              country.code,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: const Color(0xFF75DCCB),
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.8,
                                  ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        _CardInfo(
                          icon: Icons.location_city_rounded,
                          value: country.capital ?? 'Ibu kota tidak tersedia',
                        ),
                        const SizedBox(height: 5),
                        _CardInfo(
                          icon: Icons.groups_rounded,
                          value: country.population == null
                              ? 'Populasi tidak tersedia'
                              : '${NumberFormat.compact(locale: 'id').format(country.population)} jiwa',
                        ),
                        const Spacer(),
                        Text(
                          country.region,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.55),
                                  ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CardInfo extends StatelessWidget {
  const _CardInfo({required this.icon, required this.value});

  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: Colors.white.withValues(alpha: 0.55)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.76),
                ),
          ),
        ),
      ],
    );
  }
}
