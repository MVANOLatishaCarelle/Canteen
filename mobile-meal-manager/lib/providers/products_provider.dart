import 'package:flutter/foundation.dart';

import '../api/api_services.dart';
import '../core/api_exception.dart';
import '../models/product.dart';

/// Liste des produits et bascule de leur disponibilité — la seule action sur
/// les produits ouverte au Meal Manager (créer un produit ou en fixer le
/// prix reste réservé à l'ADMIN côté API).
class ProductsProvider extends ChangeNotifier {
  ProductsProvider(this._services);

  final ApiServices _services;

  bool loading = true;
  String? error;
  List<Product> products = [];
  final Set<String> _pendingToggleIds = {};

  bool isToggling(String productId) => _pendingToggleIds.contains(productId);

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();

    try {
      products = await _services.products.list(limit: 200);
      loading = false;
    } on ApiException catch (e) {
      error = e.message;
      loading = false;
    } catch (_) {
      error = 'Impossible de charger les produits.';
      loading = false;
    }

    notifyListeners();
  }

  Future<String?> toggleAvailability(Product product) async {
    _pendingToggleIds.add(product.id);
    notifyListeners();

    String? errorMessage;

    try {
      final updated = await _services.products
          .setAvailability(product.id, !product.isAvailable);
      final index = products.indexWhere((item) => item.id == product.id);
      if (index != -1) products[index] = updated;
    } on ApiException catch (e) {
      errorMessage = e.message;
    } catch (_) {
      errorMessage = 'Impossible de modifier la disponibilité.';
    }

    _pendingToggleIds.remove(product.id);
    notifyListeners();
    return errorMessage;
  }
}
