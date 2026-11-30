import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Immersive deep-navy glassmorphism background with subtle blue & violet
/// ambient radial lights. Cached in a [RepaintBoundary] for smooth scrolling.
class GlassBackground extends StatelessWidget {
  const GlassBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark
                      ? const [
                          Color(0xFF090D1A),
                          ShelfColors.darkBackground,
                          Color(0xFF10172D),
                        ]
                      : const [
                          Color(0xFFF6F8FE),
                          ShelfColors.lightBackground,
                          Color(0xFFECEFFA),
                        ],
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    top: -110,
                    left: -80,
                    child: _AmbientGlow(
                      size: 320,
                      color: ShelfColors.primaryBlue.withValues(
                        alpha: isDark ? .24 : .12,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 140,
                    right: -120,
                    child: _AmbientGlow(
                      size: 300,
                      color: ShelfColors.secondaryViolet.withValues(
                        alpha: isDark ? .20 : .10,
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: -120,
                    left: 40,
                    child: _AmbientGlow(
                      size: 280,
                      color: ShelfColors.accentCyan.withValues(
                        alpha: isDark ? .12 : .07,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _AmbientGlow extends StatelessWidget {
  const _AmbientGlow({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(
        colors: [color, color.withValues(alpha: 0)],
        stops: const [0.0, 0.72],
      ),
    ),
  );
}

/// Core frosted-glass container supporting real [BackdropFilter] blur,
/// translucent gradient surface, crisp border, and subtle ambient shadow.
class GlassContainer extends StatelessWidget {
  const GlassContainer({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.borderRadius = ShelfRadius.card,
    this.blur = 16,
    this.enableBlur = true,
    this.opacity,
    this.borderOpacity,
    this.glowColor,
    this.gradientColors,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final double blur;
  final bool enableBlur;
  final double? opacity;
  final double? borderOpacity;
  final Color? glowColor;
  final List<Color>? gradientColors;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(borderRadius);
    final fillOpacity = opacity ?? (isDark ? .10 : .78);
    final strokeOpacity = borderOpacity ?? (isDark ? .18 : .70);

    final decoration = BoxDecoration(
      borderRadius: radius,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors:
            gradientColors ??
            (isDark
                ? [
                    Colors.white.withValues(alpha: fillOpacity + .03),
                    Colors.white.withValues(alpha: (fillOpacity - .03).clamp(.04, .2)),
                  ]
                : [
                    Colors.white.withValues(alpha: .92),
                    Colors.white.withValues(alpha: .74),
                  ]),
      ),
      border: Border.all(
        color: isDark
            ? Colors.white.withValues(alpha: strokeOpacity)
            : Theme.of(context).colorScheme.outline.withValues(alpha: .65),
        width: 1,
      ),
      boxShadow: [
        BoxShadow(
          color: (glowColor ?? Colors.black).withValues(
            alpha: glowColor != null
                ? (isDark ? .18 : .10)
                : (isDark ? .28 : .06),
          ),
          blurRadius: glowColor != null ? 26 : 20,
          offset: const Offset(0, 10),
        ),
      ],
    );

    Widget surface = Container(
      padding: padding,
      decoration: decoration,
      child: child,
    );

    if (enableBlur && blur > 0) {
      surface = BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: surface,
      );
    }

    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: ClipRRect(borderRadius: radius, child: surface),
    );
  }
}

/// Interactive frosted-glass card with optional tap ripple and ambient glow.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding,
    this.borderRadius = ShelfRadius.card,
    this.enableBlur = false,
    this.blur = 14,
    this.glowColor,
    this.gradientColors,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;
  final double borderRadius;
  final bool enableBlur;
  final double blur;
  final Color? glowColor;
  final List<Color>? gradientColors;

  @override
  Widget build(BuildContext context) {
    final content = padding == null
        ? child
        : Padding(padding: padding!, child: child);

    return GlassContainer(
      borderRadius: borderRadius,
      enableBlur: enableBlur,
      blur: blur,
      glowColor: glowColor,
      gradientColors: gradientColors,
      child: Material(
        type: MaterialType.transparency,
        child: onTap == null
            ? content
            : InkWell(
                borderRadius: BorderRadius.circular(borderRadius),
                onTap: onTap,
                child: content,
              ),
      ),
    );
  }
}

/// Gradient-glow primary button or translucent glass action button.
class GlassButton extends StatelessWidget {
  const GlassButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.prominent = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disabled = onPressed == null || busy;
    final radius = BorderRadius.circular(ShelfRadius.control);

    return Opacity(
      opacity: disabled ? .55 : 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: prominent
              ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    ShelfColors.primaryBlue,
                    ShelfColors.secondaryViolet,
                  ],
                )
              : null,
          color: prominent
              ? null
              : (isDark
                    ? Colors.white.withValues(alpha: .10)
                    : Colors.white.withValues(alpha: .85)),
          border: Border.all(
            color: prominent
                ? Colors.white.withValues(alpha: .22)
                : (isDark
                      ? Colors.white.withValues(alpha: .18)
                      : Theme.of(context).colorScheme.outline),
          ),
          boxShadow: prominent
              ? [
                  BoxShadow(
                    color: ShelfColors.primaryBlue.withValues(alpha: .32),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: disabled ? null : onPressed,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 13,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (busy)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    else if (icon != null)
                      Icon(
                        icon,
                        size: 19,
                        color: prominent
                            ? Colors.white
                            : Theme.of(context).colorScheme.onSurface,
                      ),
                    if (busy || icon != null) const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        label,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: prominent
                              ? Colors.white
                              : Theme.of(context).colorScheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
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

/// Frosted glass AppBar using [BackdropFilter] over translucent navy glass.
class GlassAppBar extends StatelessWidget implements PreferredSizeWidget {
  const GlassAppBar({
    super.key,
    this.title,
    this.leading,
    this.actions,
    this.centerTitle = false,
  });

  final Widget? title;
  final Widget? leading;
  final List<Widget>? actions;
  final bool centerTitle;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: isDark
                ? ShelfColors.darkBackground.withValues(alpha: .62)
                : Colors.white.withValues(alpha: .72),
            border: Border(
              bottom: BorderSide(
                color: isDark
                    ? Colors.white.withValues(alpha: .10)
                    : Theme.of(context).colorScheme.outline.withValues(alpha: .45),
              ),
            ),
          ),
          child: AppBar(
            title: title,
            leading: leading,
            actions: actions,
            centerTitle: centerTitle,
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
          ),
        ),
      ),
    );
  }
}

/// Frosted glass bottom navigation bar with glowing active indicator.
class GlassBottomNavigation extends StatelessWidget {
  const GlassBottomNavigation({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<NavigationDestination> destinations;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isDark
                  ? [
                      ShelfColors.darkSurface.withValues(alpha: .78),
                      ShelfColors.darkBackground.withValues(alpha: .90),
                    ]
                  : [
                      Colors.white.withValues(alpha: .84),
                      Colors.white.withValues(alpha: .94),
                    ],
            ),
            border: Border(
              top: BorderSide(
                color: isDark
                    ? Colors.white.withValues(alpha: .16)
                    : Theme.of(context).colorScheme.outline.withValues(alpha: .55),
              ),
            ),
          ),
          child: NavigationBar(
            selectedIndex: selectedIndex,
            onDestinationSelected: onDestinationSelected,
            destinations: destinations,
          ),
        ),
      ),
    );
  }
}

/// Frosted glass text field wrapper preserving standard [TextField] behavior.
class GlassTextField extends StatelessWidget {
  const GlassTextField({
    super.key,
    required this.controller,
    this.hintText,
    this.prefixIcon,
    this.suffixIcon,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.textInputAction,
  });

  final TextEditingController controller;
  final String? hintText;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  final TextInputAction? textInputAction;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(ShelfRadius.control),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
      child: TextField(
        controller: controller,
        autofocus: autofocus,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        textInputAction: textInputAction,
        decoration: InputDecoration(
          hintText: hintText,
          prefixIcon: prefixIcon,
          suffixIcon: suffixIcon,
        ),
      ),
    ),
  );
}
