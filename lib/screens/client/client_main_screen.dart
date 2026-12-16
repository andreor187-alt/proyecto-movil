import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/image_helper.dart';
import '../../core/utils/notification_router.dart';
import '../../core/utils/provider_ranking_helper.dart';
import '../../models/category_model.dart';
import '../../models/job_request_model.dart';
import '../../models/service_offer_model.dart';
import '../../models/service_order_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/categories_provider.dart';
import '../../providers/job_requests_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/offers_provider.dart';
import '../../providers/orders_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/location_service.dart';
import '../../widgets/active_job_banner.dart';
import '../../widgets/brand_widgets.dart';
import '../../widgets/realtime_push_listener.dart';
import '../../widgets/offer_card.dart';
import '../../widgets/riobamba_map_widget.dart';
import '../common/onboarding_screen.dart';
import '../common/top_providers_ranking_screen.dart';
import '../profile/edit_profile_screen.dart';
import '../provider/identity_upload_screen.dart';
import 'client_orders_screen.dart';
import 'create_job_request_screen.dart';
import 'offer_detail_screen.dart';

class ClientMainScreen extends StatefulWidget {
  const ClientMainScreen({super.key});

  @override
  State<ClientMainScreen> createState() => _ClientMainScreenState();
}

class _ClientMainScreenState extends State<ClientMainScreen> {
  int _currentIndex = 0;
  bool _isMapView = true;
  final _searchController = TextEditingController();
  final ValueNotifier<int> _ordersFilterNotifier = ValueNotifier<int>(0);

  static const List<String> _sectors = [
    'Centro',
    'ESPOCH',
    'UNACH',
    'San Alfonso',
    'Bellavista',
    'La Dolorosa',
    'Terminal',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    _ordersFilterNotifier.dispose();
    super.dispose();
  }

  void _navigateToOfferDetail(ServiceOffer offer) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OfferDetailScreen(offer: offer),
      ),
    );
  }

  int _countActiveFilters(OffersProvider offersProv) {
    int count = 0;
    if (offersProv.maxPrice != null) count++;
    if (offersProv.maxDistanceKm != null) count++;
    if (offersProv.selectedSector != null) count++;
    return count;
  }

  void _showAdvancedFiltersSheet() {
    final offersProv = Provider.of<OffersProvider>(context, listen: false);
    final locService = Provider.of<LocationService>(context, listen: false);

    double tempMaxPrice = offersProv.maxPrice ?? 35.0;
    bool enablePriceFilter = offersProv.maxPrice != null;

    double tempMaxDistance = offersProv.maxDistanceKm ?? 5.0;
    bool enableDistanceFilter = offersProv.maxDistanceKm != null;
    String? tempSector = offersProv.selectedSector;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final hasGps = locService.currentPosition != null;

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 42,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: AppColors.borderOf(sheetCtx),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Filtrar en Riobamba',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimaryOf(sheetCtx),
                            ),
                          ),
                          if (enablePriceFilter || enableDistanceFilter || tempSector != null)
                            TextButton(
                              onPressed: () {
                                setSheetState(() {
                                  enablePriceFilter = false;
                                  enableDistanceFilter = false;
                                  tempSector = null;
                                });
                                offersProv.setSectorFilter(null);
                                offersProv.clearAdvancedFilters();
                              },
                              child: const Text(
                                'Restablecer',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.secondary,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Sector Selector inside unified Filter Sheet
                      Text(
                        'Sector de Riobamba',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimaryOf(sheetCtx),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _buildSectorFilterPill(
                            label: 'Toda la ciudad',
                            selected: tempSector == null,
                            onTap: () => setSheetState(() => tempSector = null),
                          ),
                          ..._sectors.map((sec) {
                            return _buildSectorFilterPill(
                              label: sec,
                              selected: tempSector == sec,
                              onTap: () => setSheetState(() {
                                tempSector = tempSector == sec ? null : sec;
                              }),
                            );
                          }),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Tarifa Referencial Card
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.elevatedOf(sheetCtx),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppColors.borderOf(sheetCtx)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Row(
                                  children: [
                                    Icon(Icons.payments_outlined, size: 18, color: AppColors.secondary),
                                    SizedBox(width: 7),
                                    Text(
                                      'Tarifa Referencial Máxima',
                                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                                    ),
                                  ],
                                ),
                                Switch(
                                  value: enablePriceFilter,
                                  activeThumbColor: AppColors.secondary,
                                  onChanged: (val) => setSheetState(() => enablePriceFilter = val),
                                ),
                              ],
                            ),
                            if (enablePriceFilter) ...[
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('Hasta:', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                                  Text(
                                    '\$${tempMaxPrice.toInt()} USD',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w900,
                                      color: AppColors.secondary,
                                    ),
                                  ),
                                ],
                              ),
                              Slider(
                                value: tempMaxPrice,
                                min: 5.0,
                                max: 60.0,
                                divisions: 11,
                                activeColor: AppColors.secondary,
                                onChanged: (val) => setSheetState(() => tempMaxPrice = val),
                              ),
                            ] else
                              const Text(
                                'Sin límite de tarifa referencial',
                                style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Radio GPS Card
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.elevatedOf(sheetCtx),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppColors.borderOf(sheetCtx)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Row(
                                  children: [
                                    Icon(Icons.near_me_outlined, size: 18, color: AppColors.primary),
                                    SizedBox(width: 7),
                                    Text(
                                      'Radio GPS desde tu ubicación',
                                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                                    ),
                                  ],
                                ),
                                Switch(
                                  value: enableDistanceFilter,
                                  activeThumbColor: AppColors.primary,
                                  onChanged: (val) async {
                                    if (val && !hasGps) {
                                      await locService.determinePosition();
                                    }
                                    setSheetState(() => enableDistanceFilter = val);
                                  },
                                ),
                              ],
                            ),
                            if (enableDistanceFilter) ...[
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('Distancia máxima:', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                                  Text(
                                    '${tempMaxDistance.toInt()} km',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w900,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                              Slider(
                                value: tempMaxDistance,
                                min: 1.0,
                                max: 15.0,
                                divisions: 14,
                                activeColor: AppColors.primary,
                                onChanged: (val) => setSheetState(() => tempMaxDistance = val),
                              ),
                              if (!hasGps)
                                Row(
                                  children: [
                                    const Icon(Icons.gps_not_fixed_rounded, size: 15, color: AppColors.secondary),
                                    const SizedBox(width: 6),
                                    const Expanded(
                                      child: Text(
                                        'Activa tu GPS para medir distancia real.',
                                        style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () async {
                                        await locService.determinePosition();
                                        setSheetState(() {});
                                      },
                                      child: const Text('Activar GPS', style: TextStyle(fontSize: 11.5)),
                                    ),
                                  ],
                                ),
                            ] else
                              const Text(
                                'Cualquier distancia dentro de Riobamba',
                                style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: AppColors.brandGradient,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: ElevatedButton.icon(
                          onPressed: () {
                            offersProv.setSectorFilter(tempSector);
                            offersProv.setAdvancedFilters(
                              maxPrice: enablePriceFilter ? tempMaxPrice : null,
                              maxDistanceKm: enableDistanceFilter ? tempMaxDistance : null,
                            );
                            Navigator.pop(sheetCtx);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            minimumSize: const Size.fromHeight(48),
                          ),
                          icon: const Icon(Icons.check_rounded, color: Colors.white),
                          label: const Text(
                            'Aplicar Filtros',
                            style: TextStyle(fontWeight: FontWeight.w800, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSectorFilterPill({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final isDark = AppColors.isDark(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? (isDark ? AppColors.darkPrimary : AppColors.primaryDark)
              : AppColors.surfaceOf(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? (isDark ? AppColors.darkPrimary : AppColors.primaryDark)
                : AppColors.borderOf(context),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: selected
                ? (isDark ? const Color(0xFF05181F) : Colors.white)
                : AppColors.textPrimaryOf(context),
          ),
        ),
      ),
    );
  }

  void _showSubcategoriesBottomSheet(ServiceCategory cat) {
    final offersProv = Provider.of<OffersProvider>(context, listen: false);
    final catStyle = CategoryVisualStyle.resolve(
      '${cat.id} ${cat.name}',
      customIcon: cat.icon,
    );

    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: AppColors.borderOf(ctx),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: catStyle.adaptiveSoftBg(ctx),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(catStyle.icon,
                          color: catStyle.adaptiveAccent(ctx), size: 23),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            cat.name,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimaryOf(ctx),
                            ),
                          ),
                          Text(
                            'Elige una especialidad para ver técnicos',
                            style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondaryOf(ctx)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  cat.description,
                  style: TextStyle(
                      fontSize: 12.5, color: AppColors.textSecondaryOf(ctx)),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ActionChip(
                      backgroundColor: AppColors.primarySoftOf(ctx),
                      side: BorderSide(
                          color: AppColors.primaryOf(ctx).withValues(alpha: 0.35)),
                      label: Text(
                        'Ver todo en ${cat.name}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryInkOf(ctx),
                        ),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _searchController.clear();
                        offersProv.setSearchQuery('');
                        offersProv.setCategoryFilter(cat.id);
                        setState(() {
                          _currentIndex = 0;
                          _isMapView = false;
                        });
                      },
                    ),
                    ...cat.subcategories.map((sub) {
                      return ActionChip(
                        backgroundColor: AppColors.elevatedOf(ctx),
                        label: Text(
                          sub,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimaryOf(ctx),
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          offersProv.setCategoryFilter(cat.id);
                          _searchController.text = sub;
                          offersProv.setSearchQuery(sub);
                          setState(() {
                            _currentIndex = 0;
                            _isMapView = false;
                          });
                        },
                      );
                    }),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final notifProv = Provider.of<NotificationsProvider>(context);
    final jobReqProv = Provider.of<JobRequestsProvider>(context);
    final userId = auth.currentUser?.id ?? '';
    final firstName = (auth.currentUser?.name ?? 'Cliente').split(' ').first;
    final unreadCount = notifProv.getUnreadCount(userId);
    final clientPendingBids = jobReqProv
        .getRequestsByClient(userId)
        .where((r) => r.status == JobRequestStatus.abierta)
        .fold<int>(0, (sum, r) => sum + r.pendingBidsCount);

    String subtitle;
    switch (_currentIndex) {
      case 1:
        subtitle = 'Catálogo de Oficios Calificados';
        break;
      case 2:
        subtitle = 'Mis Trabajos y Conformidad QR';
        break;
      case 3:
        subtitle = 'Perfil de Cliente • Riobamba';
        break;
      default:
        subtitle = 'Hola, $firstName • Riobamba';
    }

    return RealtimePushListener(
      userId: userId,
      role: UserRole.cliente,
      onSelectTab: (idx) => setState(() => _currentIndex = idx),
      child: AdaptiveRoleScaffold(
      appBar: BrandGradientAppBar(
        subtitle: subtitle,
        actions: [
          if (_currentIndex == 0 || _currentIndex == 1)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: TextButton.icon(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  final created = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const CreateJobRequestScreen(),
                    ),
                  );
                  if (created == true && mounted) {
                    _ordersFilterNotifier.value = 3;
                    setState(() => _currentIndex = 2);
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text(
                          '¡Necesidad publicada en el mapa! Aquí podrás comparar las ofertas cuando lleguen.',
                        ),
                        backgroundColor: AppColors.success,
                      ),
                    );
                  }
                },
                style: TextButton.styleFrom(
                  backgroundColor: AppColors.secondary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
                icon: const Icon(Icons.add_location_alt_rounded, size: 15, color: Colors.white),
                label: const Text(
                  'Solicitar',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          if (_currentIndex == 0 && !_isMapView)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: TextButton.icon(
                onPressed: () => setState(() => _isMapView = true),
                style: TextButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.16),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
                icon: const Icon(Icons.map_outlined, size: 15, color: Colors.white),
                label: const Text(
                  'Mapa',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: IconButton(
              tooltip: 'Ranking Top Prestadores',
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
                role: UserRole.cliente,
                userId: userId,
                onSelectTab: (idx) => setState(() => _currentIndex = idx),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          ActiveJobBanner(userId: userId, isProvider: false),
          Expanded(
            child: IndexedStack(
              index: _currentIndex,
              children: [
                _buildExploreView(),
                _buildCategoriesView(),
                ClientOrdersScreen(tabSelectionNotifier: _ordersFilterNotifier),
                _buildProfileView(),
              ],
            ),
          ),
        ],
      ),
      currentIndex: _currentIndex,
      onDestinationSelected: (index) {
        setState(() {
          _currentIndex = index;
        });
      },
      items: [
        const AdaptiveNavItem(
          icon: Icons.explore_outlined,
          selectedIcon: Icons.explore_rounded,
          label: 'Explorar',
        ),
        const AdaptiveNavItem(
          icon: Icons.handyman_outlined,
          selectedIcon: Icons.handyman_rounded,
          label: 'Oficios',
        ),
        AdaptiveNavItem(
          icon: Icons.assignment_outlined,
          selectedIcon: Icons.assignment_rounded,
          label: 'Trabajos',
          badgeCount: clientPendingBids,
          badgeColor: AppColors.secondary,
        ),
        const AdaptiveNavItem(
          icon: Icons.person_outline_rounded,
          selectedIcon: Icons.person_rounded,
          label: 'Perfil',
        ),
      ],
    ),
    );
  }

  Widget _buildExploreView() {
    final offersProv = Provider.of<OffersProvider>(context);
    final catProv = Provider.of<CategoriesProvider>(context);
    final offers = offersProv.filteredOffers;
    final activeFilterCount = _countActiveFilters(offersProv);

    if (_isMapView) {
      // 82% Full-Bleed Map with Floating Search Capsule, Category Pills & Bottom Map/List Switcher
      return Stack(
        children: [
          Positioned.fill(
            child: RiobambaMapWidget(
              offers: offers,
              onOfferTap: _navigateToOfferDetail,
            ),
          ),

          // Floating Search Capsule & Category Pills (centered max width on Web)
          Positioned(
            top: 10,
            left: 12,
            right: 12,
            child: ResponsiveContent(
              maxWidth: 760,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                Material(
                  elevation: 5,
                  shadowColor: Colors.black38,
                  color: AppColors.surfaceOf(context).withValues(alpha: 0.96),
                  borderRadius: BorderRadius.circular(28),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: AppColors.borderOf(context)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.search_rounded,
                            size: 19, color: AppColors.textSecondaryOf(context)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            onChanged: (val) => offersProv.setSearchQuery(val),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimaryOf(context),
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              filled: false,
                              hintText: 'Buscar oficio o sector en Riobamba...',
                              hintStyle: TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondaryOf(context),
                              ),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(vertical: 8),
                              suffixIconConstraints: const BoxConstraints(maxHeight: 28, maxWidth: 28),
                              suffixIcon: offersProv.searchQuery.isNotEmpty
                                  ? IconButton(
                                      padding: EdgeInsets.zero,
                                      icon: const Icon(Icons.close_rounded, size: 17),
                                      onPressed: () {
                                        _searchController.clear();
                                        offersProv.setSearchQuery('');
                                      },
                                    )
                                  : null,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        GestureDetector(
                          onTap: _showAdvancedFiltersSheet,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                            decoration: BoxDecoration(
                              color: AppColors.primaryDark,
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.tune_rounded, size: 14, color: Colors.white),
                                const SizedBox(width: 4),
                                const Text(
                                  'Filtros',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                if (activeFilterCount > 0) ...[
                                  const SizedBox(width: 5),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: const BoxDecoration(
                                      color: AppColors.secondary,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Text(
                                      '$activeFilterCount',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                // Floating Category Pills
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildFloatingCatPill(
                        label: 'Todas (${offers.length})',
                        selected: offersProv.selectedCategoryId == null && !offersProv.onlyFavorites,
                        onTap: () {
                          offersProv.setOnlyFavorites(false);
                          offersProv.setCategoryFilter(null);
                        },
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: _buildFloatingCatPill(
                          label: offersProv.favoritesCount > 0
                              ? 'Favoritos (${offersProv.favoritesCount})'
                              : 'Favoritos',
                          icon: offersProv.onlyFavorites
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          selected: offersProv.onlyFavorites,
                          isAccent: true,
                          onTap: () => offersProv.setOnlyFavorites(!offersProv.onlyFavorites),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: _buildFloatingCatPill(
                          label: 'Cerca de mí',
                          icon: Icons.near_me_rounded,
                          selected: offersProv.sortByDistance,
                          onTap: () async {
                            final next = !offersProv.sortByDistance;
                            if (next) {
                              await Provider.of<LocationService>(context, listen: false)
                                  .determinePosition();
                            }
                            if (!mounted) return;
                            offersProv.setSortByDistance(next);
                          },
                        ),
                      ),
                      if (offersProv.selectedSector != null)
                        Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: _buildFloatingCatPill(
                            label: '📍 ${offersProv.selectedSector!} ✕',
                            selected: true,
                            isAccent: true,
                            onTap: () => offersProv.setSectorFilter(null),
                          ),
                        ),
                      ...catProv.activeCategories.map((cat) {
                        final isSelected = offersProv.selectedCategoryId == cat.id;
                        final style = CategoryVisualStyle.resolve(
                        '${cat.id} ${cat.name}',
                        customIcon: cat.icon,
                      );
                        return Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: _buildFloatingCatPill(
                            label: cat.name,
                            icon: style.icon,
                            selected: isSelected,
                            onTap: () => offersProv.setCategoryFilter(isSelected ? null : cat.id),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                ],
              ),
            ),
          ),

          // Bottom Floating Map | List Switcher Pill
          Positioned(
            bottom: 14,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.primaryDark,
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x400A3845),
                      blurRadius: 14,
                      offset: Offset(0, 5),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.map_rounded, size: 14, color: Colors.white),
                          SizedBox(width: 5),
                          Text(
                            'Mapa',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () => setState(() => _isMapView = false),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        child: Text(
                          'Lista (${offers.length})',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    // LIST VIEW MODE (Compact filter bar + OfferCard 2.0)
    return Column(
      children: [
        Container(
          color: AppColors.surfaceOf(context),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: AppColors.elevatedOf(context),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: AppColors.borderOf(context)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.search_rounded,
                              size: 18, color: AppColors.textSecondaryOf(context)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: TextField(
                              controller: _searchController,
                              onChanged: (val) => offersProv.setSearchQuery(val),
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.textPrimaryOf(context),
                              ),
                              decoration: InputDecoration(
                                isDense: true,
                                filled: false,
                                hintText: 'Buscar servicio o sector...',
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(vertical: 9),
                                suffixIconConstraints: const BoxConstraints(maxHeight: 26, maxWidth: 26),
                                suffixIcon: offersProv.searchQuery.isNotEmpty
                                    ? IconButton(
                                        padding: EdgeInsets.zero,
                                        icon: const Icon(Icons.close_rounded, size: 16),
                                        onPressed: () {
                                          _searchController.clear();
                                          offersProv.setSearchQuery('');
                                        },
                                      )
                                    : null,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _showAdvancedFiltersSheet,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: AppColors.secondarySoftOf(context),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: AppColors.secondaryOf(context).withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.tune_rounded,
                              size: 15, color: AppColors.secondaryOf(context)),
                          const SizedBox(width: 4),
                          Text(
                            activeFilterCount > 0 ? 'Filtros ($activeFilterCount)' : 'Filtros',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.secondaryOf(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildFloatingCatPill(
                      label: 'Todas',
                      selected: offersProv.selectedCategoryId == null && !offersProv.onlyFavorites,
                      onTap: () {
                        offersProv.setOnlyFavorites(false);
                        offersProv.setCategoryFilter(null);
                      },
                      elevated: false,
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: _buildFloatingCatPill(
                        label: offersProv.favoritesCount > 0
                            ? 'Favoritos (${offersProv.favoritesCount})'
                            : 'Favoritos',
                        icon: offersProv.onlyFavorites
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        selected: offersProv.onlyFavorites,
                        isAccent: true,
                        elevated: false,
                        onTap: () => offersProv.setOnlyFavorites(!offersProv.onlyFavorites),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: _buildFloatingCatPill(
                        label: 'Cerca de mí',
                        icon: Icons.near_me_rounded,
                        selected: offersProv.sortByDistance,
                        elevated: false,
                        onTap: () async {
                          final next = !offersProv.sortByDistance;
                          if (next) {
                            await Provider.of<LocationService>(context, listen: false)
                                .determinePosition();
                          }
                          if (!mounted) return;
                          offersProv.setSortByDistance(next);
                        },
                      ),
                    ),
                    ...catProv.activeCategories.map((cat) {
                      final isSelected = offersProv.selectedCategoryId == cat.id;
                      final style = CategoryVisualStyle.resolve(
                        '${cat.id} ${cat.name}',
                        customIcon: cat.icon,
                      );
                      return Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: _buildFloatingCatPill(
                          label: cat.name,
                          icon: style.icon,
                          selected: isSelected,
                          elevated: false,
                          onTap: () => offersProv.setCategoryFilter(isSelected ? null : cat.id),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: offers.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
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
                          child: Icon(Icons.search_off_rounded,
                              size: 30, color: AppColors.textSecondaryOf(context)),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'No se encontraron ofertas con estos filtros',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                        ),
                        const SizedBox(height: 6),
                        TextButton.icon(
                          onPressed: () {
                            _searchController.clear();
                            offersProv.clearFilters();
                          },
                          icon: const Icon(Icons.refresh_rounded, size: 17),
                          label: const Text('Restablecer filtros'),
                        ),
                      ],
                    ),
                  ),
                )
              : ResponsiveContent(
                  maxWidth: 900,
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: offers.length,
                    itemBuilder: (context, index) {
                      final offer = offers[index];
                      return OfferCard(
                        offer: offer,
                        onTap: () => _navigateToOfferDetail(offer),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildFloatingCatPill({
    required String label,
    IconData? icon,
    required bool selected,
    required VoidCallback onTap,
    bool isAccent = false,
    bool elevated = true,
  }) {
    final isDark = AppColors.isDark(context);
    final bgColor = selected
        ? (isAccent
            ? AppColors.secondaryOf(context)
            : (isDark ? AppColors.darkPrimary : AppColors.primaryDark))
        : AppColors.surfaceOf(context).withValues(alpha: 0.96);
    final fgColor = selected
        ? (isDark && !isAccent ? const Color(0xFF05181F) : Colors.white)
        : AppColors.textPrimaryOf(context);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6.5),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected ? bgColor : AppColors.borderOf(context),
          ),
          boxShadow: elevated
              ? const [
                  BoxShadow(
                    color: Color(0x1A0A3845),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: fgColor),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                color: fgColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoriesView() {
    final catProv = Provider.of<CategoriesProvider>(context);
    final activeCats = catProv.activeCategories;

    return ResponsiveContent(
      maxWidth: 1120,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Intro Header Card with Official Complete Shield Emblem
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: AppColors.surfaceOf(context),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.borderOf(context)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Red Laboral Riobamba',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimaryOf(context),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Toca un oficio para filtrar por tarea específica y contactar técnicos con conformidad QR.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondaryOf(context),
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                const BrandLogo.badge(size: 52),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Acceso destacado al Ranking de los Prestadores Más Confiables
          Builder(
            builder: (ctx) {
              final auth = Provider.of<AuthProvider>(ctx);
              final ordersProv = Provider.of<OrdersProvider>(ctx);
              final offersProv = Provider.of<OffersProvider>(ctx);
              final topList = ProviderRankingHelper.buildRanking(
                users: auth.allUsers,
                reviews: ordersProv.reviews,
                orders: ordersProv.orders,
                offers: offersProv.allOffers,
              );
              final top3 = topList.take(3).toList();
              return InkWell(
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
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: AppColors.brandGradientOf(ctx),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.24),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.emoji_events_rounded,
                          color: Color(0xFFFBBF24),
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Ranking: Prestadores Más Confiables',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              top3.isNotEmpty
                                  ? 'Top: ${top3.map((e) => "${e.provider.name.split(" ").first} (★${e.averageRating.toStringAsFixed(1)})").join(" • ")}'
                                  : 'Conoce a los técnicos mejor puntuados con conformidad QR.',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'Ver ›',
                        style: TextStyle(
                          color: Color(0xFFFBBF24),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 14),

          // Responsive Bento Grid of Trade Categories (2 cols mobile, 3 tablet, 4 web/desktop)
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final crossAxisCount = width >= 880
                  ? 4
                  : width >= 560
                      ? 3
                      : 2;
              final tileHeight = width >= 560 ? 156.0 : 148.0;

              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: activeCats.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  mainAxisExtent: tileHeight,
                ),
                itemBuilder: (context, idx) {
                  final cat = activeCats[idx];
                  final style = CategoryVisualStyle.resolve(
                    '${cat.id} ${cat.name}',
                    customIcon: cat.icon,
                  );
                  return Material(
                    color: AppColors.surfaceOf(context),
                    borderRadius: BorderRadius.circular(20),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => _showSubcategoriesBottomSheet(cat),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.borderOf(context)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: style.adaptiveSoftBg(context),
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                  child: Icon(style.icon,
                                      color: style.adaptiveAccent(context), size: 22),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppColors.elevatedOf(context),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '${cat.subcategories.length} esp.',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textSecondaryOf(context),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  cat.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimaryOf(context),
                                    height: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Ver tareas →',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: style.adaptiveAccent(context),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildProfileView() {
    final auth = Provider.of<AuthProvider>(context);
    final ordersProv = Provider.of<OrdersProvider>(context);
    final user = auth.currentUser;
    final avatarProvider = resolveImageProvider(user?.photoUrl);
    final myOrders = ordersProv.getOrdersByClient(user?.id ?? '');
    final qrValidatedCount = myOrders.where((o) => o.status == ServiceOrderStatus.completado).length;
    final reviewedCount = myOrders.where((o) => o.clientReviewed).length;

    String identitySubtitle;
    Color identityColor;
    switch (user?.identityStatus) {
      case IdentityStatus.verificado:
        identitySubtitle = '${user?.cedulaNumber ?? ""} • Identidad Verificada';
        identityColor = AppColors.success;
        break;
      case IdentityStatus.pendiente:
        identitySubtitle = '${user?.cedulaNumber ?? ""} • En revisión administrativa';
        identityColor = AppColors.warning;
        break;
      case IdentityStatus.rechazado:
        identitySubtitle = 'Rechazada • Toca para volver a subir';
        identityColor = AppColors.error;
        break;
      default:
        identitySubtitle = 'Opcional • Toca para verificar tu cédula';
        identityColor = AppColors.primary;
        break;
    }

    return SingleChildScrollView(
      child: Column(
        children: [
          // Andean Hero Profile Banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 38),
            decoration: BoxDecoration(
              gradient: AppColors.brandGradientOf(context),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: CircleAvatar(
                    radius: 38,
                    backgroundColor: AppColors.sand,
                    backgroundImage: avatarProvider,
                    child: avatarProvider == null
                        ? Text(
                            (user != null && user.name.isNotEmpty)
                                ? user.name[0].toUpperCase()
                                : 'U',
                            style: const TextStyle(
                              fontSize: 28,
                              color: AppColors.primaryDark,
                              fontWeight: FontWeight.w900,
                            ),
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  user?.name ?? 'Cliente',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  user?.email ?? '',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.80),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Cliente FleaMarket • Riobamba',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),

          Transform.translate(
            offset: const Offset(0, -20),
            child: ResponsiveContent(
              maxWidth: 740,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  // 3-Counter Activity Strip
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceOf(context),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.borderOf(context)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x16041218),
                          blurRadius: 12,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        _buildProfileStat('${myOrders.length}', 'Solicitudes',
                            AppColors.textPrimaryOf(context)),
                        Container(width: 1, height: 30, color: AppColors.borderOf(context)),
                        _buildProfileStat('$qrValidatedCount', 'Validados QR',
                            AppColors.primaryOf(context)),
                        Container(width: 1, height: 30, color: AppColors.borderOf(context)),
                        _buildProfileStat('$reviewedCount', 'Reseñas',
                            AppColors.secondaryOf(context)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Clean Grouped Details Card
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surfaceOf(context),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.borderOf(context)),
                    ),
                    child: Column(
                      children: [
                        if (user?.bio != null && user!.bio!.isNotEmpty) ...[
                          ListTile(
                            leading: Icon(Icons.info_outline_rounded,
                                color: AppColors.primaryOf(context)),
                            title: Text('Sobre Mí',
                                style: TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.textSecondaryOf(context))),
                            subtitle: Text(
                              user.bio!,
                              style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimaryOf(context)),
                            ),
                          ),
                          const Divider(height: 1),
                        ],
                        ListTile(
                          leading: Icon(Icons.phone_in_talk_rounded,
                              color: AppColors.primaryOf(context)),
                          title: Text('WhatsApp / Celular',
                              style: TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textSecondaryOf(context))),
                          subtitle: Text(
                            user?.phone.isNotEmpty == true ? user!.phone : 'No registrado',
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimaryOf(context)),
                          ),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: Icon(Icons.place_rounded,
                              color: AppColors.primaryOf(context)),
                          title: Text('Ciudad',
                              style: TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textSecondaryOf(context))),
                          subtitle: Text(
                            'Riobamba, Chimborazo - Ecuador',
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimaryOf(context)),
                          ),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: Icon(
                            user?.isVerified == true ? Icons.verified_user_rounded : Icons.badge_outlined,
                            color: identityColor,
                          ),
                          title: Text('Verificación de Cédula',
                              style: TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textSecondaryOf(context))),
                          subtitle: Text(
                            identitySubtitle,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: identityColor,
                              fontSize: 12.5,
                            ),
                          ),
                          trailing: Icon(Icons.chevron_right_rounded,
                              color: AppColors.textSecondaryOf(context)),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const IdentityUploadScreen()),
                            );
                          },
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: Icon(Icons.edit_outlined,
                              color: AppColors.primaryOf(context)),
                          title: Text(
                            'Editar mis datos y foto de perfil',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primaryOf(context),
                            ),
                          ),
                          trailing: Icon(Icons.chevron_right_rounded,
                              color: AppColors.primaryOf(context)),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const EditProfileScreen()),
                            );
                          },
                        ),
                        const Divider(height: 1),
                        Consumer<ThemeProvider>(
                          builder: (_, themeProv, _) => SwitchListTile.adaptive(
                            secondary: Icon(
                              themeProv.isDarkMode
                                  ? Icons.dark_mode_rounded
                                  : Icons.light_mode_rounded,
                              color: AppColors.primary,
                            ),
                            title: const Text(
                              'Modo Oscuro Andino',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                            ),
                            subtitle: const Text(
                              'Tema nocturno en Petróleo y Terracota',
                              style: TextStyle(fontSize: 11.5),
                            ),
                            value: themeProv.isDarkMode,
                            onChanged: themeProv.toggleDarkMode,
                          ),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(Icons.auto_awesome_outlined, color: AppColors.secondary),
                          title: const Text(
                            'Ver guía de bienvenida',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (ctx) => OnboardingScreen(
                                  onComplete: () => Navigator.pop(ctx),
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  SizedBox(
                    width: double.infinity,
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
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileStat(String value, String label, Color color) {
    return Expanded(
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
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondaryOf(context),
            ),
          ),
        ],
      ),
    );
  }
}
