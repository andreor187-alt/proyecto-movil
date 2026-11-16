import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../models/service_offer_model.dart';
import '../models/service_order_model.dart';
import '../models/category_model.dart';
import '../models/review_model.dart';
import '../models/report_model.dart';
import '../models/audit_log_model.dart';
import '../models/notification_model.dart';

class FirestoreService {
  static final FirestoreService _instance = FirestoreService._internal();
  factory FirestoreService() => _instance;
  FirestoreService._internal();

  FirebaseFirestore get _firestore {
    try {
      return FirebaseFirestore.instanceFor(app: Firebase.app(), databaseId: 'default');
    } catch (_) {
      return FirebaseFirestore.instance;
    }
  }

  // Collection references
  CollectionReference<Map<String, dynamic>> get usersCol =>
      _firestore.collection('users');

  CollectionReference<Map<String, dynamic>> get offersCol =>
      _firestore.collection('offers');

  CollectionReference<Map<String, dynamic>> get ordersCol =>
      _firestore.collection('orders');

  CollectionReference<Map<String, dynamic>> get categoriesCol =>
      _firestore.collection('categories');

  CollectionReference<Map<String, dynamic>> get reviewsCol =>
      _firestore.collection('reviews');

  CollectionReference<Map<String, dynamic>> get reportsCol =>
      _firestore.collection('reports');

  CollectionReference<Map<String, dynamic>> get auditLogsCol =>
      _firestore.collection('audit_logs');

  CollectionReference<Map<String, dynamic>> get notificationsCol =>
      _firestore.collection('notifications');

  // ==========================================
  // TEST CONNECTION
  // ==========================================
  Future<Map<String, dynamic>> testConnection() async {
    try {
      final docRef = _firestore.collection('test_conexion').doc('diagnostico_riobamba');
      final data = {
        'mensaje': '¡Conexión exitosa desde FleaMarket Riobamba!',
        'fecha': DateTime.now().toIso8601String(),
        'estado': 'OPERATIVO',
        'institucion': 'ESPOCH - Computación Móvil',
        'timestamp': FieldValue.serverTimestamp(),
      };
      await docRef.set(data);
      final doc = await docRef.get();
      if (doc.exists) {
        return {
          'success': true,
          'id': doc.id,
          'data': doc.data(),
        };
      }
      return {'success': false, 'error': 'Documento no encontrado tras guardar'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  // ==========================================
  // SEED INITIAL DATA (Auto-populate if empty)
  // ==========================================
  Future<void> seedInitialDataIfEmpty({
    required List<ServiceCategory> defaultCategories,
    required List<ServiceOffer> defaultOffers,
  }) async {
    try {
      // 1. Categories
      final catSnap = await categoriesCol.limit(1).get();
      if (catSnap.docs.isEmpty) {
        final batch = _firestore.batch();
        for (final cat in defaultCategories) {
          batch.set(categoriesCol.doc(cat.id), cat.toJson());
        }
        await batch.commit();
        debugPrint('[FirestoreService] Categorías iniciales sembradas.');
      }

      // 2. Offers
      final offerSnap = await offersCol.limit(1).get();
      if (offerSnap.docs.isEmpty) {
        final batch = _firestore.batch();
        for (final offer in defaultOffers) {
          batch.set(offersCol.doc(offer.id), offer.toJson());
        }
        await batch.commit();
        debugPrint('[FirestoreService] Ofertas iniciales de Riobamba sembradas.');
      }
    } catch (e) {
      debugPrint('[FirestoreService] Error al sembrar datos iniciales: $e');
    }
  }

  // ==========================================
  // USERS
  // ==========================================
  Stream<List<UserModel>> streamUsers() {
    return usersCol.snapshots().map((snap) =>
        snap.docs.map((d) => UserModel.fromJson(d.data())).toList());
  }

  Future<void> saveUser(UserModel user) async {
    await usersCol.doc(user.id).set(user.toJson(), SetOptions(merge: true));
  }

  Future<UserModel?> getUser(String id) async {
    final doc = await usersCol.doc(id).get();
    if (doc.exists && doc.data() != null) {
      return UserModel.fromJson(doc.data()!);
    }
    return null;
  }

  // ==========================================
  // OFFERS
  // ==========================================
  Stream<List<ServiceOffer>> streamOffers() {
    return offersCol.snapshots().map((snap) =>
        snap.docs.map((d) => ServiceOffer.fromJson(d.data())).toList());
  }

  Future<void> saveOffer(ServiceOffer offer) async {
    await offersCol.doc(offer.id).set(offer.toJson(), SetOptions(merge: true));
  }

  Future<void> deleteOffer(String offerId) async {
    await offersCol.doc(offerId).delete();
  }

  // ==========================================
  // ORDERS & QR CONFORMITY
  // ==========================================
  Stream<List<ServiceOrder>> streamOrders() {
    return ordersCol.snapshots().map((snap) =>
        snap.docs.map((d) => ServiceOrder.fromJson(d.data())).toList());
  }

  Future<void> saveOrder(ServiceOrder order) async {
    await ordersCol.doc(order.id).set(order.toJson(), SetOptions(merge: true));
  }

  Future<void> updateOrderStatus(String orderId, ServiceOrderStatus status) async {
    await ordersCol.doc(orderId).update({'status': status.name});
  }

  Future<void> validateOrderQr(String orderId) async {
    await ordersCol.doc(orderId).update({
      'isQrValidated': true,
      'status': ServiceOrderStatus.completado.name,
      'completedAt': DateTime.now().toIso8601String(),
    });
  }

  // ==========================================
  // REVIEWS
  // ==========================================
  Stream<List<ReviewModel>> streamReviews() {
    return reviewsCol.snapshots().map((snap) =>
        snap.docs.map((d) => ReviewModel.fromJson(d.data())).toList());
  }

  Future<void> saveReview(ReviewModel review) async {
    await reviewsCol.doc(review.id).set(review.toJson());
    // Mark order as reviewed
    await ordersCol.doc(review.orderId).update({'clientReviewed': true});
  }

  // ==========================================
  // CATEGORIES
  // ==========================================
  Stream<List<ServiceCategory>> streamCategories() {
    return categoriesCol.snapshots().map((snap) =>
        snap.docs.map((d) => ServiceCategory.fromJson(d.data())).toList());
  }

  Future<void> saveCategory(ServiceCategory category) async {
    await categoriesCol.doc(category.id).set(category.toJson(), SetOptions(merge: true));
  }

  // ==========================================
  // REPORTS
  // ==========================================
  Stream<List<ReportModel>> streamReports() {
    return reportsCol.snapshots().map((snap) =>
        snap.docs.map((d) => ReportModel.fromJson(d.data())).toList());
  }

  Future<void> saveReport(ReportModel report) async {
    await reportsCol.doc(report.id).set(report.toJson());
  }

  Future<void> updateReportStatus(String reportId, ReportStatus status) async {
    await reportsCol.doc(reportId).update({'status': status.name});
  }

  // ==========================================
  // AUDIT LOGS
  // ==========================================
  Stream<List<AuditLogModel>> streamAuditLogs() {
    return auditLogsCol.orderBy('timestamp', descending: true).snapshots().map((snap) =>
        snap.docs.map((d) => AuditLogModel.fromJson(d.data())).toList());
  }

  Future<void> logAudit(AuditLogModel log) async {
    await auditLogsCol.doc(log.id).set(log.toJson());
  }

  // ==========================================
  // NOTIFICATIONS
  // ==========================================
  Stream<List<NotificationModel>> streamNotifications() {
    return notificationsCol.orderBy('createdAt', descending: true).snapshots().map((snap) =>
        snap.docs.map((d) => NotificationModel.fromJson(d.data())).toList());
  }

  Future<void> saveNotification(NotificationModel notif) async {
    await notificationsCol.doc(notif.id).set(notif.toJson(), SetOptions(merge: true));
  }

  Future<void> markNotificationAsRead(String notifId) async {
    await notificationsCol.doc(notifId).update({'isRead': true});
  }

  Future<void> markAllNotificationsAsRead(String userId) async {
    try {
      final snap = await notificationsCol
          .where('targetUserId', whereIn: ['all', userId])
          .where('isRead', isEqualTo: false)
          .get();
      final batch = _firestore.batch();
      for (final doc in snap.docs) {
        batch.update(doc.reference, {'isRead': true});
      }
      await batch.commit();
    } catch (e) {
      debugPrint('[FirestoreService] Error al marcar leídas: $e');
    }
  }
}
