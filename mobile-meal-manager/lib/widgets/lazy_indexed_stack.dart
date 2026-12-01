import 'package:flutter/material.dart';

/// Comme [IndexedStack], mais ne construit un onglet qu'à partir du moment
/// où il a été sélectionné au moins une fois. Avec un `IndexedStack` classique,
/// *tous* les onglets sont montés dès l'ouverture de l'écran — chacun
/// déclenchant aussitôt ses propres appels réseau — même ceux que
/// l'utilisateur ne visitera peut-être jamais dans la session. Une fois
/// visité, un onglet reste monté (son état est conservé en changeant
/// d'onglet), exactement comme avec `IndexedStack`.
class LazyIndexedStack extends StatefulWidget {
  const LazyIndexedStack(
      {super.key, required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  State<LazyIndexedStack> createState() => _LazyIndexedStackState();
}

class _LazyIndexedStackState extends State<LazyIndexedStack> {
  final Set<int> _visited = {};

  @override
  void initState() {
    super.initState();
    _visited.add(widget.index);
  }

  @override
  void didUpdateWidget(covariant LazyIndexedStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    _visited.add(widget.index);
  }

  @override
  Widget build(BuildContext context) {
    return IndexedStack(
      index: widget.index,
      children: [
        for (var i = 0; i < widget.children.length; i++)
          _visited.contains(i) ? widget.children[i] : const SizedBox.shrink(),
      ],
    );
  }
}
