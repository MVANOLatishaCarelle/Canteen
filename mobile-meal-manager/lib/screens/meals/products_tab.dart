import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/product.dart';
import '../../providers/products_provider.dart';
import '../../widgets/async_state_view.dart';
import '../../widgets/card_container.dart';

/// Bascule de disponibilité des produits — la seule action sur les produits
/// ouverte au Meal Manager (le prix et la création restent réservés à
/// l'ADMIN côté API).
class ProductsTab extends StatelessWidget {
  const ProductsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProductsProvider>();

    final byCategory = <String, List<Product>>{};
    for (final product in provider.products) {
      byCategory.putIfAbsent(product.category.name, () => []).add(product);
    }
    final categories = byCategory.keys.toList()..sort();

    return RefreshIndicator(
      onRefresh: provider.load,
      child: AsyncStateView(
        loading: provider.loading,
        error: provider.error,
        onRetry: provider.load,
        isEmpty: provider.products.isEmpty,
        emptyMessage: 'Aucun produit enregistré.',
        emptyIcon: Icons.fastfood_outlined,
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          itemCount: categories.length,
          itemBuilder: (context, index) {
            final category = categories[index];
            final products = byCategory[category]!;

            return Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    category,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink500,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(height: 8),
                  CardContainer(
                    child: Column(
                      children: [
                        for (var i = 0; i < products.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          _ProductRow(product: products[i]),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ProductRow extends StatelessWidget {
  const _ProductRow({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProductsProvider>();
    final busy = provider.isToggling(product.id);

    return ListTile(
      title: Text(product.name,
          style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text('${product.priceLabel} · ${product.budgetCategory.label}'),
      trailing: busy
          ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.4))
          : Switch(
              value: product.isAvailable,
              activeThumbColor: AppColors.leaf600,
              onChanged: (_) async {
                final error = await context
                    .read<ProductsProvider>()
                    .toggleAvailability(product);
                if (error != null && context.mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(error)));
                }
              },
            ),
    );
  }
}
