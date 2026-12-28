import 'package:edu_flow/core/constants/api_endpoints.dart';
import 'package:edu_flow/core/errors/api_exception.dart';
import 'package:edu_flow/core/sync/sync_service.dart';
import 'package:edu_flow/features/courses/data/models/course_model.dart';
import 'package:edu_flow/features/courses/data/repositories/courses_repository.dart';
import 'package:edu_flow/features/payments/data/models/order_model.dart';
import 'package:edu_flow/features/payments/data/repositories/payments_repository.dart';
import 'package:get/get.dart';

enum CheckoutPhase { initializing, webview, verifying, succeeded, failed }

class CheckoutController extends GetxController {
  final CourseModel course;
  final PaymentsRepository _paymentsRepo;
  final CoursesRepository _coursesRepo;
  final SyncService _syncService;

  CheckoutController({
    required this.course,
    required PaymentsRepository paymentsRepo,
    required CoursesRepository coursesRepo,
    required SyncService syncService,
  }) : _paymentsRepo = paymentsRepo,
       _coursesRepo = coursesRepo,
       _syncService = syncService;

  final Rx<CheckoutPhase> phase = CheckoutPhase.initializing.obs;
  final Rxn<CheckoutSessionModel> session = Rxn<CheckoutSessionModel>();
  final Rxn<OrderModel> verifiedOrder = Rxn<OrderModel>();
  final Rxn<ApiException> error = Rxn<ApiException>();
  final RxDouble webProgress = 0.0.obs;

  bool _verificationStarted = false;

  @override
  void onInit() {
    super.onInit();
    startCheckout();
  }

  Future<void> startCheckout() async {
    phase.value = CheckoutPhase.initializing;
    error.value = null;
    _verificationStarted = false;

    try {
      final created = await _paymentsRepo.createCheckout(course.id);
      session.value = created;
      if (created.order.isPaid) {
        await _finalizePaidOrder(created.order);
        return;
      }
      phase.value = CheckoutPhase.webview;
    } on ApiException catch (e) {
      error.value = e;
      phase.value = CheckoutPhase.failed;
    }
  }

  bool isResultUrl(String url) {
    return url.contains(ApiEndpoints.paymentResultPath);
  }

  /// Never trust the WebView redirect URL alone — always verify order status
  /// directly from `GET /orders/{id}` before unlocking the course.
  Future<void> verifyOrderStatus() async {
    if (_verificationStarted) return;
    final orderId = session.value?.order.id;
    if (orderId == null || orderId.isEmpty) return;

    _verificationStarted = true;
    phase.value = CheckoutPhase.verifying;
    error.value = null;

    try {
      OrderModel latest = await _paymentsRepo.getOrder(orderId);
      for (var attempt = 0; attempt < 3 && latest.isPending; attempt++) {
        await Future<void>.delayed(const Duration(seconds: 2));
        latest = await _paymentsRepo.getOrder(orderId);
      }

      verifiedOrder.value = latest;
      if (latest.isPaid) {
        await _finalizePaidOrder(latest);
      } else {
        phase.value = CheckoutPhase.failed;
      }
    } on ApiException catch (e) {
      error.value = e;
      phase.value = CheckoutPhase.failed;
    } finally {
      _verificationStarted = false;
    }
  }

  Future<void> _finalizePaidOrder(OrderModel order) async {
    verifiedOrder.value = order;
    await _syncService.syncAll();
    await _coursesRepo.fetchCourseDetail(course.id);
    await _coursesRepo.fetchCourseLessons(course.id);
    phase.value = CheckoutPhase.succeeded;
  }
}
