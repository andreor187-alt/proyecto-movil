import 'dart:async';
import 'package:flutter/material.dart';
import '../models/job_request_model.dart';
import '../models/service_order_model.dart';
import '../services/firestore_service.dart';
import 'orders_provider.dart';

/// Administra en tiempo real las necesidades abiertas de trabajo publicadas por clientes
/// (estilo inDrive con ubicación exacta) y las cotizaciones enviadas por prestadores.
class JobRequestsProvider extends ChangeNotifier {
  static int _seq = 0;

  final List<JobRequest> _requests = [];
  StreamSubscription<List<JobRequest>>? _sub;

  JobRequestsProvider() {
    _listenFirestore();
  }

  void _listenFirestore() {
    try {
      _sub = FirestoreService().streamJobRequests().listen(
        (remoteList) {
          _requests
            ..clear()
            ..addAll(remoteList);
          notifyListeners();
        },
        onError: (Object e) {
          debugPrint('[JobRequestsProvider] Error stream Firestore: $e');
        },
      );
    } catch (e) {
      debugPrint('[JobRequestsProvider] Firestore no disponible (modo local): $e');
    }
  }

  List<JobRequest> get allRequests => List.unmodifiable(_requests);

  /// Únicamente las solicitudes ABIERTAS aparecen en el mapa de prestadores.
  /// En cuanto el cliente acepta una oferta, cambia a `asignada` y desaparece del mapa.
  List<JobRequest> get openRequests => _requests
      .where((r) => r.status == JobRequestStatus.abierta)
      .toList();

  List<JobRequest> getOpenRequestsByCategory(String? categoryId) {
    final open = openRequests;
    if (categoryId == null || categoryId.isEmpty) return open;
    return open.where((r) => r.categoryId == categoryId).toList();
  }

  /// Devuelve únicamente las solicitudes abiertas cuyas categorías coinciden
  /// con los servicios que ofrece el prestador (por ID o nombre de categoría).
  List<JobRequest> getOpenRequestsForProviderCategories({
    required Set<String> allowedCategoryIds,
    Set<String> allowedCategoryNames = const {},
    String? selectedCategoryId,
  }) {
    if (allowedCategoryIds.isEmpty && allowedCategoryNames.isEmpty) {
      return const [];
    }
    final normalizedNames = allowedCategoryNames
        .map((n) => n.trim().toLowerCase())
        .where((n) => n.isNotEmpty)
        .toSet();

    final matching = openRequests.where((r) {
      final matchesId = allowedCategoryIds.contains(r.categoryId);
      final matchesName =
          normalizedNames.contains(r.categoryName.trim().toLowerCase());
      return matchesId || matchesName;
    });

    if (selectedCategoryId == null || selectedCategoryId.isEmpty) {
      return matching.toList();
    }
    return matching.where((r) => r.categoryId == selectedCategoryId).toList();
  }

  List<JobRequest> getRequestsByClient(String clientId) {
    return _requests.where((r) => r.clientId == clientId).toList();
  }

  JobRequest? getRequestById(String requestId) {
    for (final r in _requests) {
      if (r.id == requestId) return r;
    }
    return null;
  }

  /// El cliente publica su necesidad (sin precio fijo) con ubicación exacta GPS / pin.
  JobRequest publishRequest({
    required String clientId,
    required String clientName,
    String clientPhone = '',
    required String categoryId,
    required String categoryName,
    required String title,
    required String description,
    String? photoUrl,
    required double latitude,
    required double longitude,
    String addressReference = '',
    required DateTime scheduledDate,
  }) {
    _seq++;
    final id = 'req_${DateTime.now().microsecondsSinceEpoch}_$_seq';
    final cleanPhoto =
        photoUrl != null && photoUrl.trim().isNotEmpty ? photoUrl.trim() : null;

    final req = JobRequest(
      id: id,
      clientId: clientId,
      clientName: clientName,
      clientPhone: clientPhone,
      categoryId: categoryId,
      categoryName: categoryName,
      title: title.trim(),
      description: description.trim(),
      photoUrl: cleanPhoto,
      latitude: latitude,
      longitude: longitude,
      addressReference: addressReference.trim(),
      scheduledDate: scheduledDate,
      status: JobRequestStatus.abierta,
      bids: const [],
      createdAt: DateTime.now(),
    );

    _requests.insert(0, req);
    notifyListeners();
    _persistSafe(req);
    return req;
  }

  /// El prestador revisa la necesidad del cliente en el mapa y designa su precio + propuesta.
  JobBid? submitBid({
    required String requestId,
    required String providerId,
    required String providerName,
    required String providerPhone,
    required double providerRating,
    required bool providerIsVerified,
    required double proposedPrice,
    required String message,
    String estimatedArrival = 'Hoy',
    String availableTime = '',
  }) {
    final index = _requests.indexWhere((r) => r.id == requestId);
    if (index == -1) return null;
    final current = _requests[index];
    if (current.status != JobRequestStatus.abierta) return null;

    _seq++;
    final bid = JobBid(
      id: 'bid_${DateTime.now().microsecondsSinceEpoch}_$_seq',
      requestId: requestId,
      providerId: providerId,
      providerName: providerName,
      providerPhone: providerPhone,
      providerRating: providerRating,
      providerIsVerified: providerIsVerified,
      proposedPrice: proposedPrice,
      message: message.trim(),
      estimatedArrival: estimatedArrival.trim().isEmpty
          ? 'Hoy'
          : estimatedArrival.trim(),
      availableTime: availableTime.trim(),
      status: JobBidStatus.pendiente,
      createdAt: DateTime.now(),
    );

    // Si el mismo prestador reenvía una nueva oferta tras ser rechazada o actualiza su precio
    final updatedBids = [
      bid,
      ...current.bids.where((b) => b.providerId != providerId),
    ];

    final updated = current.copyWith(bids: updatedBids);
    _requests[index] = updated;
    notifyListeners();
    _persistSafe(updated);
    return bid;
  }

  /// El cliente deniega una cotización específica; la solicitud sigue ABIERTA en el mapa.
  JobBid? denyBid({
    required String requestId,
    required String bidId,
  }) {
    final index = _requests.indexWhere((r) => r.id == requestId);
    if (index == -1) return null;
    final current = _requests[index];

    JobBid? denied;
    final updatedBids = current.bids.map((b) {
      if (b.id == bidId) {
        denied = b.copyWith(status: JobBidStatus.rechazada);
        return denied!;
      }
      return b;
    }).toList();

    if (denied == null) return null;
    final updated = current.copyWith(bids: updatedBids);
    _requests[index] = updated;
    notifyListeners();
    _persistSafe(updated);
    return denied;
  }

  /// El cliente acepta la cotización elegida:
  /// 1. Marca la necesidad como `asignada` -> DESAPARECE del mapa de todos los prestadores.
  /// 2. Cierra automáticamente las demás propuestas pendientes.
  /// 3. Crea automáticamente la orden (`ServiceOrder`) en estado `enProgreso` con el precio del prestador.
  ServiceOrder? acceptBid({
    required String requestId,
    required String bidId,
    required OrdersProvider ordersProvider,
  }) {
    final index = _requests.indexWhere((r) => r.id == requestId);
    if (index == -1) return null;
    final current = _requests[index];
    if (current.status != JobRequestStatus.abierta) return null;

    JobBid? chosen;
    for (final b in current.bids) {
      if (b.id == bidId) {
        chosen = b;
        break;
      }
    }
    if (chosen == null) return null;

    final scheduleNote = chosen.availableTime.isNotEmpty
        ? '\nHorario disponible del técnico: ${chosen.availableTime}'
        : '';
    final locationNote = current.addressReference.isNotEmpty
        ? '\nUbicación exacta: ${current.addressReference} (${current.latitude.toStringAsFixed(5)}, ${current.longitude.toStringAsFixed(5)})'
        : '\nCoordenadas exactas: ${current.latitude.toStringAsFixed(5)}, ${current.longitude.toStringAsFixed(5)}';

    final createdOrder = ordersProvider.createAcceptedOrderFromBid(
      requestId: current.id,
      offerTitle: current.title,
      categoryName: current.categoryName,
      clientId: current.clientId,
      clientName: current.clientName,
      providerId: chosen.providerId,
      providerName: chosen.providerName,
      providerPhone: chosen.providerPhone,
      agreedPrice: chosen.proposedPrice,
      scheduledDate: current.scheduledDate,
      serviceSummary: '${current.description}$scheduleNote$locationNote',
      problemPhotoUrl: current.photoUrl,
      workLatitude: current.latitude,
      workLongitude: current.longitude,
      workAddressReference: current.addressReference,
    );

    final updatedBids = current.bids.map((b) {
      if (b.id == bidId) {
        return b.copyWith(status: JobBidStatus.aceptada);
      }
      if (b.status == JobBidStatus.pendiente) {
        return b.copyWith(status: JobBidStatus.cerrada);
      }
      return b;
    }).toList();

    final updated = current.copyWith(
      status: JobRequestStatus.asignada,
      acceptedBidId: bidId,
      linkedOrderId: createdOrder.id,
      bids: updatedBids,
    );

    _requests[index] = updated;
    notifyListeners();
    _persistSafe(updated);
    return createdOrder;
  }

  /// El cliente cancela su necesidad abierta y se retira inmediatamente del mapa.
  bool cancelRequest(String requestId) {
    final index = _requests.indexWhere((r) => r.id == requestId);
    if (index == -1) return false;
    final current = _requests[index];
    if (current.status != JobRequestStatus.abierta) return false;

    final updatedBids = current.bids.map((b) {
      if (b.status == JobBidStatus.pendiente) {
        return b.copyWith(status: JobBidStatus.cerrada);
      }
      return b;
    }).toList();

    final updated = current.copyWith(
      status: JobRequestStatus.cancelada,
      bids: updatedBids,
    );
    _requests[index] = updated;
    notifyListeners();
    _persistSafe(updated);
    return true;
  }

  void _persistSafe(JobRequest req) {
    try {
      FirestoreService().saveJobRequest(req).catchError((Object e) {
        debugPrint('[JobRequestsProvider] Error guardando en Firestore: $e');
      });
    } catch (e) {
      debugPrint('[JobRequestsProvider] Firestore no disponible al guardar: $e');
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
