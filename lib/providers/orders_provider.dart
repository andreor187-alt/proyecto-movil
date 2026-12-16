import 'dart:async';
import 'package:flutter/material.dart';
import '../models/service_order_model.dart';
import '../models/review_model.dart';
import '../models/notification_model.dart';
import '../services/firestore_service.dart';

class OrdersProvider extends ChangeNotifier {
  static int _seq = 0;

  final List<ServiceOrder> _orders = [
    ServiceOrder(
      id: 'ord_101',
      offerId: 'offer_01',
      offerTitle: 'Instalaciones eléctricas residenciales y tableros',
      categoryName: 'Electricidad y Redes',
      clientId: 'user_cliente_01',
      clientName: 'Johanna Párraga',
      providerId: 'user_prestador_01',
      providerName: 'Mateo Yucta',
      providerPhone: '0998123456',
      agreedPrice: 25.0,
      scheduledDate: DateTime.now().subtract(const Duration(days: 2)),
      status: ServiceOrderStatus.completado,
      qrVerificationCode: 'FM-VAL-01-MATEO-2026',
      isQrValidated: true,
      clientReviewed: true,
      createdAt: DateTime.now().subtract(const Duration(days: 3)),
      completedAt: DateTime.now().subtract(const Duration(days: 2)),
    ),
    ServiceOrder(
      id: 'ord_102',
      offerId: 'offer_02',
      offerTitle: 'Destape de cañerías y reparación urgente de fugas',
      categoryName: 'Plomería y Tuberías',
      clientId: 'user_cliente_01',
      clientName: 'Johanna Párraga',
      providerId: 'user_prestador_01',
      providerName: 'Mateo Yucta',
      providerPhone: '0998123456',
      agreedPrice: 20.0,
      scheduledDate: DateTime.now().add(const Duration(hours: 4)),
      status: ServiceOrderStatus.enProgreso,
      qrVerificationCode: 'FM-VAL-02-MATEO-8842',
      isQrValidated: false,
      clientReviewed: false,
      createdAt: DateTime.now().subtract(const Duration(hours: 1)),
    ),
  ];

  final List<ReviewModel> _reviews = [
    ReviewModel(
      id: 'rev_01',
      orderId: 'ord_101',
      offerTitle: 'Instalaciones eléctricas residenciales y tableros',
      clientId: 'user_cliente_01',
      clientName: 'Johanna Párraga',
      providerId: 'user_prestador_01',
      rating: 5.0,
      comment: 'Excelente trabajo de Mateo. Muy puntual, trajo todas sus herramientas y dejó la instalación del tablero eléctrico impecable en mi departamento en La Dolorosa.',
      createdAt: DateTime.now().subtract(const Duration(days: 2)),
    ),
    ReviewModel(
      id: 'rev_02',
      orderId: 'ord_99',
      offerTitle: 'Cerrajería y apertura de puertas de emergencia',
      clientId: 'user_cliente_02',
      clientName: 'Esteban Merino',
      providerId: 'user_prestador_01',
      rating: 4.8,
      comment: 'Llegó en 15 minutos al sector Bellavista un domingo en la noche. Muy recomendado y honesto.',
      createdAt: DateTime.now().subtract(const Duration(days: 7)),
    ),
  ];

  StreamSubscription<List<ServiceOrder>>? _ordersSub;
  StreamSubscription<List<ReviewModel>>? _reviewsSub;

  OrdersProvider() {
    _initFirestoreStream();
  }

  void _initFirestoreStream() {
    try {
      _ordersSub = FirestoreService().streamOrders().listen((ordersFromDb) {
        if (ordersFromDb.isNotEmpty) {
          final reviewedIds = _reviews.map((r) => r.orderId).toSet();
          // Conserva clientReviewed=true si ya existe la reseña local/remota (evita doble calificación por carrera de Firestore)
          final merged = ordersFromDb.map((o) {
            if (!o.clientReviewed && reviewedIds.contains(o.id)) {
              return o.copyWith(clientReviewed: true);
            }
            return o;
          }).toList();
          _orders
            ..clear()
            ..addAll(merged);
          notifyListeners();
        }
      }, onError: (e) {
        debugPrint('[OrdersProvider] Error en stream de órdenes: $e');
      });

      _reviewsSub = FirestoreService().streamReviews().listen((reviewsFromDb) {
        if (reviewsFromDb.isNotEmpty) {
          _reviews
            ..clear()
            ..addAll(reviewsFromDb);
          final reviewedIds = _reviews.map((r) => r.orderId).toSet();
          for (int i = 0; i < _orders.length; i++) {
            if (!_orders[i].clientReviewed && reviewedIds.contains(_orders[i].id)) {
              _orders[i] = _orders[i].copyWith(clientReviewed: true);
            }
          }
          notifyListeners();
        }
      }, onError: (e) {
        debugPrint('[OrdersProvider] Error en stream de reseñas: $e');
      });
    } catch (e) {
      debugPrint('[OrdersProvider] Firestore no disponible: $e');
    }
  }

  @override
  void dispose() {
    _ordersSub?.cancel();
    _reviewsSub?.cancel();
    super.dispose();
  }

  List<ServiceOrder> get orders => List.unmodifiable(_orders);
  List<ReviewModel> get reviews => List.unmodifiable(_reviews);

  List<ServiceOrder> getOrdersByClient(String clientId) {
    return _orders.where((o) => o.clientId == clientId).toList();
  }

  List<ServiceOrder> getOrdersByProvider(String providerId) {
    return _orders.where((o) => o.providerId == providerId).toList();
  }

  ServiceOrder? getOrderById(String orderId) {
    for (final o in _orders) {
      if (o.id == orderId) return o;
    }
    return null;
  }

  /// Provider accepts a pending service request -> moves to enProgreso in Firestore
  Future<bool> acceptOrder({
    required String orderId,
    required String providerName,
  }) async {
    final index = _orders.indexWhere((o) => o.id == orderId);
    if (index == -1) return false;
    final order = _orders[index];
    final updated = order.copyWith(status: ServiceOrderStatus.enProgreso);
    _orders[index] = updated;
    notifyListeners();

    try {
      await FirestoreService().saveOrder(updated);
    } catch (e) {
      debugPrint('[OrdersProvider] Error al aceptar orden en Firestore: $e');
    }
    return true;
  }

  List<ReviewModel> getReviewsForProvider(String providerId) {
    return _reviews.where((r) => r.providerId == providerId).toList();
  }

  /// Devuelve la reseña asociada a una orden específica, si existe.
  ReviewModel? getReviewForOrder(String orderId) {
    for (final review in _reviews) {
      if (review.orderId == orderId) return review;
    }
    return null;
  }

  /// Verifica de forma única si la orden ya fue calificada (por flag o por existencia de reseña).
  bool hasReviewForOrder(String orderId) {
    if (getReviewForOrder(orderId) != null) return true;
    final ord = getOrderById(orderId);
    return ord?.clientReviewed ?? false;
  }

  /// Request a service from an offer
  ServiceOrder requestService({
    required String offerId,
    required String offerTitle,
    required String categoryName,
    required String clientId,
    required String clientName,
    required String providerId,
    required String providerName,
    required String providerPhone,
    required double agreedPrice,
    required DateTime scheduledDate,
    String? serviceSummary,
    String? problemPhotoUrl,
    double? workLatitude,
    double? workLongitude,
    String? workAddressReference,
  }) {
    _seq++;
    final nowMicros = DateTime.now().microsecondsSinceEpoch;
    final orderId = 'ord_${nowMicros}_$_seq';
    final token =
        'FM-VAL-${nowMicros.toString().substring(9)}-$_seq';
    final cleanSummary =
        serviceSummary != null && serviceSummary.trim().isNotEmpty
            ? serviceSummary.trim()
            : null;
    final cleanPhoto =
        problemPhotoUrl != null && problemPhotoUrl.trim().isNotEmpty
            ? problemPhotoUrl.trim()
            : null;
    final cleanAddress =
        workAddressReference != null && workAddressReference.trim().isNotEmpty
            ? workAddressReference.trim()
            : null;

    final newOrder = ServiceOrder(
      id: orderId,
      offerId: offerId,
      offerTitle: offerTitle,
      categoryName: categoryName,
      clientId: clientId,
      clientName: clientName,
      providerId: providerId,
      providerName: providerName,
      providerPhone: providerPhone,
      agreedPrice: agreedPrice,
      scheduledDate: scheduledDate,
      status: ServiceOrderStatus.pendiente,
      qrVerificationCode: token,
      isQrValidated: false,
      clientReviewed: false,
      serviceSummary: cleanSummary,
      problemPhotoUrl: cleanPhoto,
      workLatitude: workLatitude,
      workLongitude: workLongitude,
      workAddressReference: cleanAddress,
      createdAt: DateTime.now(),
    );

    _orders.insert(0, newOrder);
    notifyListeners();
    try {
      FirestoreService().saveOrder(newOrder).catchError((Object e) {
        debugPrint('[OrdersProvider] Error asíncrono al guardar orden en Firestore: $e');
      });
    } catch (e) {
      debugPrint('[OrdersProvider] Error al guardar orden en Firestore: $e');
    }
    return newOrder;
  }

  /// Crea una orden ya aceptada (`enProgreso`) a partir de una cotización aceptada por el cliente.
  ServiceOrder createAcceptedOrderFromBid({
    required String requestId,
    required String offerTitle,
    required String categoryName,
    required String clientId,
    required String clientName,
    required String providerId,
    required String providerName,
    required String providerPhone,
    required double agreedPrice,
    required DateTime scheduledDate,
    String? serviceSummary,
    String? problemPhotoUrl,
    double? workLatitude,
    double? workLongitude,
    String? workAddressReference,
  }) {
    _seq++;
    final nowMicros = DateTime.now().microsecondsSinceEpoch;
    final orderId = 'ord_${nowMicros}_$_seq';
    final token = 'FM-VAL-${nowMicros.toString().substring(9)}-$_seq';
    final cleanSummary =
        serviceSummary != null && serviceSummary.trim().isNotEmpty
            ? serviceSummary.trim()
            : null;
    final cleanPhoto =
        problemPhotoUrl != null && problemPhotoUrl.trim().isNotEmpty
            ? problemPhotoUrl.trim()
            : null;
    final cleanAddress =
        workAddressReference != null && workAddressReference.trim().isNotEmpty
            ? workAddressReference.trim()
            : null;

    final newOrder = ServiceOrder(
      id: orderId,
      offerId: requestId,
      offerTitle: offerTitle,
      categoryName: categoryName,
      clientId: clientId,
      clientName: clientName,
      providerId: providerId,
      providerName: providerName,
      providerPhone: providerPhone,
      agreedPrice: agreedPrice,
      scheduledDate: scheduledDate,
      status: ServiceOrderStatus.enProgreso,
      qrVerificationCode: token,
      isQrValidated: false,
      clientReviewed: false,
      serviceSummary: cleanSummary,
      problemPhotoUrl: cleanPhoto,
      workLatitude: workLatitude,
      workLongitude: workLongitude,
      workAddressReference: cleanAddress,
      createdAt: DateTime.now(),
    );

    _orders.insert(0, newOrder);
    notifyListeners();
    try {
      FirestoreService().saveOrder(newOrder).catchError((Object e) {
        debugPrint('[OrdersProvider] Error guardando orden de cotización: $e');
      });
    } catch (e) {
      debugPrint('[OrdersProvider] Error al guardar orden de cotización: $e');
    }
    return newOrder;
  }

  /// El prestador indica que terminó el trabajo y solicita al cliente validar el Pase QR.
  Future<bool> markOrderReadyForQr(String orderId) async {
    final index = _orders.indexWhere((o) => o.id == orderId);
    if (index == -1) return false;
    final current = _orders[index];
    if (current.status != ServiceOrderStatus.enProgreso) return false;

    final now = DateTime.now();
    _orders[index] = current.copyWith(providerMarkedDoneAt: now);
    notifyListeners();
    try {
      await FirestoreService().markOrderReadyForQr(orderId, now);
    } catch (e) {
      debugPrint('[OrdersProvider] Error marcando listo para QR en Firestore: $e');
    }
    return true;
  }

  /// Provider updates order status
  void updateOrderStatus(String orderId, ServiceOrderStatus status) {
    final index = _orders.indexWhere((o) => o.id == orderId);
    if (index != -1) {
      _orders[index] = _orders[index].copyWith(status: status);
      notifyListeners();
      try {
        FirestoreService().updateOrderStatus(orderId, status);
      } catch (e) {
        debugPrint('[OrdersProvider] Error al actualizar estado de orden en Firestore: $e');
      }
    }
  }

  /// Cancel an order with a reason and automatically notify the other party
  Future<bool> cancelOrder({
    required String orderId,
    required String reason,
    required String cancelledByName,
    required bool isCancelledByClient,
  }) async {
    final index = _orders.indexWhere((o) => o.id == orderId);
    if (index == -1) return false;

    final order = _orders[index];
    final updated = order.copyWith(
      status: ServiceOrderStatus.cancelado,
      cancellationReason: reason,
    );

    _orders[index] = updated;
    notifyListeners();

    try {
      // 1. Guardar orden actualizada en Cloud Firestore
      await FirestoreService().saveOrder(updated);

      // 2. Disparar notificación automática en tiempo real hacia la contraparte
      final targetUserId = isCancelledByClient ? order.providerId : order.clientId;
      final notifTitle = isCancelledByClient
          ? 'Pedido Cancelado por el Cliente'
          : 'Servicio Cancelado por el Prestador';
      final notifMessage = isCancelledByClient
          ? '$cancelledByName ha cancelado el pedido de "${order.offerTitle}". Motivo: "$reason"'
          : 'El técnico $cancelledByName no podrá atender el servicio "${order.offerTitle}". Motivo: "$reason"';

      final notif = NotificationModel(
        id: 'notif_${DateTime.now().microsecondsSinceEpoch}',
        title: notifTitle,
        message: notifMessage,
        targetUserId: targetUserId,
        type: 'order',
        relatedId: order.id,
        isRead: false,
        createdAt: DateTime.now(),
      );

      await FirestoreService().saveNotification(notif);
      return true;
    } catch (e) {
      debugPrint('[OrdersProvider] Error al cancelar orden en Firestore: $e');
      return false;
    }
  }

  /// El prestador registra la liquidación final del trabajo (precio real + materiales)
  /// antes de mostrar el Pase QR al cliente.
  Future<ServiceOrder?> saveOrderFinalSettlement({
    required String orderId,
    required double laborPrice,
    required MaterialsResponsibility materialsMode,
    double materialsCost = 0.0,
    String? materialsDetail,
    bool markReadyForQr = true,
  }) async {
    final index = _orders.indexWhere((o) => o.id == orderId);
    if (index == -1) return null;
    final current = _orders[index];
    if (current.status != ServiceOrderStatus.enProgreso) return null;

    final cleanLabor = laborPrice < 0 ? 0.0 : laborPrice;
    final cleanMatCost =
        materialsMode == MaterialsResponsibility.provider && materialsCost > 0
            ? materialsCost
            : 0.0;
    final total = cleanLabor + cleanMatCost;
    final cleanDetail = materialsDetail != null &&
            materialsDetail.trim().isNotEmpty &&
            materialsMode != MaterialsResponsibility.none
        ? materialsDetail.trim()
        : null;

    final updated = current.copyWith(
      finalPrice: total > 0 ? total : current.agreedPrice,
      laborPrice: cleanLabor,
      materialsCost: cleanMatCost,
      materialsMode: materialsMode,
      materialsDetail: cleanDetail,
      providerMarkedDoneAt:
          markReadyForQr ? (current.providerMarkedDoneAt ?? DateTime.now()) : current.providerMarkedDoneAt,
    );

    _orders[index] = updated;
    notifyListeners();
    try {
      await FirestoreService().saveOrder(updated);
    } catch (e) {
      debugPrint('[OrdersProvider] Error guardando liquidación final en Firestore: $e');
    }
    return updated;
  }

  /// Busca la orden activa exacta que coincide con un token QR sin cerrarla todavía,
  /// para que el cliente pueda confirmar el valor real y los materiales antes de validar.
  ServiceOrder? findOrderMatchingQr(
    String scannedCode, {
    String? expectedOrderId,
    String? clientId,
  }) {
    final cleanCode = scannedCode.trim();
    if (cleanCode.isEmpty) return null;

    final index = _orders.indexWhere((o) {
      if (expectedOrderId != null && expectedOrderId.isNotEmpty) {
        if (o.id != expectedOrderId) return false;
      }
      if (clientId != null && clientId.isNotEmpty) {
        if (o.clientId != clientId) return false;
      }
      return o.qrVerificationCode.trim() == cleanCode &&
          !o.isQrValidated &&
          o.status == ServiceOrderStatus.enProgreso;
    });
    if (index == -1) return null;
    return _orders[index];
  }

  /// Validate QR Code scanned by client — estrictamente vinculado al trabajo correspondiente.
  bool validateOrderQrCode(
    String scannedCode, {
    String? expectedOrderId,
    String? clientId,
    double? finalPrice,
    double? laborPrice,
    double? materialsCost,
    MaterialsResponsibility? materialsMode,
    String? materialsDetail,
  }) {
    final cleanCode = scannedCode.trim();
    if (cleanCode.isEmpty) return false;

    final index = _orders.indexWhere((o) {
      if (expectedOrderId != null && expectedOrderId.isNotEmpty) {
        if (o.id != expectedOrderId) return false;
      }
      if (clientId != null && clientId.isNotEmpty) {
        if (o.clientId != clientId) return false;
      }
      return o.qrVerificationCode.trim() == cleanCode &&
          !o.isQrValidated &&
          o.status == ServiceOrderStatus.enProgreso;
    });

    if (index != -1) {
      final order = _orders[index];
      final resolvedMode = materialsMode ?? order.materialsMode;
      final resolvedMatCost = resolvedMode == MaterialsResponsibility.provider
          ? (materialsCost ?? order.materialsCost ?? 0.0)
          : 0.0;
      final resolvedLabor = laborPrice ?? order.laborPrice;
      final resolvedFinal = (finalPrice != null && finalPrice > 0)
          ? finalPrice
          : (order.finalPrice != null && order.finalPrice! > 0)
              ? order.finalPrice
              : order.agreedPrice;
      final resolvedDetail = materialsDetail != null
          ? (materialsDetail.trim().isNotEmpty ? materialsDetail.trim() : null)
          : order.materialsDetail;

      _orders[index] = order.copyWith(
        status: ServiceOrderStatus.completado,
        isQrValidated: true,
        completedAt: DateTime.now(),
        finalPrice: resolvedFinal,
        laborPrice: resolvedLabor ??
            (resolvedMode == MaterialsResponsibility.provider
                ? (resolvedFinal! - resolvedMatCost).clamp(0.0, double.infinity)
                : resolvedFinal),
        materialsCost: resolvedMatCost,
        materialsMode: resolvedMode,
        materialsDetail: resolvedDetail,
      );
      notifyListeners();
      try {
        FirestoreService()
            .validateOrderQr(
              order.id,
              finalPrice: _orders[index].finalPrice,
              laborPrice: _orders[index].laborPrice,
              materialsCost: _orders[index].materialsCost,
              materialsMode: _orders[index].materialsMode?.name,
              materialsDetail: _orders[index].materialsDetail,
            )
            .catchError((Object e) {
          debugPrint('[OrdersProvider] Error asíncrono al validar QR: $e');
        });
      } catch (e) {
        debugPrint('[OrdersProvider] Error al validar QR en Firestore: $e');
      }
      return true;
    }
    return false;
  }

  /// Add review post-validation (idempotente por orderId: evita calificar dos veces).
  bool addReview({
    required String orderId,
    required String clientId,
    required String clientName,
    required String providerId,
    required String offerTitle,
    required double rating,
    required String comment,
  }) {
    // Evita duplicar la calificación para la misma orden
    if (getReviewForOrder(orderId) != null) {
      final idx = _orders.indexWhere((o) => o.id == orderId);
      if (idx != -1 && !_orders[idx].clientReviewed) {
        _orders[idx] = _orders[idx].copyWith(clientReviewed: true);
        notifyListeners();
      }
      return false;
    }

    // ID determinístico por orden para impedir duplicados incluso en concurrencia
    final newReview = ReviewModel(
      id: 'rev_$orderId',
      orderId: orderId,
      offerTitle: offerTitle,
      clientId: clientId,
      clientName: clientName,
      providerId: providerId,
      rating: rating,
      comment: comment,
      createdAt: DateTime.now(),
    );

    _reviews.insert(0, newReview);

    // Mark order as reviewed
    final index = _orders.indexWhere((o) => o.id == orderId);
    if (index != -1) {
      _orders[index] = _orders[index].copyWith(clientReviewed: true);
    }

    notifyListeners();
    try {
      FirestoreService().saveReview(newReview).catchError((Object e) {
        debugPrint('[OrdersProvider] Error asíncrono al guardar reseña: $e');
      });
    } catch (e) {
      debugPrint('[OrdersProvider] Error al guardar reseña en Firestore: $e');
    }
    return true;
  }

  /// Elimina una reseña durante auditoría administrativa
  Future<bool> deleteReviewForAudit(String reviewId) async {
    final index = _reviews.indexWhere((r) => r.id == reviewId);
    if (index == -1) return false;

    _reviews.removeAt(index);
    notifyListeners();
    try {
      await FirestoreService().deleteReview(reviewId);
      return true;
    } catch (e) {
      debugPrint('[OrdersProvider] Error al eliminar reseña en Firestore: $e');
      return true;
    }
  }
}
