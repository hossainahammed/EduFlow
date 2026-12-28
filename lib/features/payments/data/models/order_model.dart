class OrderModel {
  final String id;
  final String courseId;
  final String courseTitle;
  final int amount;
  final String currency;
  final String provider;
  final String status; // pending | paid | failed | cancelled
  final DateTime? paidAt;
  final DateTime createdAt;

  const OrderModel({
    required this.id,
    required this.courseId,
    required this.courseTitle,
    required this.amount,
    required this.currency,
    required this.provider,
    required this.status,
    this.paidAt,
    required this.createdAt,
  });

  bool get isPaid =>
      status.toLowerCase() == 'paid' || status.toLowerCase() == 'completed';
  bool get isPending => status.toLowerCase() == 'pending';

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    return OrderModel(
      id: json['id']?.toString() ?? '',
      courseId: json['courseId']?.toString() ?? '',
      courseTitle: json['courseTitle']?.toString() ?? 'Course Order',
      amount: (json['amount'] as num?)?.toInt() ?? 0,
      currency: json['currency']?.toString() ?? 'BDT',
      provider: json['provider']?.toString() ?? 'sslcommerz',
      status: json['status']?.toString() ?? 'pending',
      paidAt: DateTime.tryParse(json['paidAt']?.toString() ?? ''),
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

class CheckoutSessionModel {
  final OrderModel order;
  final String paymentUrl;

  const CheckoutSessionModel({
    required this.order,
    required this.paymentUrl,
  });

  factory CheckoutSessionModel.fromJson(Map<String, dynamic> json) {
    return CheckoutSessionModel(
      order: OrderModel.fromJson(json['order'] as Map<String, dynamic>),
      paymentUrl: json['paymentUrl']?.toString() ?? '',
    );
  }
}
