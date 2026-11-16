import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../constants.dart';
import '../theme/app_theme.dart';

/// Small section heading used above groups of content.
class SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const SectionHeader(this.title, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        children: [
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
          ?trailing,
        ],
      ),
    );
  }
}

/// Circular avatar with network image, initial fallback and optional online dot.
class AppAvatar extends StatelessWidget {
  final String name;
  final String? url;
  final double size;
  final bool? online;

  const AppAvatar({super.key, required this.name, this.url, this.size = 48, this.online});

  @override
  Widget build(BuildContext context) {
    final initial = Container(
      color: AppConstants.primarySoft,
      alignment: Alignment.center,
      child: Text(
        name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : '?',
        style: TextStyle(fontSize: size * 0.38, fontWeight: FontWeight.w600, color: AppConstants.primaryLight),
      ),
    );
    final dot = size * 0.26;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ClipOval(
            child: SizedBox.expand(
              child: url != null && url!.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: url!,
                      fit: BoxFit.cover,
                      placeholder: (_, _) => Container(color: AppConstants.divider),
                      errorWidget: (_, _, _) => initial,
                    )
                  : initial,
            ),
          ),
          if (online == true)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: dot,
                height: dot,
                decoration: BoxDecoration(
                  color: AppConstants.callOnline,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppConstants.surface, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Centered icon + message for empty or error states.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: AppConstants.textMuted),
            const SizedBox(height: AppSpacing.lg),
            Text(title, style: textTheme.titleMedium, textAlign: TextAlign.center),
            if (message != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(color: AppConstants.textSecondary),
              ),
            ],
            if (action != null) ...[const SizedBox(height: AppSpacing.lg), action!],
          ],
        ),
      ),
    );
  }
}

/// Small rounded label, e.g. "Popular" or a status.
class Tag extends StatelessWidget {
  final String text;
  final Color color;
  const Tag(this.text, {super.key, this.color = AppConstants.primary});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: AppRadius.smAll,
      ),
      child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
    );
  }
}

/// AppBar leading button that opens the shell drawer when one is provided.
Widget? drawerButton(VoidCallback? onOpenDrawer) => onOpenDrawer == null
    ? null
    : IconButton(icon: const Icon(Icons.menu_rounded), tooltip: 'Menu', onPressed: onOpenDrawer);
