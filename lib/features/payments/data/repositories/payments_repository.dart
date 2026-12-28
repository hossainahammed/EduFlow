import 'package:edu_flow/core/constants/api_endpoints.dart';
import 'package:edu_flow/core/network/api_client.dart';
import 'package:edu_flow/features/payments/data/models/order_model.dart';

class PaymentsRepository {
  final ApiClient _apiClient;

  PaymentsRepository({required ApiClient apiClient}) : _apiClient = apiClient;

  Future<CheckoutSessionModel> createCheckout(String courseId) async {
    final response = await _apiClient.post(
      ApiEndpoints.courseCheckout(courseId),
    );
    return CheckoutSessionModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<OrderModel> getOrder(String orderId) async {
    final response = await _apiClient.get(
      ApiEndpoints.orderById(orderId),
      retryOnFailure: true,
    );
    return OrderModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<List<OrderModel>> fetchMyOrders({int page = 1, int limit = 20}) async {
    final response = await _apiClient.get(
      ApiEndpoints.myOrders,
      queryParameters: {'page': page, 'limit': limit},
    );
    final raw = response.data as List<dynamic>? ?? [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(OrderModel.fromJson)
        .toList();
  }
}
