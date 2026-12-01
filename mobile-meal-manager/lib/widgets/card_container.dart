import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Carte blanche à bords arrondis — même rendu qu'un [Container] avec
/// `BoxDecoration`, mais via [Material]. Nécessaire dès que le contenu
/// contient un [ListTile] ou un dérivé (`CheckboxListTile`, …) : ces widgets
/// ne peignent leur fond et leurs éclaboussures d'encre que sur le
/// [Material] ancêtre le plus proche, qu'un `Container` décoré masquerait.
class CardContainer extends StatelessWidget {
  const CardContainer({
    super.key,
    required this.child,
    this.borderRadius = 14,
    this.padding,
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(borderRadius),
        side: const BorderSide(color: AppColors.ink200),
      ),
      child: padding != null ? Padding(padding: padding!, child: child) : child,
    );
  }
}
