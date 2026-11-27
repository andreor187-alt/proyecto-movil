import 'package:flutter/material.dart';
import '../models/service_order_model.dart';
import '../models/review_model.dart';
import '../models/notification_model.dart';
import '../services/firestore_service.dart';

class OrdersProvider extends ChangeNotifier {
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

  OrdersProvider() {
    _initFirestoreStream();
  }

  void _initFirestoreStream() {
    try {
      FirestoreService().streamOrders().listen((ordersFromDb) {
        if (ordersFromDb.isNotEmpty) {
          _orders.clear();
          _orders.addAll(ordersFromDb);
          notifyListeners();
        }
      }, onError: (e) {
        debugPrint('[OrdersProvider] Error en stream de órdenes: $e');
      });

      FirestoreService().streamReviews().listen((reviewsFromDb) {
        if (reviewsFromDb.isNotEmpty) {
          _reviews.clear();
          _reviews.addAll(reviewsFromDb);
          notifyListeners();
        }
      }, onError: (e) {
        debugPrint('[OrdersProvider] Error en stream de reseñas: $e');
      });
    } catch (e) {
      debugPrint('[OrdersProvider] Firestore no disponible: $e');
    }
  }

  List<ServiceOrder> get orders => List.unmodifiable(_orders);
  List<ReviewModel> get reviews => List.unmodifiable(_reviews);

  List<ServiceOrder> getOrdersByClient(String clientId) {
    return _orders.where((o) => o.clientId == clientId).toList();
  }

  List<ServiceOrder> getOrdersByProvider(String providerId) {
    return _orders.where((o) => o.providerId == providerId).toList();
  }

  List<ReviewModel> getReviewsForProvider(String providerId) {
    return _reviews.where((r) => r.providerId == providerId).toList();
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
  }) {
    final orderId = 'ord_${DateTime.now().millisecondsSinceEpoch}';
    final token = 'FM-VAL-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';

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
      status: ServiceOrderStatus.enProgreso,
      qrVerificationCode: token,
      isQrValidated: false,
      clientReviewed: false,
      createdAt: DateTime.now(),
    );

    _orders.insert(0, newOrder);
    notifyListeners();
    try {
      FirestoreService().saveOrder(newOrder);
    } catch (e) {
      debugPrint('[OrdersProvider] Error al guardar orden en Firestore: $e');
    }
    return newOrder;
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
        id: 'notif_${DateTime.now().millisecondsSinceEpoch}',
        title: notifTitle,
        message: notifMessage,
        targetUserId: targetUserId,
        type: 'order',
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

  /// Validate QR Code scanned by client
  bool validateOrderQrCode(String scannedCode) {
    final cleanCode = scannedCode.trim();
    final index = _orders.indexWhere(
      (o) => o.qrVerificationCode.trim() == cleanCode && !o.isQrValidated,
    );

    if (index != -1) {
      final order = _orders[index];
      _orders[index] = order.copyWith(
        status: ServiceOrderStatus.completado,
        isQrValidated: true,
        completedAt: DateTime.now(),
      );
      notifyListeners();
      try {
        FirestoreService().validateOrderQr(order.id);
      } catch (e) {
        debugPrint('[OrdersProvider] Error al validar QR en Firestore: $e');
      }
      return true;
    }
    return false;
  }

  /// Add review post-validation
  void addReview({
    required String orderId,
    required String clientId,
    required String clientName,
    required String providerId,
    required String offerTitle,
    required double rating,
    required String comment,
  }) {
    final newReview = ReviewModel(
      id: 'rev_${DateTime.now().millisecondsSinceEpoch}',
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
      FirestoreService().saveReview(newReview);
    } catch (e) {
      debugPrint('[OrdersProvider] Error al guardar reseña en Firestore: $e');
    }
  }
}
