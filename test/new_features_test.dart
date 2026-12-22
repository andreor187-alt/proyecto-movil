import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flea_market/core/utils/ecuador_cedula_validator.dart';
import 'package:flea_market/core/utils/notification_router.dart';
import 'package:flea_market/core/utils/password_validator.dart';
import 'package:flea_market/core/utils/provider_ranking_helper.dart';
import 'package:flea_market/models/category_suggestion_model.dart';
import 'package:flea_market/models/job_request_model.dart';
import 'package:flea_market/models/notification_model.dart';
import 'package:flea_market/models/review_model.dart';
import 'package:flea_market/models/security_event_model.dart';
import 'package:flea_market/models/service_order_model.dart';
import 'package:flea_market/models/user_model.dart';
import 'package:flea_market/providers/admin_provider.dart';
import 'package:flea_market/providers/auth_provider.dart';
import 'package:flea_market/providers/categories_provider.dart';
import 'package:flea_market/providers/job_requests_provider.dart';
import 'package:flea_market/providers/notifications_provider.dart';
import 'package:flea_market/providers/offers_provider.dart';
import 'package:flea_market/providers/orders_provider.dart';
import 'package:flea_market/providers/theme_provider.dart';
import 'package:flea_market/services/app_update_service.dart';
import 'package:flea_market/services/content_moderation_service.dart';
import 'package:flea_market/services/data_encryption_service.dart';
import 'package:flea_market/services/fraud_detection_service.dart';
import 'package:flea_market/services/qr_receipt_pdf_service.dart';
import 'package:flea_market/widgets/provider_earnings_card.dart';

void main() {
  group('EcuadorCedulaValidator (Algoritmo Módulo 10)', () {
    test('valida cédula ecuatoriana correcta de Chimborazo (06)', () {
      // 060412345 -> 0*2=0, 6*1=6, 0*2=0, 4*1=4, 1*2=2, 2*1=2, 3*2=6, 4*1=4, 5*2=10->1 => sum=25 => verifier=5
      final res = EcuadorCedulaValidator.validate('0604123455');
      expect(res.isValid, isTrue);
      expect(res.provinceName, equals('Chimborazo'));
    });

    test('rechaza dígito verificador incorrecto', () {
      final res = EcuadorCedulaValidator.validate('0604123456');
      expect(res.isValid, isFalse);
    });

    test('rechaza provincia inválida o tercer dígito >= 6', () {
      expect(EcuadorCedulaValidator.validate('9904123455').isValid, isFalse);
      expect(EcuadorCedulaValidator.validate('0664123455').isValid, isFalse);
      expect(EcuadorCedulaValidator.validate('12345').isValid, isFalse);
    });
  });

  group('QrReceiptPdfService', () {
    test('genera bytes PDF válidos con cabecera %PDF', () async {
      final order = ServiceOrder(
        id: 'ord_qr_test',
        offerId: 'offer_01',
        offerTitle: 'Instalación eléctrica residencial',
        categoryName: 'Electricidad y Redes',
        clientId: 'cli_1',
        clientName: 'Ana López',
        providerId: 'prov_1',
        providerName: 'Mateo Yucta',
        providerPhone: '0998123456',
        agreedPrice: 30.0,
        status: ServiceOrderStatus.completado,
        qrVerificationCode: 'FM-VAL-987654',
        serviceSummary: 'Cambio de 2 tomacorrientes y revisión de tablero en cocina.',
        problemPhotoUrl: 'data:image/jpeg;base64,/9j/4AAQSkZJRg==',
        createdAt: DateTime(2026, 12, 8, 10, 0),
        scheduledDate: DateTime(2026, 12, 8, 14, 0),
        completedAt: DateTime(2026, 12, 8, 16, 30),
      );

      final roundTrip = ServiceOrder.fromJson(order.toJson());
      expect(
        roundTrip.serviceSummary,
        equals('Cambio de 2 tomacorrientes y revisión de tablero en cocina.'),
      );
      expect(
        roundTrip.problemPhotoUrl,
        equals('data:image/jpeg;base64,/9j/4AAQSkZJRg=='),
      );

      final review = ReviewModel(
        id: 'rev_qr_test',
        orderId: order.id,
        offerTitle: order.offerTitle,
        clientId: order.clientId,
        clientName: order.clientName,
        providerId: order.providerId,
        rating: 5.0,
        comment: 'Excelente trabajo, puntual y muy prolijo en la instalación.',
        createdAt: DateTime(2026, 12, 8, 16, 45),
      );

      final logoFile = File('assets/images/logo_escudo_sin_fondo.png');
      final logoBytes = logoFile.existsSync() ? await logoFile.readAsBytes() : null;

      final bytes = await QrReceiptPdfService().generateReceiptBytes(
        order,
        review: review,
        logoBytes: logoBytes,
      );
      expect(bytes.length, greaterThan(1000));
      expect(String.fromCharCodes(bytes.take(4)), equals('%PDF'));

      // También verifica que funcione sin reseña ni logo (fallback limpio)
      final bytesWithoutReview =
          await QrReceiptPdfService().generateReceiptBytes(order);
      expect(bytesWithoutReview.length, greaterThan(500));
      expect(String.fromCharCodes(bytesWithoutReview.take(4)), equals('%PDF'));
    });
  });

  group('OffersProvider favoritos y ThemeProvider', () {
    test('toggleFavorite y filtro onlyFavorites funcionan correctamente', () {
      final offersProv = OffersProvider();
      final firstId = offersProv.activeOffers.first.id;
      expect(offersProv.isFavorite(firstId), isFalse);

      offersProv.toggleFavorite(firstId);
      expect(offersProv.isFavorite(firstId), isTrue);
      expect(offersProv.favoritesCount, equals(1));

      offersProv.setOnlyFavorites(true);
      expect(offersProv.filteredOffers.length, equals(1));
      expect(offersProv.filteredOffers.first.id, equals(firstId));

      offersProv.toggleFavorite(firstId);
      expect(offersProv.filteredOffers, isEmpty);
    });

    test('UserModel persiste favoriteOfferIds y syncFavoritesForUser aísla por cuenta', () {
      final userA = UserModel(
        id: 'u_a',
        name: 'Cliente A',
        email: 'a@riobamba.ec',
        phone: '0991111111',
        role: UserRole.cliente,
        favoriteOfferIds: const ['offer_01', 'offer_02'],
        createdAt: DateTime(2026, 12, 9),
      );
      final restored = UserModel.fromJson(userA.toJson());
      expect(restored.favoriteOfferIds, equals(['offer_01', 'offer_02']));

      final offersProv = OffersProvider();
      offersProv.syncFavoritesForUser(restored.favoriteOfferIds, userId: 'u_a');
      expect(offersProv.isFavorite('offer_01'), isTrue);
      expect(offersProv.favoritesCount, equals(2));

      // Al cambiar a otra cuenta sin favoritos, se aíslan correctamente
      offersProv.syncFavoritesForUser(const [], userId: 'u_b');
      expect(offersProv.isFavorite('offer_01'), isFalse);
      expect(offersProv.favoritesCount, equals(0));
    });

    test('ThemeProvider alterna modo oscuro y completa onboarding', () {
      final themeProv = ThemeProvider();
      expect(themeProv.themeMode, equals(ThemeMode.light));
      expect(themeProv.hasSeenOnboarding, isFalse);

      themeProv.toggleDarkMode(true);
      expect(themeProv.themeMode, equals(ThemeMode.dark));
      expect(themeProv.isDarkMode, isTrue);

      themeProv.completeOnboarding();
      expect(themeProv.hasSeenOnboarding, isTrue);
    });
  });

  group('NotificationRouter.findMatchingOrder', () {
    test('resuelve exactamente por relatedId, por título legado, y devuelve null si no coincide', () {
      final ordersProv = OrdersProvider();
      final ord1 = ordersProv.requestService(
        offerId: 'o1',
        offerTitle: 'Instalación de luminarias LED',
        categoryName: 'Electricidad',
        clientId: 'cli_1',
        clientName: 'Ana',
        providerId: 'prov_1',
        providerName: 'Mateo',
        providerPhone: '0991111111',
        agreedPrice: 20,
        scheduledDate: DateTime(2026, 12, 10),
      );
      final ord2 = ordersProv.requestService(
        offerId: 'o2',
        offerTitle: 'Destape urgente de cañerías',
        categoryName: 'Plomería',
        clientId: 'cli_1',
        clientName: 'Ana',
        providerId: 'prov_1',
        providerName: 'Mateo',
        providerPhone: '0991111111',
        agreedPrice: 35,
        scheduledDate: DateTime(2026, 12, 11),
      );
      final userOrders = ordersProv.getOrdersByClient('cli_1');

      // 1. Exacto por relatedId -> debe devolver ord1 aunque ord2 esté primero en la lista
      final nExact = NotificationModel(
        id: 'n1',
        title: 'Nuevo mensaje de Mateo',
        message: 'Hola, ya voy',
        type: 'chat',
        relatedId: ord1.id,
        createdAt: DateTime(2026, 12, 9),
      );
      final resExact = NotificationRouter.findMatchingOrder(
        notification: nExact,
        userOrders: userOrders,
        ordersProvider: ordersProv,
      );
      expect(resExact?.id, equals(ord1.id));

      // 2. Notificación antigua sin relatedId -> coincide por offerTitle
      final nLegacy = NotificationModel(
        id: 'n2',
        title: '¡Solicitud Aceptada!',
        message: 'Mateo aceptó "Destape urgente de cañerías".',
        type: 'order',
        createdAt: DateTime(2026, 12, 9),
      );
      final resLegacy = NotificationRouter.findMatchingOrder(
        notification: nLegacy,
        userOrders: userOrders,
        ordersProvider: ordersProv,
      );
      expect(resLegacy?.id, equals(ord2.id));

      // 3. Notificación sin relación -> null (nunca una orden aleatoria)
      final nUnrelated = NotificationModel(
        id: 'n3',
        title: 'Comunicado de Riobamba',
        message: 'Mantenimiento programado del sistema.',
        type: 'system',
        createdAt: DateTime(2026, 12, 9),
      );
      final resNone = NotificationRouter.findMatchingOrder(
        notification: nUnrelated,
        userOrders: userOrders,
        ordersProvider: ordersProv,
      );
      expect(resNone, isNull);
    });
  });

  group('ProviderEarningsStats (Resumen de ingresos del prestador)', () {
    test('calcula ingresos del mes, acumulado histórico y completados vs cancelados', () {
      final now = DateTime(2026, 12, 9);
      ServiceOrder mkOrder({
        required String id,
        required double price,
        required ServiceOrderStatus status,
        required DateTime createdAt,
        DateTime? completedAt,
      }) {
        return ServiceOrder(
          id: id,
          offerId: 'o1',
          offerTitle: 'Servicio $id',
          categoryName: 'Plomería',
          clientId: 'c1',
          clientName: 'Cliente',
          providerId: 'p1',
          providerName: 'Técnico',
          providerPhone: '0991111111',
          agreedPrice: price,
          scheduledDate: createdAt,
          status: status,
          qrVerificationCode: 'FM-$id',
          createdAt: createdAt,
          completedAt: completedAt,
        );
      }

      final orders = [
        // 2 completados en diciembre 2026 -> $55
        mkOrder(
          id: '1',
          price: 25,
          status: ServiceOrderStatus.completado,
          createdAt: DateTime(2026, 12, 2),
          completedAt: DateTime(2026, 12, 3),
        ),
        mkOrder(
          id: '2',
          price: 30,
          status: ServiceOrderStatus.completado,
          createdAt: DateTime(2026, 12, 8),
          completedAt: DateTime(2026, 12, 8),
        ),
        // 1 completado el mes pasado -> suma al total ($95) pero NO al mes actual
        mkOrder(
          id: '3',
          price: 40,
          status: ServiceOrderStatus.completado,
          createdAt: DateTime(2026, 11, 20),
          completedAt: DateTime(2026, 11, 21),
        ),
        // 1 cancelado -> no suma dinero, afecta completados vs cancelados (3 / 4 = 75%)
        mkOrder(
          id: '4',
          price: 50,
          status: ServiceOrderStatus.cancelado,
          createdAt: DateTime(2026, 12, 5),
        ),
        // 1 en progreso -> suma a inProgressRevenue ($20)
        mkOrder(
          id: '5',
          price: 20,
          status: ServiceOrderStatus.enProgreso,
          createdAt: DateTime(2026, 12, 9),
        ),
      ];

      final stats = ProviderEarningsStats.fromOrders(orders, now: now);
      expect(stats.monthLabel, equals('Diciembre'));
      expect(stats.monthlyRevenue, equals(55.0));
      expect(stats.monthlyCompletedCount, equals(2));
      expect(stats.totalRevenue, equals(95.0));
      expect(stats.inProgressRevenue, equals(20.0));
      expect(stats.completedCount, equals(3));
      expect(stats.cancelledCount, equals(1));
      expect(stats.activeCount, equals(1));
      expect(stats.completionRate, equals(0.75));
    });
  });

  group('JobRequestsProvider (Necesidades en mapa estilo inDrive)', () {
    test('serializa ubicación exacta, permite cotizar/denegar y desaparece del mapa al aceptar', () {
      final jobProv = JobRequestsProvider();
      final ordersProv = OrdersProvider();

      // 1. Cliente publica necesidad con ubicación GPS exacta (sin precio)
      final created = jobProv.publishRequest(
        clientId: 'cli_indrive',
        clientName: 'Ana Torres',
        clientPhone: '0991112233',
        categoryId: 'cat_plomeria',
        categoryName: 'Plomería y Tuberías',
        title: 'Fuga de agua en ducha',
        description: 'Gotea el cabezal y la llave de paso del segundo piso.',
        latitude: -1.663512,
        longitude: -78.654689,
        addressReference: 'Av. Daniel León Borja y España, casa 2 pisos',
        scheduledDate: DateTime(2026, 12, 12, 10, 0),
        photoUrl: 'data:image/jpeg;base64,/9j/4AAQSkZJRg==',
      );

      // Verifica serialización ida y vuelta (coordenadas exactas + campos)
      final roundTrip = JobRequest.fromJson(created.toJson());
      expect(roundTrip.latitude, closeTo(-1.663512, 0.000001));
      expect(roundTrip.longitude, closeTo(-78.654689, 0.000001));
      expect(roundTrip.addressReference, contains('Daniel León Borja'));
      expect(roundTrip.photoUrl, isNotNull);

      // Aparece inmediatamente en el mapa (openRequests)
      expect(jobProv.openRequests.any((r) => r.id == created.id), isTrue);

      // 2. Dos prestadores designan su precio y envían cotización
      final bid1 = jobProv.submitBid(
        requestId: created.id,
        providerId: 'prov_a',
        providerName: 'Carlos Méndez',
        providerPhone: '0987654321',
        providerRating: 4.8,
        providerIsVerified: true,
        proposedPrice: 28.0,
        estimatedArrival: 'En 40 min',
        message: 'Incluye teflón y revisión.',
      );
      final bid2 = jobProv.submitBid(
        requestId: created.id,
        providerId: 'prov_b',
        providerName: 'Luis Paredes',
        providerPhone: '0998887766',
        providerRating: 4.9,
        providerIsVerified: true,
        proposedPrice: 22.0,
        estimatedArrival: 'Hoy en 25 min',
        message: 'Llevo repuesto original.',
      );
      expect(bid1, isNotNull);
      expect(bid2, isNotNull);

      // 3. Cliente deniega bid1 -> solicitud SIGUE abierta en el mapa
      final deniedBid = jobProv.denyBid(
        requestId: created.id,
        bidId: bid1!.id,
      );
      expect(deniedBid, isNotNull);
      expect(deniedBid!.status, equals(JobBidStatus.rechazada));
      expect(jobProv.openRequests.any((r) => r.id == created.id), isTrue);
      expect(
        jobProv
            .getRequestById(created.id)!
            .bids
            .firstWhere((b) => b.id == bid1.id)
            .status,
        equals(JobBidStatus.rechazada),
      );

      // 4. Cliente acepta bid2 ($22) -> desaparece del mapa y se crea orden enProgreso
      final linkedOrder = jobProv.acceptBid(
        requestId: created.id,
        bidId: bid2!.id,
        ordersProvider: ordersProv,
      );
      expect(linkedOrder, isNotNull);

      // Desapareció de openRequests (ya no se muestra en el mapa)
      expect(jobProv.openRequests.any((r) => r.id == created.id), isFalse);
      expect(
        jobProv.getRequestById(created.id)!.status,
        equals(JobRequestStatus.asignada),
      );

      // La orden creada tiene el precio del prestador y el estado enProgreso
      expect(linkedOrder!.agreedPrice, equals(22.0));
      expect(linkedOrder.status, equals(ServiceOrderStatus.enProgreso));
      expect(linkedOrder.serviceSummary, contains('Daniel León Borja'));
      expect(linkedOrder.problemPhotoUrl, equals(created.photoUrl));
      expect(ordersProv.getOrderById(linkedOrder.id), isNotNull);
      expect(linkedOrder.hasWorkLocation, isTrue);
      expect(linkedOrder.workLatitude, closeTo(-1.663512, 0.000001));
    });
  });

  group('Seguridad QR por trabajo, reseña única, chat silencioso y ubicación acordada', () {
    test('QR solo valida el trabajo correspondiente en estado enProgreso y no otro trabajo', () async {
      final ordersProv = OrdersProvider();
      final ordA = ordersProv.requestService(
        offerId: 'o_a',
        offerTitle: 'Trabajo A',
        categoryName: 'Plomería',
        clientId: 'cli_qr',
        clientName: 'Cliente QR',
        providerId: 'prov_qr',
        providerName: 'Técnico QR',
        providerPhone: '0991111111',
        agreedPrice: 20,
        scheduledDate: DateTime(2026, 12, 15),
        workLatitude: -1.6641,
        workLongitude: -78.6552,
        workAddressReference: 'Av. Unidad Nacional y 10 de Agosto',
      );
      final ordB = ordersProv.requestService(
        offerId: 'o_b',
        offerTitle: 'Trabajo B',
        categoryName: 'Electricidad',
        clientId: 'cli_qr',
        clientName: 'Cliente QR',
        providerId: 'prov_qr',
        providerName: 'Técnico QR',
        providerPhone: '0991111111',
        agreedPrice: 30,
        scheduledDate: DateTime(2026, 12, 15),
      );

      // Verifica serialización de ubicación compartida del trabajo
      final roundTripA = ServiceOrder.fromJson(ordA.toJson());
      expect(roundTripA.hasWorkLocation, isTrue);
      expect(roundTripA.workAddressReference, contains('Unidad Nacional'));

      // Mientras está pendiente, el QR NO debe validarse
      expect(
        ordersProv.validateOrderQrCode(
          ordA.qrVerificationCode,
          expectedOrderId: ordA.id,
          clientId: 'cli_qr',
        ),
        isFalse,
      );

      await ordersProv.acceptOrder(orderId: ordA.id, providerName: 'Técnico QR');
      await ordersProv.acceptOrder(orderId: ordB.id, providerName: 'Técnico QR');

      // Escanear el QR del Trabajo B al validar el Trabajo A DEBE ser rechazado
      expect(
        ordersProv.validateOrderQrCode(
          ordB.qrVerificationCode,
          expectedOrderId: ordA.id,
          clientId: 'cli_qr',
        ),
        isFalse,
      );
      expect(ordersProv.getOrderById(ordB.id)!.isQrValidated, isFalse);

      // Escanear el QR del Trabajo A con otro cliente DEBE ser rechazado
      expect(
        ordersProv.validateOrderQrCode(
          ordA.qrVerificationCode,
          expectedOrderId: ordA.id,
          clientId: 'otro_cliente',
        ),
        isFalse,
      );

      // Escanear el QR exacto del Trabajo A con su cliente DEBE validar SOLO el Trabajo A
      expect(
        ordersProv.validateOrderQrCode(
          ordA.qrVerificationCode,
          expectedOrderId: ordA.id,
          clientId: 'cli_qr',
        ),
        isTrue,
      );
      expect(ordersProv.getOrderById(ordA.id)!.status, equals(ServiceOrderStatus.completado));
      expect(ordersProv.getOrderById(ordB.id)!.status, equals(ServiceOrderStatus.enProgreso));

      // Calificación idempotente: primera vez guarda, segunda vez evita duplicado
      final firstReview = ordersProv.addReview(
        orderId: ordA.id,
        clientId: 'cli_qr',
        clientName: 'Cliente QR',
        providerId: 'prov_qr',
        offerTitle: ordA.offerTitle,
        rating: 5.0,
        comment: 'Excelente servicio.',
      );
      expect(firstReview, isTrue);
      expect(ordersProv.hasReviewForOrder(ordA.id), isTrue);

      final secondReview = ordersProv.addReview(
        orderId: ordA.id,
        clientId: 'cli_qr',
        clientName: 'Cliente QR',
        providerId: 'prov_qr',
        offerTitle: ordA.offerTitle,
        rating: 4.0,
        comment: 'Duplicado.',
      );
      expect(secondReview, isFalse);
      expect(
        ordersProv.getReviewsForProvider('prov_qr').where((r) => r.orderId == ordA.id).length,
        equals(1),
      );
    });

    test('NotificationsProvider suprime notificaciones de chat mientras el usuario está en ese chat', () {
      final notifProv = NotificationsProvider();
      notifProv.setActiveChatOrder(orderId: 'ord_chat_1', userId: 'u_target');

      // Notificación del chat abierto -> debe suprimirse
      notifProv.addNotification(
        targetUserId: 'u_target',
        title: 'Nuevo mensaje de Técnico',
        message: 'Ya estoy afuera',
        type: 'chat',
        relatedId: 'ord_chat_1',
      );
      expect(notifProv.getUnreadCount('u_target'), equals(0));

      // Notificación de OTRO chat distinto -> SÍ debe llegar
      notifProv.addNotification(
        targetUserId: 'u_target',
        title: 'Nuevo mensaje de Otro',
        message: 'Hola',
        type: 'chat',
        relatedId: 'ord_chat_2',
      );
      expect(notifProv.getUnreadCount('u_target'), equals(1));

      // Al salir del chat, las nuevas notificaciones de ord_chat_1 vuelven a llegar
      notifProv.clearActiveChatOrder('ord_chat_1');
      notifProv.addNotification(
        targetUserId: 'u_target',
        title: 'Nuevo mensaje de Técnico',
        message: 'Gracias!',
        type: 'chat',
        relatedId: 'ord_chat_1',
      );
      expect(notifProv.getUnreadCount('u_target'), equals(2));
    });

    test('ContentModerationService aprueba oficios válidos y bloquea contenido ofensivo, ilegal o spam', () {
      final mod = ContentModerationService();

      final ok = mod.evaluateLocally(
        title: 'Reparación de tablero eléctrico residencial',
        description: 'Cambio de breakers y revisión de cortocircuitos en sector ESPOCH.',
      );
      expect(ok.approved, isTrue);

      final profanity = mod.evaluateLocally(
        title: 'Servicio técnico',
        description: 'No sean p.u.t.o.s y paguen rápido',
      );
      expect(profanity.approved, isFalse);
      expect(profanity.category, equals('ofensivo'));

      final illegal = mod.evaluateLocally(
        title: 'Venta de dr0g4s a domicilio',
        description: 'Entrega rápida en Riobamba',
      );
      expect(illegal.approved, isFalse);
      expect(illegal.category, equals('ilegal'));

      final spam = mod.evaluateLocally(
        title: 'Gana dinero facil desde casa',
        description: 'Entra ya a bit.ly/promo123',
      );
      expect(spam.approved, isFalse);
      expect(spam.category, equals('spam'));
    });

    test('JobBid guarda hora disponible y recordatorio QR no duplica en el mismo día', () async {
      final jobProv = JobRequestsProvider();
      final ordersProv = OrdersProvider();
      final notifProv = NotificationsProvider();

      final req = jobProv.publishRequest(
        clientId: 'cli_hora',
        clientName: 'María Pérez',
        categoryId: 'cat_elec',
        categoryName: 'Electricidad',
        title: 'Instalar lámpara de sala',
        description: 'Necesito instalar una lámpara LED en techo de yeso.',
        latitude: -1.663,
        longitude: -78.654,
        scheduledDate: DateTime(2026, 12, 16),
      );

      final bid = jobProv.submitBid(
        requestId: req.id,
        providerId: 'prov_hora',
        providerName: 'Pedro Salas',
        providerPhone: '0992223344',
        providerRating: 4.9,
        providerIsVerified: true,
        proposedPrice: 18,
        message: 'Llevo escalera y taladro.',
        estimatedArrival: 'En 30 min',
        availableTime: '15:30',
      );
      expect(bid?.availableTime, equals('15:30'));
      expect(JobBid.fromJson(bid!.toJson()).availableTime, equals('15:30'));

      final order = jobProv.acceptBid(
        requestId: req.id,
        bidId: bid.id,
        ordersProvider: ordersProv,
      )!;
      expect(order.serviceSummary, contains('15:30'));

      await ordersProv.markOrderReadyForQr(order.id);
      expect(ordersProv.getOrderById(order.id)!.isReadyForQr, isTrue);

      notifProv.sendQrValidationReminderIfNeeded(
        clientId: 'cli_hora',
        orderId: order.id,
        offerTitle: order.offerTitle,
        providerName: order.providerName,
      );
      // Segunda llamada el mismo día NO debe duplicar la notificación
      notifProv.sendQrValidationReminderIfNeeded(
        clientId: 'cli_hora',
        orderId: order.id,
        offerTitle: order.offerTitle,
        providerName: order.providerName,
      );
      expect(notifProv.getUnreadCount('cli_hora'), equals(1));
    });
  });

  group('ProviderRankingHelper (Ranking de mejores prestadores)', () {
    test('ordena por confiabilidad ponderada, excluye suspendidos y asigna medallas Top 3', () {
      final now = DateTime(2026, 12, 14);
      final users = [
        UserModel(
          id: 'p_nuevo',
          name: 'Nuevo Sin Reseñas',
          email: 'n@rio.ec',
          phone: '0990000001',
          role: UserRole.prestador,
          rating: 5.0,
          reviewsCount: 0,
          createdAt: now,
        ),
        UserModel(
          id: 'p_top1',
          name: 'Mateo Top',
          email: 'm@rio.ec',
          phone: '0990000002',
          role: UserRole.prestador,
          rating: 4.9,
          reviewsCount: 3,
          identityStatus: IdentityStatus.verificado,
          createdAt: now,
        ),
        UserModel(
          id: 'p_top2',
          name: 'Carlos Plata',
          email: 'c@rio.ec',
          phone: '0990000003',
          role: UserRole.prestador,
          rating: 4.6,
          reviewsCount: 2,
          identityStatus: IdentityStatus.verificado,
          createdAt: now,
        ),
        UserModel(
          id: 'p_susp',
          name: 'Suspendido',
          email: 's@rio.ec',
          phone: '0990000004',
          role: UserRole.prestador,
          rating: 5.0,
          isSuspended: true,
          createdAt: now,
        ),
      ];

      final reviews = [
        ReviewModel(
          id: 'r1',
          orderId: 'o1',
          offerTitle: 'Tablero',
          clientId: 'c1',
          clientName: 'Ana',
          providerId: 'p_top1',
          rating: 5.0,
          comment: 'Excelente',
          createdAt: now,
        ),
        ReviewModel(
          id: 'r2',
          orderId: 'o2',
          offerTitle: 'Luces',
          clientId: 'c2',
          clientName: 'Luis',
          providerId: 'p_top1',
          rating: 4.9,
          comment: 'Muy bueno',
          createdAt: now,
        ),
        ReviewModel(
          id: 'r3',
          orderId: 'o3',
          offerTitle: 'Tubería',
          clientId: 'c1',
          clientName: 'Ana',
          providerId: 'p_top2',
          rating: 4.6,
          comment: 'Puntual',
          createdAt: now,
        ),
      ];

      final orders = [
        ServiceOrder(
          id: 'o1',
          offerId: 'of1',
          offerTitle: 'Tablero',
          categoryName: 'Electricidad',
          clientId: 'c1',
          clientName: 'Ana',
          providerId: 'p_top1',
          providerName: 'Mateo Top',
          providerPhone: '0990000002',
          agreedPrice: 25,
          scheduledDate: now,
          status: ServiceOrderStatus.completado,
          qrVerificationCode: 'QR-1',
          isQrValidated: true,
          createdAt: now,
        ),
      ];

      final ranking = ProviderRankingHelper.buildRanking(
        users: users,
        reviews: reviews,
        orders: orders,
        offers: const [],
      );

      // Excluye al suspendido -> quedan 3 prestadores
      expect(ranking.length, equals(3));
      expect(ranking.any((e) => e.provider.id == 'p_susp'), isFalse);

      // El técnico verificado con reseñas reales + QR queda #1 sobre el nuevo sin reseñas
      expect(ranking[0].provider.id, equals('p_top1'));
      expect(ranking[0].rank, equals(1));
      expect(ranking[0].tier, equals(RankingBadgeTier.oro));
      expect(ranking[1].provider.id, equals('p_top2'));
      expect(ranking[1].tier, equals(RankingBadgeTier.plata));
      expect(ranking[2].provider.id, equals('p_nuevo'));
      expect(ranking[2].tier, equals(RankingBadgeTier.bronce));
    });
  });

  group('Liquidación real en QR, materiales e ingresos reales', () {
    test('saveOrderFinalSettlement, validación QR, ingresos y PDF usan precio real', () async {
      final ordersProv = OrdersProvider();
      final order = ordersProv.requestService(
        offerId: 'offer_plomeria',
        offerTitle: 'Reparación de fuga de agua',
        categoryName: 'Plomería',
        clientId: 'cli_mat',
        clientName: 'María López',
        providerId: 'prov_mat',
        providerName: 'Carlos Méndez',
        providerPhone: '0991112233',
        agreedPrice: 15.0, // Tarifa mínima referencial
        scheduledDate: DateTime.now(),
      );
      await ordersProv.acceptOrder(
        orderId: order.id,
        providerName: 'Carlos Méndez',
      );

      // 1. Prestador liquida precio real con materiales incluidos
      final settled = await ordersProv.saveOrderFinalSettlement(
        orderId: order.id,
        laborPrice: 20.0,
        materialsMode: MaterialsResponsibility.provider,
        materialsCost: 12.5,
        materialsDetail: '1 llave de paso, cinta teflón',
      );
      expect(settled, isNotNull);
      expect(settled!.effectivePrice, equals(32.5));
      expect(settled.effectiveLaborPrice, equals(20.0));
      expect(settled.effectiveMaterialsCost, equals(12.5));
      expect(settled.materialsMode, equals(MaterialsResponsibility.provider));
      expect(settled.isReadyForQr, isTrue);

      // 2. Cliente escanea QR -> findOrderMatchingQr encuentra la orden con su desglose
      final matched = ordersProv.findOrderMatchingQr(
        order.qrVerificationCode,
        expectedOrderId: order.id,
        clientId: 'cli_mat',
      );
      expect(matched, isNotNull);
      expect(matched!.effectivePrice, equals(32.5));

      // 3. Cliente confirma el monto y valida el QR
      final validated = ordersProv.validateOrderQrCode(
        order.qrVerificationCode,
        expectedOrderId: order.id,
        clientId: 'cli_mat',
      );
      expect(validated, isTrue);

      final closed = ordersProv.getOrderById(order.id)!;
      expect(closed.status, equals(ServiceOrderStatus.completado));
      expect(closed.effectivePrice, equals(32.5));
      expect(closed.agreedPrice, equals(15.0)); // Conserva tarifa mínima original

      // 4. Ingresos del prestador suman el precio real ($32.50), no la tarifa mínima ($15)
      final stats = ProviderEarningsStats.fromOrders([closed]);
      expect(stats.totalRevenue, equals(32.5));
      expect(stats.monthlyRevenue, equals(32.5));

      // 5. Comprobante PDF con desglose de materiales se genera correctamente
      final pdfBytes = await QrReceiptPdfService().generateReceiptBytes(closed);
      expect(pdfBytes.length, greaterThan(500));
      expect(String.fromCharCodes(pdfBytes.take(4)), equals('%PDF'));
    });
  });

  group('Antifraude QR/IP, Suspensiones Temporales y Exportación Excel (.xlsx)', () {
    test('FraudDetectionService bloquea tras 3 intentos QR fallidos y detecta misma IP', () {
      final fraud = FraudDetectionService();
      fraud.clearInMemoryState();

      final a1 = fraud.registerFailedQrAttempt(userId: 'cli_fraud');
      expect(a1.isLockedOut, isFalse);
      expect(a1.remainingAttempts, equals(2));

      final a2 = fraud.registerFailedQrAttempt(userId: 'cli_fraud');
      expect(a2.isLockedOut, isFalse);
      expect(a2.remainingAttempts, equals(1));

      final a3 = fraud.registerFailedQrAttempt(userId: 'cli_fraud');
      expect(a3.isLockedOut, isTrue);
      expect(a3.remainingAttempts, equals(0));
      expect(fraud.getQrLockoutRemaining('cli_fraud'), isNotNull);

      fraud.resetQrFailures('cli_fraud');
      expect(fraud.getQrLockoutRemaining('cli_fraud'), isNull);

      // Misma IP pública entre cliente y prestador -> sospechoso
      expect(
        fraud.isSameIpQrSuspected(
          clientIp: '186.46.120.15',
          providerIp: '186.46.120.15',
          clientId: 'cli_1',
          providerId: 'prov_1',
        ),
        isTrue,
      );
      // IPs distintas o sin conexión -> no sospechoso
      expect(
        fraud.isSameIpQrSuspected(
          clientIp: 'local/offline',
          providerIp: 'local/offline',
          clientId: 'cli_1',
          providerId: 'prov_1',
        ),
        isFalse,
      );
    });

    test('UserModel respeta suspensión temporal expirada vs activa', () {
      final now = DateTime.now();
      final activeTemp = UserModel(
        id: 'u_temp',
        name: 'Usuario',
        email: 'u@test.ec',
        phone: '099',
        role: UserRole.cliente,
        isSuspended: true,
        suspensionReason: 'Fraude QR',
        suspendedUntil: now.add(const Duration(hours: 24)),
        createdAt: now,
      );
      expect(activeTemp.isCurrentlySuspended, isTrue);

      final expiredTemp = activeTemp.copyWith(
        suspendedUntil: now.subtract(const Duration(minutes: 5)),
      );
      expect(expiredTemp.isCurrentlySuspended, isFalse);
    });

    test('AdminProvider registra alertas/IPs bloqueadas y genera Excel .xlsx válido de 4 hojas', () {
      final admin = AdminProvider();
      admin.recordSecurityEvent(
        eventType: SecurityEventType.qrLockout,
        riskLevel: SecurityRiskLevel.high,
        userId: 'cli_x',
        userName: 'Cliente Sospechoso',
        attemptedCode: 'FAKE-999',
        ipAddress: '186.46.120.88',
        details: '3 intentos QR fallidos en 2 minutos',
      );
      expect(admin.activeSecurityAlerts.length, equals(1));
      expect(admin.failedQrAttemptsCount, equals(1));

      admin.blockIp(
        ipAddress: '186.46.120.88',
        reason: 'Fuerza bruta QR',
        adminName: 'Admin',
      );
      expect(admin.isIpBlocked('186.46.120.88'), isTrue);

      final xlsxBytes = admin.generateExcelReportBytes(
        totalUsers: 10,
        totalOffers: 8,
        completedOrders: 4,
        activeOffers: 7,
        suspendedUsers: 1,
      );
      // Un archivo .xlsx es un ZIP válido (cabecera PK\x03\x04) con 4 hojas XML
      expect(xlsxBytes.length, greaterThan(1000));
      expect(xlsxBytes[0], equals(0x50)); // 'P'
      expect(xlsxBytes[1], equals(0x4B)); // 'K'

      final decoded = ZipDecoder().decodeBytes(xlsxBytes);
      final fileNames = decoded.files.map((f) => f.name).toSet();
      expect(fileNames.contains('xl/workbook.xml'), isTrue);
      expect(fileNames.contains('xl/worksheets/sheet1.xml'), isTrue);
      expect(fileNames.contains('xl/worksheets/sheet2.xml'), isTrue);
      expect(fileNames.contains('xl/worksheets/sheet3.xml'), isTrue);
      expect(fileNames.contains('xl/worksheets/sheet4.xml'), isTrue);

      admin.unblockIp(ipAddress: '186.46.120.88', adminName: 'Admin');
      expect(admin.isIpBlocked('186.46.120.88'), isFalse);
    });
  });

  group('Contraseña Segura y Encriptación Criptográfica (CTR-HMAC-SHA256)', () {
    test('PasswordStrengthValidator rechaza contraseñas numéricas simples y acepta seguras', () {
      expect(PasswordStrengthValidator.evaluate('123456').isValid, isFalse);
      expect(PasswordStrengthValidator.evaluate('12345678').isValid, isFalse);
      expect(PasswordStrengthValidator.evaluate('abcdef12').isValid, isFalse);
      expect(PasswordStrengthValidator.evaluate('Abcdef12').isValid, isFalse);
      expect(PasswordStrengthValidator.evaluate('Abc 1234!').isValid, isFalse);

      final strong = PasswordStrengthValidator.evaluate('Riobamba2026!');
      expect(strong.isValid, isTrue);
      expect(strong.score, equals(5));
      expect(strong.errorMessage, isNull);
    });

    test('DataEncryptionService cifra/descifra cédula, detecta manipulación y serializa en UserModel', () {
      final svc = DataEncryptionService();
      final cipher1 = svc.encryptText('0604123455');
      final cipher2 = svc.encryptText('0604123455');

      // IV aleatorio: dos cifrados del mismo texto producen distintos ciphertexts
      expect(svc.isEncryptedText(cipher1), isTrue);
      expect(cipher1, isNot(equals(cipher2)));
      expect(cipher1.contains('0604123455'), isFalse);
      expect(svc.decryptText(cipher1), equals('0604123455'));
      expect(svc.decryptText(cipher2), equals('0604123455'));

      // Compatibilidad con textos legados sin cifrar
      expect(svc.decryptText('0604123455'), equals('0604123455'));

      // Verificación de bytes e integridad HMAC-SHA256
      final rawBytes = Uint8List.fromList([10, 20, 30, 40, 50, 60]);
      final encBytes = svc.encryptBytes(rawBytes);
      expect(svc.decryptBytes(encBytes), equals(rawBytes));

      // Alterar 1 byte debe disparar FormatException por fallo HMAC
      final tampered = Uint8List.fromList(encBytes);
      tampered[tampered.length - 1] ^= 0xFF;
      expect(() => svc.decryptBytes(tampered), throwsFormatException);

      // UserModel guarda cedulaNumber cifrada en JSON y la descifra al leer
      final user = UserModel(
        id: 'u_enc',
        name: 'Mateo',
        email: 'm@espoch.edu.ec',
        phone: '099',
        role: UserRole.prestador,
        cedulaNumber: '0604123455',
        cedulaImageSha256: svc.computeSha256Hex(rawBytes),
        createdAt: DateTime.now(),
      );
      final json = user.toJson();
      expect((json['cedulaNumber'] as String).startsWith('ENC:v1:'), isTrue);
      final restored = UserModel.fromJson(json);
      expect(restored.cedulaNumber, equals('0604123455'));
      expect(restored.cedulaImageSha256, hasLength(64));
    });

    test('AppReleaseConfig detecta correctamente si hay una actualización APK disponible', () {
      final sameVersion = AppReleaseConfig(
        latestVersion: AppUpdateService.currentVersion,
        latestBuildNumber: AppUpdateService.currentBuildNumber,
        downloadUrl: 'https://example.com/app-v1.apk',
        releaseNotes: 'Inicial',
      );
      expect(sameVersion.isUpdateAvailable, isFalse);

      final newerVersion = AppReleaseConfig(
        latestVersion: '99.0.0',
        latestBuildNumber: AppUpdateService.currentBuildNumber + 1,
        downloadUrl: 'https://example.com/app-v2.apk',
        releaseNotes: 'Mejoras',
        forceUpdate: true,
      );
      expect(newerVersion.isUpdateAvailable, isTrue);

      final parsed = AppReleaseConfig.fromJson(newerVersion.toJson());
      expect(parsed.latestVersion, equals('99.0.0'));
      expect(
        parsed.latestBuildNumber,
        equals(AppUpdateService.currentBuildNumber + 1),
      );
      expect(parsed.forceUpdate, isTrue);
    });
  });

  group('Filtro de solicitudes por categorías del prestador y gestión de roles Admin', () {
    test('getOpenRequestsForProviderCategories muestra solo solicitudes de los oficios del prestador', () {
      final jobProv = JobRequestsProvider();

      final reqPlomeria = jobProv.publishRequest(
        clientId: 'cli_cat_1',
        clientName: 'María',
        clientPhone: '0991000001',
        categoryId: 'cat_plomeria',
        categoryName: 'Plomería y Tuberías',
        title: 'Tubería rota en cocina',
        description: 'Fuga bajo el fregadero.',
        latitude: -1.6635,
        longitude: -78.6546,
        addressReference: 'Av. Lizarzaburu',
        scheduledDate: DateTime(2026, 12, 25, 10, 0),
      );

      final reqElectricidad = jobProv.publishRequest(
        clientId: 'cli_cat_2',
        clientName: 'Carlos',
        clientPhone: '0991000002',
        categoryId: 'cat_electricidad',
        categoryName: 'Electricidad y Redes',
        title: 'Cortocircuito en sala',
        description: 'Saltó el breaker principal.',
        latitude: -1.6640,
        longitude: -78.6550,
        addressReference: 'Sector La Condamine',
        scheduledDate: DateTime(2026, 12, 25, 11, 0),
      );

      // Prestador sin servicios publicados -> no debe ver ninguna solicitud
      final emptyForNoServices = jobProv.getOpenRequestsForProviderCategories(
        allowedCategoryIds: const {},
        allowedCategoryNames: const {},
      );
      expect(emptyForNoServices, isEmpty);

      // Prestador solo de Plomería -> solo ve Plomería, NO Electricidad
      final plomeriaOnly = jobProv.getOpenRequestsForProviderCategories(
        allowedCategoryIds: const {'cat_plomeria'},
      );
      expect(plomeriaOnly.any((r) => r.id == reqPlomeria.id), isTrue);
      expect(plomeriaOnly.any((r) => r.id == reqElectricidad.id), isFalse);

      // Coincidencia por nombre de categoría (insensible a mayúsculas)
      final byName = jobProv.getOpenRequestsForProviderCategories(
        allowedCategoryIds: const {},
        allowedCategoryNames: const {'electricidad y redes'},
      );
      expect(byName.any((r) => r.id == reqElectricidad.id), isTrue);
      expect(byName.any((r) => r.id == reqPlomeria.id), isFalse);

      // Subfiltro por categoría no permitida -> lista vacía
      final forbiddenFilter = jobProv.getOpenRequestsForProviderCategories(
        allowedCategoryIds: const {'cat_plomeria'},
        selectedCategoryId: 'cat_electricidad',
      );
      expect(forbiddenFilter, isEmpty);
    });

    test('AuthProvider.updateUserRole permite cambiar roles a otros usuarios y bloquea autocambio', () {
      final authProv = AuthProvider();
      final adminUser = UserModel(
        id: 'admin_1',
        name: 'Admin Principal',
        email: 'admin@espoch.edu.ec',
        phone: '0990000001',
        role: UserRole.admin,
        createdAt: DateTime(2026, 12, 1),
      );
      final regularUser = UserModel(
        id: 'user_2',
        name: 'Sofía Pérez',
        email: 'sofia@espoch.edu.ec',
        phone: '0990000002',
        role: UserRole.cliente,
        createdAt: DateTime(2026, 12, 2),
      );

      authProv.seedUsersForTest(
        [adminUser, regularUser],
        currentUser: adminUser,
      );

      // Promover cliente a Administrador
      expect(authProv.updateUserRole('user_2', UserRole.admin), isTrue);
      expect(
        authProv.allUsers.firstWhere((u) => u.id == 'user_2').role,
        equals(UserRole.admin),
      );

      // Cambiar a Prestador
      expect(authProv.updateUserRole('user_2', UserRole.prestador), isTrue);
      expect(
        authProv.allUsers.firstWhere((u) => u.id == 'user_2').role,
        equals(UserRole.prestador),
      );

      // Mismo rol no realiza cambios
      expect(authProv.updateUserRole('user_2', UserRole.prestador), isFalse);

      // Bloquea que el administrador cambie su propio rol activo
      expect(authProv.updateUserRole('admin_1', UserRole.cliente), isFalse);
      expect(
        authProv.allUsers.firstWhere((u) => u.id == 'admin_1').role,
        equals(UserRole.admin),
      );
    });

    test('Sugerencias de nuevos oficios: valida duplicados, aprueba creando categoría y rechaza', () {
      final catProv = CategoriesProvider(listenToFirestore: false);
      final initialCount = catProv.categories.length;

      // No permite sugerir un oficio que ya existe en el catálogo
      expect(
        catProv.validateSuggestionName('Plomería y Tuberías'),
        isNotNull,
      );

      // Prestador envía sugerencia nueva
      final sug = catProv.submitSuggestion(
        name: 'Jardinería y Paisajismo',
        description: 'Mantenimiento de áreas verdes y poda profesional.',
        sampleTasks: const ['Poda de césped', 'Diseño de jardines'],
        providerId: 'prov_sug_1',
        providerName: 'Luis Ortega',
        providerEmail: 'luis@riobamba.ec',
      );
      expect(sug, isNotNull);
      expect(sug!.status, equals(CategorySuggestionStatus.pendiente));
      expect(catProv.pendingSuggestions.length, equals(1));
      expect(catProv.getSuggestionsByProvider('prov_sug_1').length, equals(1));

      // Serialización ida y vuelta
      final roundTrip = CategorySuggestion.fromJson(sug.toJson());
      expect(roundTrip.suggestedName, equals('Jardinería y Paisajismo'));
      expect(roundTrip.sampleTasks, equals(['Poda de césped', 'Diseño de jardines']));

      // No permite duplicar una sugerencia pendiente con el mismo nombre
      expect(
        catProv.validateSuggestionName('jardinería y paisajismo'),
        isNotNull,
      );

      // Admin aprueba la sugerencia -> se crea la nueva categoría en el catálogo
      final createdCat = catProv.approveSuggestion(
        suggestionId: sug.id,
        finalName: 'Jardinería y Paisajismo',
        finalDescription: 'Mantenimiento de áreas verdes, poda y riego.',
        icon: Icons.yard_rounded,
        subcategories: const ['Poda de césped', 'Diseño de jardines', 'Riego'],
      );
      expect(createdCat, isNotNull);
      expect(catProv.categories.length, equals(initialCount + 1));
      expect(catProv.pendingSuggestions, isEmpty);
      expect(
        catProv.suggestions.first.status,
        equals(CategorySuggestionStatus.aprobada),
      );
      expect(
        catProv.suggestions.first.createdCategoryId,
        equals(createdCat!.id),
      );

      // Otra sugerencia rechazada por el admin
      final sug2 = catProv.submitSuggestion(
        name: 'Oficio de Prueba',
        description: 'Descripción de prueba para rechazo.',
        sampleTasks: const ['Tarea 1'],
        providerId: 'prov_sug_1',
        providerName: 'Luis Ortega',
      );
      expect(sug2, isNotNull);
      expect(
        catProv.rejectSuggestion(
          suggestionId: sug2!.id,
          adminNotes: 'Ya está cubierto en otra categoría.',
        ),
        isTrue,
      );
      expect(
        catProv.suggestions.firstWhere((s) => s.id == sug2.id).status,
        equals(CategorySuggestionStatus.rechazada),
      );
    });
  });
}
