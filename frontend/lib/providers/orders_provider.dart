
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/order.dart' as order_models;
import 'auth_provider.dart';

final ordersProvider =
FutureProvider<List<order_models.CustomerOrder>>((ref) async {
  final user = ref.watch(authProvider);

  if (user == null) {
    return [];
  }

  final api = ref.read(apiClientProvider);
  final response = await api.get('/orders');

  if (response is! List) {
    throw const FormatException(
      'Invalid response from the orders API.',
    );
  }

  return response.map((item) {
    return order_models.CustomerOrder.fromJson(
      Map<String, dynamic>.from(item as Map),
    );
  }).toList();
});
