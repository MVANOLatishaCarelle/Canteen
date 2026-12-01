import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Nom de l'app pour les barres de titre : la pastille orange de l'écran de
/// connexion et « Cantine » dans la couleur de la marque, pour qu'il se lise
/// comme un logo et non comme un titre d'écran ordinaire (ni comme le
/// « Bonjour » qui suit).
class BrandTitle extends StatelessWidget {
  const BrandTitle({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      label: 'Cantine',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.ember500,
              borderRadius: BorderRadius.circular(9),
            ),
            child: const Icon(Icons.restaurant_menu,
                color: Colors.white, size: 17),
          ),
          const SizedBox(width: 10),
          const Text(
            'Cantine',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
              color: AppColors.ember700,
            ),
          ),
        ],
      ),
    );
  }
}
