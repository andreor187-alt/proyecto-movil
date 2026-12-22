import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/direct_launcher.dart';
import '../../core/utils/image_helper.dart';
import '../../core/utils/notification_router.dart';
import '../../core/utils/provider_ranking_helper.dart';
import '../../models/category_suggestion_model.dart';
import '../../models/service_offer_model.dart';
import '../../models/service_order_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/categories_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/offers_provider.dart';
import '../../providers/orders_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/content_moderation_service.dart';
import '../../services/qr_receipt_pdf_service.dart';
import '../../services/storage_service.dart';
import '../../widgets/active_job_banner.dart';
import '../../widgets/brand_widgets.dart';
import '../../widgets/provider_earnings_card.dart';
import '../../widgets/realtime_push_listener.dart';
import '../../widgets/reviews_summary_card.dart';
import '../../widgets/star_rating_widget.dart';
import '../../widgets/suggest_category_dialog.dart';
import '../common/order_chat_screen.dart';
import '../common/order_detail_screen.dart';
import '../common/top_providers_ranking_screen.dart';
import '../profile/edit_profile_screen.dart';
import 'create_offer_screen.dart';
import 'identity_upload_screen.dart';
import 'provider_job_requests_tab.dart';
import 'qr_display_dialog.dart';

class ProviderMainScreen extends StatefulWidget {
  const ProviderMainScreen({super.key});

  @override
  State<ProviderMainScreen> createState() => _ProviderMainScreenState();
}

class _ProviderMainScreenState extends State<ProviderMainScreen> {
  int _currentIndex = 0;
  int _jobsFilterTab = 0; // 0 = Activos, 1 = Validados QR, 2 = Cancelados
  bool _uploadingPortfolio = false;

  Future<void> _addPortfolioWorkPhoto() async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final user = auth.currentUser;
    if (user == null) return;
    if (user.portfolioUrls.length >= 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Puedes mostrar hasta 6 fotos en tu galería de trabajos.'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }

    try {
      final file = await StorageService().pickImage(source: ImageSource.gallery);
      if (file == null || !mounted) return;
      setState(() => _uploadingPortfolio = true);

      // Revisión automática IA de la foto antes de subirla a la galería pública
      final rawBytes = await file.readAsBytes();
      final modResult = await ContentModerationService().moderatePublication(
        title: 'Foto de galería de trabajos (${user.name})',
        description: user.bio ?? '',
        contextType: 'foto_portafolio',
        imageBytes: rawBytes,
      );
      if (!mounted) return;
      if (!modResult.approved) {
        setState(() => _uploadingPortfolio = false);
        showDialog(
          context: context,
          builder: (alertCtx) => AlertDialog(
            title: const Text(
              'Imagen bloqueada automáticamente',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            content: Text(modResult.reason),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.pop(alertCtx),
                child: const Text('Entendido'),
              ),
            ],
          ),
        );
        return;
      }

      final url = await StorageService().uploadPortfolioPhoto(
        userId: user.id,
        file: file,
      );
      await auth.addPortfolioPhoto(url);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Foto agregada a tu galería de trabajos.'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo subir la foto: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _uploadingPortfolio = false);
    }
  }

  void _showPortfolioZoom(String url) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppColors.primaryDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Trabajo Realizado',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ],
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: InteractiveViewer(
                  minScale: 1.0,
                  maxScale: 4.0,
                  child: buildSmartImage(url, height: 320, width: double.infinity, fit: BoxFit.contain),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _exportProviderReceipt(ServiceOrder order) async {
    try {
      final review = Provider.of<OrdersProvider>(context, listen: false)
          .getReviewForOrder(order.id);
      final path = await QrReceiptPdfService().exportReceiptPdf(
        order,
        review: review,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Comprobante PDF QR guardado en: $path'),
          backgroundColor: AppColors.success,
          duration: const Duration(seconds: 4),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al generar comprobante PDF: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  void _confirmDeleteOffer(ServiceOffer offer) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Column(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(Icons.delete_outline_rounded, color: Colors.red.shade700, size: 26),
              ),
              const SizedBox(height: 10),
              const Text(
                '¿Eliminar esta oferta?',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          content: Text(
            '"${offer.title}" dejará de aparecer en el mapa de Riobamba. Si solo deseas ocultarla temporalmente, usa el interruptor Visible/Pausada.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.35),
          ),
          actionsAlignment: MainAxisAlignment.spaceEvenly,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Conservar', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            ElevatedButton(
              onPressed: () {
                Provider.of<OffersProvider>(context, listen: false).deleteOffer(offer.id);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Oferta eliminada del catálogo.'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: Colors.white,
              ),
              child: const Text('Sí, Eliminar'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final notifProv = Provider.of<NotificationsProvider>(context);
    final user = auth.currentUser;
    final userId = user?.id ?? '';
    final unreadCount = notifProv.getUnreadCount(userId);

    String subtitle;
    switch (_currentIndex) {
      case 1:
        subtitle = 'Solicitudes en Mapa • Envía tu precio';
        break;
      case 2:
        subtitle = 'Órdenes de Clientes & Pase QR';
        break;
      case 3:
        subtitle = 'Portafolio Técnico & Cédula';
        break;
      default:
        subtitle = 'Panel Técnico • ${user?.name ?? "Prestador"}${user?.isVerified == true ? " ✓" : ""}';
    }

    final ordersProv = Provider.of<OrdersProvider>(context);
    final pendingOrdersCount = ordersProv
        .getOrdersByProvider(userId)
        .where((o) => o.status == ServiceOrderStatus.pendiente)
        .length;

    return RealtimePushListener(
      userId: userId,
      role: UserRole.prestador,
      onSelectTab: (idx) => setState(() => _currentIndex = idx),
      child: AdaptiveRoleScaffold(
      appBar: BrandGradientAppBar(
        subtitle: subtitle,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: IconButton(
              tooltip: 'Ranking de Prestadores',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const TopProvidersRankingScreen(),
                  ),
                );
              },
              style: IconButton.styleFrom(
                backgroundColor: Colors.white.withValues(alpha: 0.16),
                minimumSize: const Size(38, 38),
                padding: EdgeInsets.zero,
              ),
              icon: const Icon(
                Icons.emoji_events_rounded,
                size: 19,
                color: Color(0xFFFBBF24),
              ),
            ),
          ),
          NotificationBellButton(
            unreadCount: unreadCount,
            onPressed: () => UnifiedNotificationsSheet.show(
              context,
              userId,
              onNotificationTap: (n) => NotificationRouter.handleTap(
                context: context,
                notification: n,
                role: UserRole.prestador,
                userId: userId,
                onSelectTab: (idx) => setState(() => _currentIndex = idx),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          ActiveJobBanner(userId: userId, isProvider: true),
          Expanded(
            child: IndexedStack(
              index: _currentIndex,
              children: [
                ResponsiveContent(maxWidth: 1000, child: _buildOffersTab()),
                const ProviderJobRequestsTab(),
                ResponsiveContent(
                  maxWidth: 1000,
                  child: _buildClientRequestsTab(),
                ),
                ResponsiveContent(maxWidth: 1000, child: _buildProfileTab()),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: _currentIndex == 0
          ? FloatingActionButton.extended(
              backgroundColor: AppColors.secondary,
              foregroundColor: Colors.white,
              elevation: 4,
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CreateOfferScreen()),
                );
              },
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                'Nueva Oferta',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            )
          : null,
      currentIndex: _currentIndex,
      onDestinationSelected: (index) {
        setState(() {
          _currentIndex = index;
        });
      },
      items: [
        const AdaptiveNavItem(
          icon: Icons.handyman_outlined,
          selectedIcon: Icons.handyman_rounded,
          label: 'Mis Ofertas',
        ),
        const AdaptiveNavItem(
          icon: Icons.map_outlined,
          selectedIcon: Icons.map_rounded,
          label: 'Solicitudes',
        ),
        AdaptiveNavItem(
          icon: Icons.qr_code_2_outlined,
          selectedIcon: Icons.qr_code_2_rounded,
          label: 'Trabajos & QR',
          badgeCount: pendingOrdersCount,
          badgeColor: AppColors.primary,
        ),
        const AdaptiveNavItem(
          icon: Icons.badge_outlined,
          selectedIcon: Icons.badge_rounded,
          label: 'Portafolio',
        ),
      ],
    ),
    );
  }

  Widget _buildOffersTab() {
    final auth = Provider.of<AuthProvider>(context);
    final offersProv = Provider.of<OffersProvider>(context);
    final ordersProv = Provider.of<OrdersProvider>(context);
    final user = auth.currentUser;
    final myOffers = offersProv.getOffersByProvider(user?.id ?? '');
    final myJobs = ordersProv.getOrdersByProvider(user?.id ?? '');
    final activeOffersCount = myOffers.where((o) => o.isActive).length;
    final inProgressCount = myJobs
        .where((o) =>
            o.status == ServiceOrderStatus.enProgreso ||
            o.status == ServiceOrderStatus.pendiente)
        .length;

    return ListView(
      // Extra bottom padding so FAB never overlaps the last card's actions
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
      children: [
        // 3-KPI Executive Strip
        Row(
          children: [
            _buildKpiBox(
              value: '$activeOffersCount',
              label: 'Activas',
              color: AppColors.primaryOf(context),
            ),
            const SizedBox(width: 10),
            _buildKpiBox(
              value: '$inProgressCount',
              label: 'En Curso',
              color: AppColors.secondaryOf(context),
            ),
            const SizedBox(width: 10),
            _buildKpiBox(
              value: '${(user?.rating ?? 5.0).toStringAsFixed(1)} ★',
              label: 'Reputación',
              color: AppColors.textPrimaryOf(context),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Tarjeta de Reconocimiento del Prestador en el Ranking de Riobamba
        Builder(
          builder: (ctx) {
            final fullRanking = ProviderRankingHelper.buildRanking(
              users: auth.allUsers,
              reviews: ordersProv.reviews,
              orders: ordersProv.orders,
              offers: offersProv.allOffers,
            );
            final myRank = fullRanking
                .where((e) => e.provider.id == user?.id)
                .cast<ProviderRankingEntry?>()
                .firstOrNull;
            if (myRank == null) return const SizedBox.shrink();

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () {
                  Navigator.push(
                    ctx,
                    MaterialPageRoute(
                      builder: (_) => const TopProvidersRankingScreen(),
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceOf(ctx),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: const Icon(
                          Icons.emoji_events_rounded,
                          color: Color(0xFFF59E0B),
                          size: 23,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Puesto #${myRank.rank} en Ranking • ${myRank.recognitionLabel}',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimaryOf(ctx),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Entre ${fullRanking.length} prestadores activos en Riobamba • Toca para ver el podio.',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondaryOf(ctx),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Text(
                        'Ranking ›',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFD97706),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 2),

        // Security verification banner if not verified
        if (user?.identityStatus != IdentityStatus.verificado)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const IdentityUploadScreen(),
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.secondarySoftOf(context),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppColors.secondaryOf(context).withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.secondaryOf(context),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        user?.identityStatus == IdentityStatus.pendiente
                            ? Icons.hourglass_top_rounded
                            : Icons.badge_rounded,
                        color: Colors.white,
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.identityStatus == IdentityStatus.pendiente
                                ? 'Cédula en Revisión Administrativa'
                                : 'Certificación de Cédula',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: AppColors.textPrimaryOf(context),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            user?.identityStatus == IdentityStatus.pendiente
                                ? 'Tu documento está siendo validado para activar la insignia.'
                                : 'Obtén la insignia oficial de confianza para tus clientes en Riobamba.',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textSecondaryOf(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      user?.identityStatus == IdentityStatus.pendiente ? 'Ver ›' : 'Subir ›',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.secondaryOf(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

        // Card para sugerir nuevos oficios al administrador + estado de mis sugerencias
        Builder(
          builder: (ctx) {
            final catProv = Provider.of<CategoriesProvider>(ctx);
            final mySuggestions =
                catProv.getSuggestionsByProvider(user?.id ?? '');
            return Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surfaceOf(ctx),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AppColors.primaryOf(ctx).withValues(alpha: 0.30),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppColors.primarySoftOf(ctx),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          Icons.lightbulb_outline_rounded,
                          color: AppColors.primaryOf(ctx),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '¿Tu oficio no está en el catálogo?',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                color: AppColors.textPrimaryOf(ctx),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Sugiere un nuevo oficio para que el administrador lo verifique y lo habilite.',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textSecondaryOf(ctx),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () => showSuggestCategoryDialog(context),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: AppColors.primaryOf(ctx)),
                          foregroundColor: AppColors.primaryOf(ctx),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          minimumSize: Size.zero,
                        ),
                        icon: const Icon(Icons.add_rounded, size: 15),
                        label: const Text(
                          'Sugerir',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (mySuggestions.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const Divider(height: 1),
                    const SizedBox(height: 8),
                    Text(
                      'Mis sugerencias enviadas (${mySuggestions.length})',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textSecondaryOf(ctx),
                      ),
                    ),
                    const SizedBox(height: 6),
                    ...mySuggestions.take(3).map((s) {
                      final Color statusBg;
                      final Color statusFg;
                      final String statusText;
                      switch (s.status) {
                        case CategorySuggestionStatus.pendiente:
                          statusBg = AppColors.warningSoftOf(ctx);
                          statusFg = AppColors.warningOf(ctx);
                          statusText = 'PENDIENTE';
                          break;
                        case CategorySuggestionStatus.aprobada:
                          statusBg = AppColors.successSoftOf(ctx);
                          statusFg = AppColors.successOf(ctx);
                          statusText = 'APROBADA';
                          break;
                        case CategorySuggestionStatus.rechazada:
                          statusBg = AppColors.errorSoftOf(ctx);
                          statusFg = AppColors.errorOf(ctx);
                          statusText = 'RECHAZADA';
                          break;
                      }
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.suggestedName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimaryOf(ctx),
                                    ),
                                  ),
                                  if (s.adminNotes != null &&
                                      s.adminNotes!.trim().isNotEmpty)
                                    Text(
                                      s.adminNotes!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: AppColors.textSecondaryOf(ctx),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: statusBg,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                statusText,
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: statusFg,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ),
            );
          },
        ),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Mis Servicios Publicados (${myOffers.length})',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimaryOf(context),
              ),
            ),
            Text(
              'Riobamba, EC',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondaryOf(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        if (myOffers.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
            decoration: BoxDecoration(
              color: AppColors.surfaceOf(context),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.borderOf(context)),
            ),
            child: Column(
              children: [
                Icon(Icons.handyman_outlined,
                    size: 46, color: AppColors.primaryOf(context)),
                const SizedBox(height: 10),
                Text(
                  'No tienes ofertas publicadas todavía',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                    color: AppColors.textPrimaryOf(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Toca en "Nueva Oferta" para aparecer en el mapa interactivo de Riobamba.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondaryOf(context),
                  ),
                ),
              ],
            ),
          )
        else
          ...myOffers.map((offer) {
            final catStyle = CategoryVisualStyle.resolve('${offer.categoryId} ${offer.categoryName}');
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: catStyle.adaptiveSoftBg(context),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(catStyle.icon,
                                  size: 14, color: catStyle.adaptiveAccent(context)),
                              const SizedBox(width: 5),
                              Text(
                                offer.categoryName,
                                style: TextStyle(
                                  color: catStyle.adaptiveAccent(context),
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          'Desde \$${offer.priceRef.toStringAsFixed(0)}',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                            color: AppColors.textPrimaryOf(context),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 9),
                    Text(
                      offer.title,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      offer.description,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondaryOf(context),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.place_rounded,
                            size: 14, color: AppColors.secondaryOf(context)),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            offer.sectorName,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textSecondaryOf(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Divider(height: 1),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Switch.adaptive(
                              value: offer.isActive,
                              activeThumbColor: AppColors.primaryOf(context),
                              onChanged: (_) {
                                offersProv.toggleOfferStatus(offer.id);
                              },
                            ),
                            Text(
                              offer.isActive ? 'Visible en Mapa' : 'Pausada',
                              style: TextStyle(
                                fontSize: 12,
                                color: offer.isActive
                                    ? AppColors.primaryOf(context)
                                    : AppColors.textMutedOf(context),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            TextButton.icon(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => CreateOfferScreen(initialOffer: offer),
                                  ),
                                );
                              },
                              style: TextButton.styleFrom(
                                backgroundColor: AppColors.elevatedOf(context),
                                foregroundColor: AppColors.textPrimaryOf(context),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              icon: const Icon(Icons.edit_outlined, size: 15),
                              label: const Text(
                                'Editar',
                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Material(
                              color: AppColors.errorSoftOf(context),
                              borderRadius: BorderRadius.circular(10),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () => _confirmDeleteOffer(offer),
                                child: Padding(
                                  padding: const EdgeInsets.all(8.0),
                                  child: Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: AppColors.errorOf(context),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildKpiBox({
    required String value,
    required String label,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: AppColors.surfaceOf(context),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.borderOf(context)),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondaryOf(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showCancelOrderDialog(ServiceOrder order) {
    final reasonController = TextEditingController();
    bool isCancelling = false;

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(Icons.cancel_outlined, color: Colors.red.shade700, size: 20),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Cancelar Solicitud',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '¿Deseas cancelar el trabajo para ${order.clientName} ("${order.offerTitle}")?',
                      style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Indica el motivo (se notificará al cliente):',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: reasonController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        hintText: 'Ej. Inconveniente de horario / Falta de material',
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isCancelling ? null : () => Navigator.pop(dialogCtx),
                  child: const Text('Volver'),
                ),
                ElevatedButton(
                  onPressed: isCancelling
                      ? null
                      : () async {
                          final reason = reasonController.text.trim();
                          if (reason.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Por favor escribe el motivo de la cancelación.'),
                                backgroundColor: AppColors.error,
                              ),
                            );
                            return;
                          }

                          setDialogState(() {
                            isCancelling = true;
                          });

                          final ordersProv = Provider.of<OrdersProvider>(context, listen: false);
                          final auth = Provider.of<AuthProvider>(context, listen: false);
                          final providerName = auth.currentUser?.name ?? order.providerName;

                          final ok = await ordersProv.cancelOrder(
                            orderId: order.id,
                            reason: reason,
                            cancelledByName: providerName,
                            isCancelledByClient: false,
                          );

                          if (!mounted) return;
                          if (dialogCtx.mounted) {
                            Navigator.pop(dialogCtx);
                          }

                          if (ok) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Row(
                                  children: [
                                    Icon(Icons.check_circle, color: Colors.white),
                                    SizedBox(width: 8),
                                    Text('Trabajo cancelado y cliente notificado.'),
                                  ],
                                ),
                                backgroundColor: AppColors.warning,
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.error,
                    foregroundColor: Colors.white,
                  ),
                  child: isCancelling
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Confirmar Cancelación'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildClientRequestsTab() {
    final auth = Provider.of<AuthProvider>(context);
    final ordersProv = Provider.of<OrdersProvider>(context);
    final user = auth.currentUser;
    final myJobs = ordersProv.getOrdersByProvider(user?.id ?? '');

    final activeJobs = myJobs
        .where((o) =>
            o.status == ServiceOrderStatus.pendiente ||
            o.status == ServiceOrderStatus.enProgreso)
        .toList();
    final completedJobs = myJobs
        .where((o) => o.status == ServiceOrderStatus.completado)
        .toList();
    final cancelledJobs = myJobs
        .where((o) => o.status == ServiceOrderStatus.cancelado)
        .toList();

    final displayed = _jobsFilterTab == 0
        ? activeJobs
        : _jobsFilterTab == 1
            ? completedJobs
            : cancelledJobs;

    return Column(
      children: [
        ProviderEarningsCard(
          orders: myJobs,
          compactCollapsible: true,
        ),
        Container(
          color: AppColors.surfaceOf(context),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              _buildJobFilterPill(0, 'En Progreso (${activeJobs.length})'),
              const SizedBox(width: 8),
              _buildJobFilterPill(1, 'Validados QR (${completedJobs.length})'),
              const SizedBox(width: 8),
              _buildJobFilterPill(2, 'Cancelados (${cancelledJobs.length})'),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: displayed.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceOf(context),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppColors.borderOf(context)),
                          ),
                          child: Icon(Icons.qr_code_2_rounded,
                              size: 30, color: AppColors.primaryOf(context)),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _jobsFilterTab == 0
                              ? 'Sin órdenes activas por validar'
                              : _jobsFilterTab == 1
                                  ? 'Aún no tienes obras validadas con QR'
                                  : 'Sin órdenes canceladas',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: AppColors.textPrimaryOf(context),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Cuando un cliente solicite tu servicio, aquí podrás abrir tu Credencial Digital QR.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondaryOf(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(15),
                  itemCount: displayed.length,
                  itemBuilder: (context, idx) {
                    final order = displayed[idx];
                    final isPending = order.status == ServiceOrderStatus.pendiente;
                    final isCompleted = order.status == ServiceOrderStatus.completado;
                    final isCancelled = order.status == ServiceOrderStatus.cancelado;

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => OrderDetailScreen(initialOrder: order),
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(15),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: isCancelled
                                          ? AppColors.errorSoftOf(context)
                                          : isCompleted
                                              ? AppColors.successSoftOf(context)
                                              : isPending
                                                  ? AppColors.secondarySoftOf(context)
                                                  : AppColors.primarySoftOf(context),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      isCancelled
                                          ? 'Cancelado'
                                          : isCompleted
                                              ? '✓ Conformidad QR Validada'
                                              : isPending
                                                  ? '⏳ Nueva Solicitud'
                                                  : '🔧 En Progreso',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: isCancelled
                                            ? AppColors.errorOf(context)
                                            : isCompleted
                                                ? AppColors.successOf(context)
                                                : isPending
                                                    ? AppColors.secondaryOf(context)
                                                    : AppColors.primaryOf(context),
                                      ),
                                    ),
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '\$${order.effectivePrice.toStringAsFixed(order.effectivePrice == order.effectivePrice.roundToDouble() ? 0 : 2)}',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 17,
                                          color: isCancelled
                                              ? AppColors.textMutedOf(context)
                                              : AppColors.secondaryOf(context),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        size: 18,
                                        color: AppColors.textMutedOf(context),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            const SizedBox(height: 10),
                            Text(
                              order.offerTitle,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimaryOf(context),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                              decoration: BoxDecoration(
                                color: AppColors.elevatedOf(context),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Row(
                                      children: [
                                        Icon(Icons.person_outline_rounded,
                                            size: 16,
                                            color: AppColors.primaryInkOf(context)),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            'Cliente: ${order.clientName}',
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.textPrimaryOf(context),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    DateFormat('dd/MM/yyyy').format(order.scheduledDate),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textSecondaryOf(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if ((order.serviceSummary != null &&
                                    order.serviceSummary!.trim().isNotEmpty) ||
                                (order.problemPhotoUrl != null &&
                                    order.problemPhotoUrl!.trim().isNotEmpty)) ...[
                              const SizedBox(height: 10),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(11),
                                decoration: BoxDecoration(
                                  color: AppColors.secondarySoftOf(context),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: AppColors.secondaryOf(context).withValues(alpha: 0.32),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.assignment_outlined,
                                          size: 14,
                                          color: AppColors.secondaryOf(context),
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          'LO QUE REQUIERE EL CLIENTE',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.5,
                                            color: AppColors.secondaryOf(context),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (order.serviceSummary != null &&
                                        order.serviceSummary!.trim().isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        order.serviceSummary!,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textPrimaryOf(context),
                                          height: 1.35,
                                        ),
                                      ),
                                    ],
                                    if (order.problemPhotoUrl != null &&
                                        order.problemPhotoUrl!.trim().isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      SmartPhotoPreview(
                                        source: order.problemPhotoUrl!,
                                        height: 175,
                                        borderRadius: 11,
                                        showZoomBadge: false,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                            if (order.hasWorkLocation) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primarySoftOf(context),
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.location_on_rounded,
                                      size: 16,
                                      color: AppColors.secondaryOf(context),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        order.workAddressReference != null &&
                                                order.workAddressReference!.isNotEmpty
                                            ? order.workAddressReference!
                                            : 'Ubicación exacta (${order.workLatitude!.toStringAsFixed(4)}, ${order.workLongitude!.toStringAsFixed(4)})',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimaryOf(context),
                                        ),
                                      ),
                                    ),
                                    TextButton.icon(
                                      onPressed: () =>
                                          DirectLauncher.openMapsDirections(
                                        context: context,
                                        latitude: order.workLatitude!,
                                        longitude: order.workLongitude!,
                                        label: order.workAddressReference,
                                      ),
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        minimumSize: Size.zero,
                                      ),
                                      icon: const Icon(
                                        Icons.directions_rounded,
                                        size: 15,
                                      ),
                                      label: const Text(
                                        'Cómo llegar',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),

                            if (isCancelled)
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.red.shade50,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.red.shade200),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.cancel_outlined, size: 16, color: Colors.red.shade700),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        order.cancellationReason?.isNotEmpty == true
                                            ? 'Motivo: "${order.cancellationReason}"'
                                            : 'Este servicio fue cancelado.',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontStyle: FontStyle.italic,
                                          color: Colors.red.shade800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else if (isPending)
                              Row(
                                children: [
                                  Expanded(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: AppColors.brandGradient,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: ElevatedButton.icon(
                                        onPressed: () async {
                                          final notifProv = Provider.of<NotificationsProvider>(
                                            context,
                                            listen: false,
                                          );
                                          final messenger = ScaffoldMessenger.of(context);
                                          await ordersProv.acceptOrder(
                                            orderId: order.id,
                                            providerName: user?.name ?? 'Prestador',
                                          );
                                          notifProv.addNotification(
                                            targetUserId: order.clientId,
                                            title: '¡Solicitud Aceptada!',
                                            message:
                                                '${user?.name ?? "El técnico"} aceptó "${order.offerTitle}". Abre el chat para coordinar.',
                                            type: 'order',
                                            relatedId: order.id,
                                          );
                                          if (!mounted) return;
                                          messenger.showSnackBar(
                                            const SnackBar(
                                              content: Text('¡Solicitud aceptada! Ya puedes chatear y usar tu Pase QR.'),
                                              backgroundColor: AppColors.success,
                                            ),
                                          );
                                        },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.transparent,
                                          shadowColor: Colors.transparent,
                                        ),
                                        icon: const Icon(Icons.check_circle_rounded, size: 17, color: Colors.white),
                                        label: const Text(
                                          'Aceptar Trabajo',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 12.5,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  IconButton(
                                    tooltip: 'Chat con el cliente',
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => OrderChatScreen(order: order),
                                        ),
                                      );
                                    },
                                    style: IconButton.styleFrom(
                                      backgroundColor: AppColors.primarySoft,
                                      foregroundColor: AppColors.primary,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    icon: const Icon(Icons.forum_outlined, size: 19),
                                  ),
                                  const SizedBox(width: 4),
                                  TextButton(
                                    onPressed: () => _showCancelOrderDialog(order),
                                    style: TextButton.styleFrom(
                                      backgroundColor: Colors.red.shade50,
                                      foregroundColor: Colors.red.shade700,
                                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 12),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                    ),
                                    child: const Text(
                                      'Rechazar',
                                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                                    ),
                                  ),
                                ],
                              )
                            else if (!isCompleted)
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            gradient: AppColors.brandGradient,
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                          child: ElevatedButton.icon(
                                            onPressed: () =>
                                                QrDisplayDialog.show(
                                              context,
                                              order,
                                            ),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  Colors.transparent,
                                              shadowColor: Colors.transparent,
                                            ),
                                            icon: const Icon(
                                              Icons.qr_code_2_rounded,
                                              size: 18,
                                              color: Colors.white,
                                            ),
                                            label: const Text(
                                              'Mostrar Credencial QR',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 12.5,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      IconButton(
                                        tooltip: 'Chat con el cliente',
                                        onPressed: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  OrderChatScreen(order: order),
                                            ),
                                          );
                                        },
                                        style: IconButton.styleFrom(
                                          backgroundColor:
                                              AppColors.primarySoft,
                                          foregroundColor: AppColors.primary,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                        ),
                                        icon: const Icon(
                                          Icons.forum_outlined,
                                          size: 19,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      TextButton(
                                        onPressed: () =>
                                            _showCancelOrderDialog(order),
                                        style: TextButton.styleFrom(
                                          backgroundColor: Colors.red.shade50,
                                          foregroundColor: Colors.red.shade700,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 12,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                          ),
                                        ),
                                        child: const Text(
                                          'Cancelar',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  OutlinedButton.icon(
                                    onPressed: () async {
                                      final notifProv =
                                          Provider.of<NotificationsProvider>(
                                        context,
                                        listen: false,
                                      );
                                      final messenger =
                                          ScaffoldMessenger.of(context);
                                      await ordersProv
                                          .markOrderReadyForQr(order.id);
                                      notifProv.addNotification(
                                        targetUserId: order.clientId,
                                        title:
                                            '¡Trabajo terminado! Valida con QR',
                                        message:
                                            '${user?.name ?? order.providerName} marcó "${order.offerTitle}" como finalizado. Escanea su Pase QR para confirmar.',
                                        type: 'order',
                                        relatedId: order.id,
                                      );
                                      if (!mounted) return;
                                      messenger.showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Cliente notificado para escanear tu Pase QR.',
                                          ),
                                          backgroundColor: AppColors.success,
                                        ),
                                      );
                                    },
                                    icon: Icon(
                                      order.isReadyForQr
                                          ? Icons.notifications_active_rounded
                                          : Icons.task_alt_rounded,
                                      size: 16,
                                      color: AppColors.secondaryOf(context),
                                    ),
                                    label: Text(
                                      order.isReadyForQr
                                          ? 'Recordar validación QR al cliente'
                                          : 'Marcar terminado y avisar QR',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.secondaryOf(context),
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            else
                              Column(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE6F5EE),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Row(
                                      children: [
                                        Icon(Icons.verified_rounded, color: AppColors.success, size: 18),
                                        SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'Obra validada por el cliente mediante escaneo óptico QR.',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: AppColors.success,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          onPressed: () => _exportProviderReceipt(order),
                                          icon: const Icon(Icons.picture_as_pdf_rounded, size: 16, color: AppColors.secondary),
                                          label: const Text(
                                            'Comprobante PDF',
                                            style: TextStyle(fontSize: 12, color: AppColors.secondary, fontWeight: FontWeight.w800),
                                          ),
                                          style: OutlinedButton.styleFrom(
                                            side: BorderSide(color: AppColors.secondary.withValues(alpha: 0.45)),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      OutlinedButton.icon(
                                        onPressed: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => OrderChatScreen(order: order),
                                            ),
                                          );
                                        },
                                        icon: const Icon(Icons.forum_outlined, size: 16, color: AppColors.primary),
                                        label: const Text(
                                          'Chat',
                                          style: TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.w800),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildJobFilterPill(int idx, String label) {
    final active = _jobsFilterTab == idx;
    final isDark = AppColors.isDark(context);
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _jobsFilterTab = idx),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: active
                ? (isDark ? AppColors.darkPrimary : AppColors.primaryDark)
                : AppColors.elevatedOf(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active
                  ? (isDark ? AppColors.darkPrimary : AppColors.primaryDark)
                  : AppColors.borderOf(context),
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: active
                  ? (isDark ? const Color(0xFF05181F) : Colors.white)
                  : AppColors.textSecondaryOf(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileTab() {
    final auth = Provider.of<AuthProvider>(context);
    final ordersProv = Provider.of<OrdersProvider>(context);
    final user = auth.currentUser;
    final reviews = ordersProv.getReviewsForProvider(user?.id ?? '');
    final myJobs = ordersProv.getOrdersByProvider(user?.id ?? '');
    final completedCount = myJobs
        .where((o) => o.status == ServiceOrderStatus.completado)
        .length;
    final avatarProvider = resolveImageProvider(user?.photoUrl);

    return SingleChildScrollView(
      child: Column(
        children: [
          // Andean Technical Credential Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: AppColors.brandGradientOf(context),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(17.5),
                        child: SizedBox(
                          width: 60,
                          height: 60,
                          child: avatarProvider != null
                              ? Image(image: avatarProvider, fit: BoxFit.cover)
                              : Container(
                                  color: AppColors.sand,
                                  alignment: Alignment.center,
                                  child: Text(
                                    (user != null && user.name.isNotEmpty)
                                        ? user.name[0].toUpperCase()
                                        : 'P',
                                    style: const TextStyle(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w900,
                                      color: AppColors.primaryDark,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  user?.name ?? '',
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              if (user?.isVerified == true) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.20),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Text(
                                    '✓ C.I.',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${user?.email ?? ""}${user != null && user.phone.isNotEmpty ? " • ${user.phone}" : ""}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Colors.white.withValues(alpha: 0.82),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const EditProfileScreen()),
                        );
                      },
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.16),
                      ),
                      icon: const Icon(Icons.edit_outlined, color: Colors.white, size: 19),
                      tooltip: 'Editar Perfil',
                    ),
                  ],
                ),
                if (user?.bio != null && user!.bio!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      '"${user.bio!}"',
                      style: TextStyle(
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                        color: Colors.white.withValues(alpha: 0.92),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 2-Column Metric Card
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceOf(context),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.borderOf(context)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              '★ ${user?.rating.toStringAsFixed(1) ?? "5.0"}',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                color: AppColors.secondaryOf(context),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Calificación Promedio',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondaryOf(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(width: 1, height: 34, color: AppColors.borderOf(context)),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              '$completedCount',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                color: AppColors.primaryOf(context),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Obras Validadas QR',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondaryOf(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Resumen de Ingresos del Prestador (mensual, histórico, completados vs cancelados)
                ProviderEarningsCard(orders: myJobs),
                const SizedBox(height: 12),

                // Identity Verification Status Card
                Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    leading: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: user?.isVerified == true
                            ? AppColors.successSoftOf(context)
                            : AppColors.secondarySoftOf(context),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(
                        user?.isVerified == true
                            ? Icons.verified_user_rounded
                            : Icons.shield_outlined,
                        color: user?.isVerified == true
                            ? AppColors.successOf(context)
                            : AppColors.secondaryOf(context),
                      ),
                    ),
                    title: Text(
                      user?.isVerified == true ? 'Cédula Certificada' : 'Certificación de Cédula',
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      user?.isVerified == true
                          ? 'C.I. ${user?.cedulaNumber ?? ""} • Aprobada por administración'
                          : 'Sube tu cédula para obtener la insignia oficial en Riobamba',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondaryOf(context),
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const IdentityUploadScreen()),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 14),

                // Galería de Trabajos Realizados
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Galería de Trabajos (${user?.portfolioUrls.length ?? 0}/6)',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const Text(
                                    'Muestra fotos reales de tus obras terminadas',
                                    style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                            ElevatedButton.icon(
                              onPressed: _uploadingPortfolio ? null : _addPortfolioWorkPhoto,
                              icon: _uploadingPortfolio
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Icon(Icons.add_a_photo_outlined, size: 15),
                              label: const Text('Subir', style: TextStyle(fontSize: 12)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                minimumSize: Size.zero,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (user == null || user.portfolioUrls.isEmpty)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.elevatedOf(context),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppColors.borderOf(context)),
                            ),
                            child: Text(
                              'Todavía no has subido fotos de trabajos. Sube ejemplos para generar más confianza en Riobamba.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textSecondaryOf(context),
                              ),
                            ),
                          )
                        else
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: user.portfolioUrls.map((url) {
                              return Stack(
                                children: [
                                  GestureDetector(
                                    onTap: () => _showPortfolioZoom(url),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(14),
                                      child: buildSmartImage(
                                        url,
                                        width: 96,
                                        height: 96,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    top: 4,
                                    right: 4,
                                    child: GestureDetector(
                                      onTap: () => auth.removePortfolioPhoto(url),
                                      child: Container(
                                        width: 22,
                                        height: 22,
                                        decoration: const BoxDecoration(
                                          color: Colors.black54,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.close_rounded,
                                          size: 14,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            }).toList(),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Modo Oscuro Switch
                Consumer<ThemeProvider>(
                  builder: (_, themeProv, _) => Card(
                    child: SwitchListTile.adaptive(
                      secondary: Icon(
                        themeProv.isDarkMode
                            ? Icons.dark_mode_rounded
                            : Icons.light_mode_rounded,
                        color: AppColors.primary,
                      ),
                      title: const Text(
                        'Modo Oscuro Andino',
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                      ),
                      subtitle: const Text(
                        'Activa la apariencia nocturna en toda la app',
                        style: TextStyle(fontSize: 11.5),
                      ),
                      value: themeProv.isDarkMode,
                      onChanged: themeProv.toggleDarkMode,
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                ReviewsSummaryCard(
                  reviews: reviews,
                  fallbackRating: user?.rating ?? 5.0,
                  title: 'Reseñas Recibidas (${reviews.length})',
                ),
                const SizedBox(height: 12),

                if (reviews.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Aún no registras comentarios de obras completadas con QR.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                  )
                else
                  ...reviews.map((r) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceOf(context),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.borderOf(context)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                r.clientName,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                  color: AppColors.textPrimaryOf(context),
                                ),
                              ),
                              StarRatingWidget(rating: r.rating, size: 13.5),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            r.comment,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondaryOf(context),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),

                const SizedBox(height: 18),
                SizedBox(
                  height: 46,
                  child: OutlinedButton.icon(
                    onPressed: () => auth.logout(),
                    icon: Icon(Icons.logout_rounded,
                        color: AppColors.errorOf(context), size: 18),
                    label: Text(
                      'Cerrar Sesión',
                      style: TextStyle(
                          color: AppColors.errorOf(context),
                          fontWeight: FontWeight.w800),
                    ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AppColors.surfaceOf(context),
                      side: BorderSide(
                          color: AppColors.errorOf(context).withValues(alpha: 0.45)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
