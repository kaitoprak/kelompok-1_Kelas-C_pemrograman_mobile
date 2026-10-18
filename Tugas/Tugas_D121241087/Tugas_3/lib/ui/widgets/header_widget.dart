import 'package:flutter/material.dart';

import 'glass_panel.dart';

class HeaderWidget extends StatelessWidget {
  const HeaderWidget({required this.countryCount, super.key});

  final int countryCount;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
      child: Semantics(
        header: true,
        label: 'World Explorer',
        child: GlassPanel(
          padding: const EdgeInsets.fromLTRB(22, 24, 18, 22),
          borderRadius: 30,
          color: const Color(0x243E9B9A),
          child: Stack(
            children: [
              Positioned(
                right: -24,
                top: 4,
                child: Icon(
                  Icons.public_rounded,
                  size: 142,
                  color: Colors.white.withValues(alpha: 0.09),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.explore_rounded,
                        color: Color(0xFF76E8D5),
                        size: 19,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'WORLD EXPLORER',
                        style:
                            Theme.of(context).textTheme.labelMedium?.copyWith(
                                  letterSpacing: 2.2,
                                  color: const Color(0xFFB8F4EA),
                                  fontWeight: FontWeight.w700,
                                ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 17),
                  Text(
                    'Dunia dalam\ngenggamanmu.',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          height: 1.08,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.8,
                        ),
                  ),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 350),
                    child: Text(
                      'Jelajahi negara, ibu kota, dan fakta geografis dari seluruh penjuru dunia.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.72),
                            height: 1.5,
                          ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.16),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.public,
                            size: 15,
                            color: Color(0xFF76E8D5),
                          ),
                          const SizedBox(width: 7),
                          Text(
                            countryCount == 0
                                ? 'Menyiapkan atlas dunia'
                                : '$countryCount negara · data langsung',
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(
                                  color: Colors.white.withValues(alpha: 0.9),
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
