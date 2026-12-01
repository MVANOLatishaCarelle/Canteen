import '../core/api_client.dart';
import '../models/product.dart';

class ProductApi {
  ProductApi(this._client);

  final ApiClient _client;

  Future<List<Product>> list(
      {String? categoryId,
      bool? isAvailable,
      String? search,
      int limit = 200}) async {
    final json = await _client.get('/products', query: {
      'category_id': categoryId,
      'is_available': isAvailable,
      'search': search,
      'limit': limit,
    }) as List<dynamic>;

    return json
        .map((item) => Product.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<List<ProductCategory>> listCategories() async {
    final json = await _client.get('/product-categories') as List<dynamic>;
    return json
        .map((item) => ProductCategory.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<Product> setAvailability(String productId, bool isAvailable) async {
    final json = await _client.patch(
      '/products/$productId/availability',
      body: {'is_available': isAvailable},
    ) as Map<String, dynamic>;

    return Product.fromJson(json);
  }
}
