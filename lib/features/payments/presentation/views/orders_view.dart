import 'package:edu_flow/app/theme/app_colors.dart';
import 'package:edu_flow/core/errors/api_exception.dart';
import 'package:edu_flow/core/sync/sync_service.dart';
import 'package:edu_flow/core/widgets/error_state_view.dart';
import 'package:edu_flow/core/widgets/offline_banner.dart';
import 'package:edu_flow/features/payments/data/models/order_model.dart';
import 'package:edu_flow/features/payments/data/repositories/payments_repository.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

class OrdersView extends StatefulWidget {
  const OrdersView({super.key});

  @override
  State<OrdersView> createState() => _OrdersViewState();
}

class _OrdersViewState extends State<OrdersView> {
  final _repo = Get.find<PaymentsRepository>();
  final _sync = Get.find<SyncService>();

  bool _loading = true;
  ApiException? _error;
  List<OrderModel> _orders = [];

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  Future<void> _loadOrders() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _repo.fetchMyOrders();
      if (!mounted) return;
      setState(() {
        _orders = list;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _verifyOrder(OrderModel order) async {
    try {
      final fresh = await _repo.getOrder(order.id);
      if (fresh.isPaid) {
        await _sync.syncAll();
      }
      await _loadOrders();
      if (!mounted) return;
      Get.snackbar(
        'Order Verified',
        'Status: ${fresh.status.toUpperCase()}',
        snackPosition: SnackPosition.BOTTOM,
      );
    } on ApiException catch (e) {
      Get.snackbar('Verification failed', e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('MMM d, yyyy • h:mm a');

    return Scaffold(
      appBar: AppBar(title: const Text('My Orders')),
      body: Column(
        children: [
          const OfflineBanner(),
          Expanded(
            child: _loading && _orders.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : _error != null && _orders.isEmpty
                ? ErrorStateView.fromException(_error!, onRetry: _loadOrders)
                : _orders.isEmpty
                ? const Center(
                    child: Text(
                      'No course purchases yet.',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _loadOrders,
                    child: ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: _orders.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final order = _orders[index];
                        final statusColor = order.isPaid
                            ? AppColors.success
                            : (order.isPending
                                  ? AppColors.warning
                                  : AppColors.error);
                        final statusBg = order.isPaid
                            ? AppColors.successSoft
                            : (order.isPending
                                  ? AppColors.warningSoft
                                  : AppColors.errorSoft);

                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        order.courseTitle,
                                        style: const TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: statusBg,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        order.status.toUpperCase(),
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: statusColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '৳${order.amount} ${order.currency} • ${order.provider}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  df.format(order.createdAt.toLocal()),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                if (order.isPending) ...[
                                  const SizedBox(height: 10),
                                  OutlinedButton.icon(
                                    onPressed: () => _verifyOrder(order),
                                    icon: const Icon(
                                      Icons.verified_outlined,
                                      size: 16,
                                    ),
                                    label: const Text('Verify Order Status'),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
