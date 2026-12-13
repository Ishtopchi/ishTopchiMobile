import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Kichik xarita krediti. Xarita kutubxonasi nomi foydalanuvchiga ko'rsatilmaydi.
class AppMapAttribution extends StatelessWidget {
  const AppMapAttribution({super.key, this.alignment = Alignment.bottomLeft});

  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Material(
          color: Colors.white.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(6),
          child: InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap:
                () => launchUrl(
                  Uri.parse('https://www.openstreetmap.org/copyright'),
                  mode: LaunchMode.externalApplication,
                ),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 7, vertical: 5),
              child: Text(
                '© OpenStreetMap',
                style: TextStyle(fontSize: 11, color: Color(0xFF23324D)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
