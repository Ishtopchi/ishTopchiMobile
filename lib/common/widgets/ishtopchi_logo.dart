import 'package:flutter/material.dart';

class IshtopchiLogo extends StatelessWidget {
  const IshtopchiLogo(this.size, {super.key});
  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(size * .24),
    child: SizedBox.square(
      dimension: size,
      // Crop the white margin around the launcher artwork.
      child: Transform.scale(
        scale: 1.05,
        child: Image.asset(
          'assets/logo.jpg',
          cacheWidth: 240,
          excludeFromSemantics: true,
          fit: BoxFit.cover,
        ),
      ),
    ),
  );
}
