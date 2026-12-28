import 'package:edu_flow/app/theme/app_colors.dart';
import 'package:edu_flow/core/sync/sync_service.dart';
import 'package:edu_flow/core/widgets/error_state_view.dart';
import 'package:edu_flow/features/courses/data/models/course_model.dart';
import 'package:edu_flow/features/courses/data/repositories/courses_repository.dart';
import 'package:edu_flow/features/payments/data/repositories/payments_repository.dart';
import 'package:edu_flow/features/payments/presentation/controllers/checkout_controller.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:webview_flutter/webview_flutter.dart';

class CheckoutView extends StatefulWidget {
  const CheckoutView({super.key});

  @override
  State<CheckoutView> createState() => _CheckoutViewState();
}

class _CheckoutViewState extends State<CheckoutView> {
  late final CourseModel _course;
  late final CheckoutController _controller;
  WebViewController? _webViewController;
  String? _loadedUrl;

  @override
  void initState() {
    super.initState();
    _course = Get.arguments as CourseModel;
    _controller = Get.put(
      CheckoutController(
        course: _course,
        paymentsRepo: Get.find<PaymentsRepository>(),
        coursesRepo: Get.find<CoursesRepository>(),
        syncService: Get.find<SyncService>(),
      ),
      tag: _course.id,
    );
  }

  WebViewController _ensureWebView(String url) {
    if (_webViewController != null && _loadedUrl == url) {
      return _webViewController!;
    }
    _loadedUrl = url;
    final wv = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) => _controller.webProgress.value = p / 100.0,
          onNavigationRequest: (request) {
            if (_controller.isResultUrl(request.url)) {
              _controller.verifyOrderStatus();
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
          onPageFinished: (pageUrl) {
            if (_controller.isResultUrl(pageUrl)) {
              _controller.verifyOrderStatus();
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(url));
    _webViewController = wv;
    return wv;
  }

  @override
  void dispose() {
    Get.delete<CheckoutController>(tag: _course.id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Course Checkout'),
        actions: [
          Obx(() {
            if (_controller.phase.value != CheckoutPhase.webview) {
              return const SizedBox.shrink();
            }
            return TextButton(
              onPressed: _controller.verifyOrderStatus,
              child: const Text('Verify Status'),
            );
          }),
        ],
      ),
      body: Obx(() {
        switch (_controller.phase.value) {
          case CheckoutPhase.initializing:
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 14),
                  Text('Preparing secure checkout...'),
                ],
              ),
            );

          case CheckoutPhase.webview:
            final url = _controller.session.value?.paymentUrl ?? '';
            if (url.isEmpty) {
              return ErrorStateView(
                message: 'Payment link could not be generated.',
                onRetry: _controller.startCheckout,
              );
            }
            final wv = _ensureWebView(url);
            return Column(
              children: [
                if (_controller.webProgress.value > 0 &&
                    _controller.webProgress.value < 1.0)
                  LinearProgressIndicator(value: _controller.webProgress.value),
                Expanded(child: WebViewWidget(controller: wv)),
              ],
            );

          case CheckoutPhase.verifying:
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text(
                      'Verifying payment with server...',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Confirming your order before unlocking course materials.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            );

          case CheckoutPhase.succeeded:
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: const BoxDecoration(
                        color: AppColors.successSoft,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.verified_rounded,
                        size: 48,
                        color: AppColors.success,
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Course Unlocked!',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${_course.title} is now ready in your library and synced for offline study.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: () => Get.back(result: true),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('Start Learning Now'),
                    ),
                  ],
                ),
              ),
            );

          case CheckoutPhase.failed:
            final order = _controller.verifiedOrder.value;
            final err = _controller.error.value;
            return ErrorStateView(
              title: order != null
                  ? 'Order status: ${order.status.toUpperCase()}'
                  : 'Checkout Interrupted',
              message: err?.message ??
                  'Payment was not confirmed yet. If you completed payment, tap Try Again or check My Orders in Profile.',
              requestId: err?.requestId,
              retryLabel: order != null ? 'Re-check Order' : 'Try Again',
              onRetry: order != null
                  ? _controller.verifyOrderStatus
                  : _controller.startCheckout,
            );
        }
      }),
    );
  }
}
