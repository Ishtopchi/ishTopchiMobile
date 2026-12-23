import 'package:flutter/material.dart';
import '../../../config/theme/app_colors.dart';
import '../../../core/utils/breakpoints.dart';

const accountNavy = AppColors.primaryNavy;
const accountBlue = Color(0xff0955d8);

AppBar accountBar(
  BuildContext context,
  String title, {
  List<Widget>? actions,
}) => AppBar(
  centerTitle: true,
  elevation: 0,
  scrolledUnderElevation: 0,
  flexibleSpace: const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [accountNavy, Color(0xff104080), accountNavy],
      ),
    ),
  ),
  backgroundColor: accountNavy,
  foregroundColor: Colors.white,
  actionsIconTheme: const IconThemeData(color: Colors.white),
  iconTheme: const IconThemeData(color: Colors.white),
  titleTextStyle: Theme.of(
    context,
  ).appBarTheme.titleTextStyle?.copyWith(color: Colors.white),
  title: Text(title),
  actions: actions,
);

class AccountPage extends StatelessWidget {
  const AccountPage({
    super.key,
    required this.title,
    required this.child,
    this.actions,
  });
  final String title;
  final Widget child;
  final List<Widget>? actions;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: accountBar(context, title, actions: actions),
    body: SafeArea(child: AppContentWidth(child: child)),
  );
}

class AccountHero extends StatelessWidget {
  const AccountHero(this.icon, this.title, this.description, {super.key});
  final IconData icon;
  final String title, description;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 22),
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [accountNavy, Color(0xff063475), Color(0xff0b57bd)],
      ),
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
    ),
    child: Column(
      children: [
        Transform.rotate(
          angle: 0.09,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(19),
              gradient: const LinearGradient(
                colors: [Colors.white, Color(0xffc7deff)],
              ),
            ),
            child: Icon(icon, color: accountBlue, size: 36),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 19,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          description,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xffe4edff), height: 1.4),
        ),
      ],
    ),
  );
}

class AccountPanel extends StatelessWidget {
  const AccountPanel(this.children, {super.key});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      boxShadow: const [
        BoxShadow(
          color: Color(0x14072854),
          blurRadius: 14,
          offset: Offset(0, 5),
        ),
      ],
    ),
    child: Material(
      color:
          Theme.of(context).cardTheme.color ??
          Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (int i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 58,
                endIndent: 16,
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            children[i],
          ],
        ],
      ),
    ),
  );
}

class AccountRow extends StatelessWidget {
  const AccountRow(
    this.icon,
    this.title,
    this.detail,
    this.tap, {
    super.key,
    this.danger = false,
  });
  final IconData icon;
  final String title, detail;
  final VoidCallback tap;
  final bool danger;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ink = danger ? colors.error : colors.onSurface;
    return InkWell(
      onTap: tap,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: detail.isEmpty ? 13 : 7,
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: (danger ? ink : accountBlue).withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                icon,
                color:
                    danger
                        ? ink
                        : Theme.of(context).brightness == Brightness.dark
                        ? Colors.lightBlueAccent
                        : accountBlue,
                size: 21,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: ink,
                    ),
                  ),
                  if (detail.isNotEmpty)
                    Text(
                      detail,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            if (!danger) const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}
