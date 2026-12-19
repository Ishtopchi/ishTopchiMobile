import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../config/theme/app_theme.dart';
import '../../config/theme/app_colors.dart';
import 'glass_tab_bar.dart';

enum PremiumButtonKind {
  primary,
  phone,
  chat,
  secondary,
  save,
  filter,
  report,
  status,
  floating,
}

/// Shared presentation pieces. Data fetching and navigation remain in screens.
class PremiumButton extends StatefulWidget {
  const PremiumButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.secondary = false,
    this.expand = true,
    this.kind = PremiumButtonKind.primary,
    this.loading = false,
    this.iconOnly = false,
    this.selected = false,
    this.statusColor,
    this.tooltip,
    this.singleLine = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool secondary;
  final bool expand;
  final PremiumButtonKind kind;
  final bool loading;
  final bool iconOnly;
  final bool selected;
  final Color? statusColor;
  final String? tooltip;
  final bool singleLine;

  @override
  State<PremiumButton> createState() => _PremiumButtonState();
}

class _PremiumButtonState extends State<PremiumButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final kind = widget.secondary ? PremiumButtonKind.secondary : widget.kind;
    final enabled = widget.onPressed != null && !widget.loading;
    final accent = switch (kind) {
      PremiumButtonKind.phone =>
        Color.lerp(AppColors.success, Colors.black, .18)!,
      PremiumButtonKind.chat => AppColors.accentBlue,
      PremiumButtonKind.report => AppColors.error,
      PremiumButtonKind.status => widget.statusColor ?? AppColors.accentBlue,
      _ => colors.primary,
    };
    final outlined = const {
      PremiumButtonKind.secondary,
      PremiumButtonKind.save,
      PremiumButtonKind.filter,
    }.contains(kind);
    final soft =
        kind == PremiumButtonKind.report ||
        (kind == PremiumButtonKind.status && !widget.selected) ||
        (kind == PremiumButtonKind.save && widget.selected);
    final filledSelection = kind == PremiumButtonKind.filter && widget.selected;
    final background =
        soft
            ? accent.withValues(alpha: .10)
            : outlined
            ? (filledSelection ? accent : colors.surface)
            : accent;
    final foreground =
        soft || (outlined && !filledSelection) ? accent : Colors.white;
    final radius = BorderRadius.circular(widget.iconOnly ? 14 : 15);
    final icon =
        widget.icon ??
        switch (kind) {
          PremiumButtonKind.phone => LucideIcons.phone,
          PremiumButtonKind.chat => LucideIcons.messageCircle,
          PremiumButtonKind.save => LucideIcons.bookmark,
          PremiumButtonKind.filter => LucideIcons.slidersHorizontal,
          PremiumButtonKind.report => LucideIcons.flag,
          PremiumButtonKind.floating => LucideIcons.plus,
          _ => null,
        };
    final child =
        widget.loading
            ? SizedBox.square(
              dimension: 19,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation(foreground),
              ),
            )
            : Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) Icon(icon, size: 19),
                if (icon != null && !widget.iconOnly) const SizedBox(width: 8),
                if (!widget.iconOnly)
                  Flexible(
                    child:
                        widget.singleLine
                            ? FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                widget.label,
                                maxLines: 1,
                                softWrap: false,
                              ),
                            )
                            : Text(
                              widget.label,
                              maxLines: 2,
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                            ),
                  ),
              ],
            );
    final button = AnimatedScale(
      scale: _pressed && enabled ? .97 : 1,
      duration: const Duration(milliseconds: 120),
      child: Opacity(
        opacity: widget.onPressed == null && !widget.loading ? .48 : 1,
        child: Material(
          color: background,
          elevation:
              kind == PremiumButtonKind.primary ||
                      kind == PremiumButtonKind.floating
                  ? 2
                  : 0,
          shadowColor: accent.withValues(alpha: .18),
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: enabled ? widget.onPressed : null,
            onHighlightChanged: (value) {
              if (mounted) setState(() => _pressed = value);
            },
            child: Container(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              padding: EdgeInsets.symmetric(
                horizontal: widget.iconOnly ? 12 : 17,
                vertical: 11,
              ),
              decoration: BoxDecoration(
                borderRadius: radius,
                border:
                    outlined && !filledSelection
                        ? Border.all(color: accent.withValues(alpha: .55))
                        : null,
              ),
              alignment: Alignment.center,
              child: DefaultTextStyle(
                style: Theme.of(context).textTheme.labelLarge!.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w700,
                ),
                child: IconTheme(
                  data: IconThemeData(color: foreground),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final named =
        widget.iconOnly
            ? Tooltip(message: widget.tooltip ?? widget.label, child: button)
            : button;
    return widget.expand && !widget.iconOnly
        ? SizedBox(width: double.infinity, child: named)
        : named;
  }
}

class PremiumField extends StatelessWidget {
  const PremiumField({
    super.key,
    this.controller,
    this.label,
    this.hint,
    this.prefixIcon,
    this.onChanged,
    this.keyboardType,
    this.maxLines = 1,
  });
  final TextEditingController? controller;
  final String? label;
  final String? hint;
  final IconData? prefixIcon;
  final ValueChanged<String>? onChanged;
  final TextInputType? keyboardType;
  final int maxLines;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    onChanged: onChanged,
    keyboardType: keyboardType,
    maxLines: maxLines,
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: prefixIcon == null ? null : Icon(prefixIcon),
    ),
  );
}

class PremiumSearchField extends StatelessWidget {
  const PremiumSearchField({
    super.key,
    this.controller,
    this.onChanged,
    this.hint = 'Qidirish...',
    this.onFilter,
  });
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final String hint;
  final VoidCallback? onFilter;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    onChanged: onChanged,
    textInputAction: TextInputAction.search,
    decoration: InputDecoration(
      hintText: hint,
      prefixIcon: const Icon(LucideIcons.search),
      suffixIcon:
          onFilter == null
              ? null
              : IconButton(
                tooltip: 'Filtrlash',
                onPressed: onFilter,
                icon: const Icon(LucideIcons.slidersHorizontal),
              ),
    ),
  );
}

class PremiumCard extends StatelessWidget {
  const PremiumCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
  });
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
      child: Padding(padding: padding, child: child),
    ),
  );
}

class PremiumJobCard extends StatelessWidget {
  const PremiumJobCard({
    super.key,
    required this.title,
    required this.location,
    this.salary,
    this.image,
    this.subtitle,
    this.onTap,
  });
  final String title;
  final String location;
  final String? salary;
  final String? subtitle;
  final Widget? image;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return PremiumCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (image != null) ...[
            SizedBox(
              width: 72,
              height: 72,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: image,
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleMedium,
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall,
                  ),
                const SizedBox(height: 8),
                if (salary != null)
                  Text(
                    salary!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleSmall,
                  ),
                Text(
                  location,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class PremiumServiceCard extends StatelessWidget {
  const PremiumServiceCard({
    super.key,
    required this.title,
    required this.provider,
    this.location,
    this.image,
    this.rating,
    this.onTap,
  });
  final String title;
  final String provider;
  final String? location;
  final Widget? image;
  final double? rating;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => PremiumCard(
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (image != null) ...[
          SizedBox(
            height: 120,
            width: double.infinity,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: image,
            ),
          ),
          const SizedBox(height: 12),
        ],
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Text(
          provider,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (location != null)
          Text(
            location!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        if (rating != null) PremiumRating(value: rating!),
      ],
    ),
  );
}

class PremiumProfileCard extends StatelessWidget {
  const PremiumProfileCard({
    super.key,
    required this.name,
    this.subtitle,
    this.avatar,
    this.onTap,
    this.trailing,
  });
  final String name;
  final String? subtitle;
  final Widget? avatar;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => PremiumCard(
    onTap: onTap,
    padding: EdgeInsets.zero,
    child: ListTile(
      leading:
          avatar ?? CircleAvatar(child: Text(name.isEmpty ? '?' : name[0])),
      title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle:
          subtitle == null
              ? null
              : Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: trailing,
    ),
  );
}

class PremiumRating extends StatelessWidget {
  const PremiumRating({super.key, required this.value, this.count});
  final double value;
  final int? count;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(
        LucideIcons.star,
        size: 16,
        color: Theme.of(context).colorScheme.tertiary,
      ),
      const SizedBox(width: 4),
      Text(
        value.toStringAsFixed(1),
        style: Theme.of(context).textTheme.labelMedium,
      ),
      if (count != null)
        Text(' ($count)', style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}

class PremiumStatusBadge extends StatelessWidget {
  const PremiumStatusBadge({
    super.key,
    required this.label,
    required this.color,
  });
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      label,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
    ),
  );
}

class PremiumCategoryItem extends StatelessWidget {
  const PremiumCategoryItem({
    super.key,
    required this.title,
    required this.icon,
    this.subtitle,
    this.onTap,
  });
  final String title;
  final IconData icon;
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => PremiumCard(
    onTap: onTap,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 10),
        Text(
          title,
          maxLines: 2,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        if (subtitle != null)
          Text(
            subtitle!,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    ),
  );
}

class PremiumEmptyState extends StatelessWidget {
  const PremiumEmptyState({
    super.key,
    required this.title,
    this.description,
    this.icon = LucideIcons.inbox,
  });
  final String title;
  final String? description;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (description != null) ...[
            const SizedBox(height: 6),
            Text(
              description!,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    ),
  );
}

class PremiumLoadingState extends StatelessWidget {
  const PremiumLoadingState({super.key, this.label});
  final String? label;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(),
        if (label != null) ...[
          const SizedBox(height: 12),
          Text(label!, style: Theme.of(context).textTheme.bodySmall),
        ],
      ],
    ),
  );
}

class PremiumSectionHeader extends StatelessWidget {
  const PremiumSectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(title, style: Theme.of(context).textTheme.titleLarge),
      ),
      if (actionLabel != null)
        TextButton(onPressed: onAction, child: Text(actionLabel!)),
    ],
  );
}

/// Reuses the production navigation widget, including its safe area behavior.
class PremiumBottomNavigation extends StatelessWidget {
  const PremiumBottomNavigation({
    super.key,
    required this.tabs,
    required this.currentIndex,
    required this.onSelect,
  });
  final List<GlassTab> tabs;
  final int currentIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) =>
      GlassTabBar(tabs: tabs, currentIndex: currentIndex, onSelect: onSelect);
}
