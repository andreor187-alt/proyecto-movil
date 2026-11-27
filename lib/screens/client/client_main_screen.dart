import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/service_offer_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/offers_provider.dart';
import '../../providers/categories_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../widgets/riobamba_map_widget.dart';
import '../../widgets/offer_card.dart';
import 'offer_detail_screen.dart';
import 'client_orders_screen.dart';
import '../profile/edit_profile_screen.dart';
import '../../services/location_service.dart';

class ClientMainScreen extends StatefulWidget {
  const ClientMainScreen({super.key});

  @override
  State<ClientMainScreen> createState() => _ClientMainScreenState();
}

class _ClientMainScreenState extends State<ClientMainScreen> {
  int _currentIndex = 0;
  bool _isMapView = true; // Toggle between interactive OpenStreetMap and List view
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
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

  void _showAdvancedFiltersSheet() {
    final offersProv = Provider.of<OffersProvider>(context, listen: false);
    final locService = Provider.of<LocationService>(context, listen: false);

    double tempMaxPrice = offersProv.maxPrice ?? 35.0;
    bool enablePriceFilter = offersProv.maxPrice != null;

    double tempMaxDistance = offersProv.maxDistanceKm ?? 5.0;
    bool enableDistanceFilter = offersProv.maxDistanceKm != null;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final hasGps = locService.currentPosition != null;

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.tune, color: AppColors.primary),
                            SizedBox(width: 8),
                            Text(
                              'Filtros de Precio y Distancia',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        if (enablePriceFilter || enableDistanceFilter)
                          TextButton(
                            onPressed: () {
                              setSheetState(() {
                                enablePriceFilter = false;
                                enableDistanceFilter = false;
                              });
                              offersProv.clearAdvancedFilters();
                            },
                            child: const Text('Limpiar Todo', style: TextStyle(fontSize: 12, color: Colors.red)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Filtro 1: Precio Referencial
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.payments_outlined, size: 18, color: Colors.green),
                            SizedBox(width: 6),
                            Text(
                              'Precio Máximo Referencial',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ],
                        ),
                        Switch(
                          value: enablePriceFilter,
                          activeThumbColor: AppColors.primary,
                          onChanged: (val) {
                            setSheetState(() {
                              enablePriceFilter = val;
                            });
                          },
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
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.green),
                          ),
                        ],
                      ),
                      Slider(
                        value: tempMaxPrice,
                        min: 5.0,
                        max: 60.0,
                        divisions: 11,
                        label: '\$${tempMaxPrice.toInt()}',
                        activeColor: Colors.green,
                        onChanged: (val) {
                          setSheetState(() {
                            tempMaxPrice = val;
                          });
                        },
                      ),
                    ] else
                      const Text(
                        'Sin límite de precio referencial',
                        style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                      ),

                    const Divider(height: 24),

                    // Filtro 2: Distancia GPS
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.near_me_outlined, size: 18, color: Colors.blue),
                            SizedBox(width: 6),
                            Text(
                              'Distancia GPS Máxima',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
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
                            setSheetState(() {
                              enableDistanceFilter = val;
                            });
                          },
                        ),
                      ],
                    ),
                    if (enableDistanceFilter) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Radio en Riobamba:', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                          Text(
                            'Hasta ${tempMaxDistance.toInt()} km',
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.blue),
                          ),
                        ],
                      ),
                      Slider(
                        value: tempMaxDistance,
                        min: 1.0,
                        max: 15.0,
                        divisions: 14,
                        label: '${tempMaxDistance.toInt()} km',
                        activeColor: Colors.blue,
                        onChanged: (val) {
                          setSheetState(() {
                            tempMaxDistance = val;
                          });
                        },
                      ),
                      if (!hasGps)
                        Container(
                          margin: const EdgeInsets.only(top: 6),
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.amber.shade200),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.location_searching, size: 16, color: Colors.orange),
                              const SizedBox(width: 6),
                              const Expanded(
                                child: Text(
                                  'Activa el GPS para calcular la distancia desde tu posición.',
                                  style: TextStyle(fontSize: 11, color: Colors.brown),
                                ),
                              ),
                              TextButton(
                                onPressed: () async {
                                  await locService.determinePosition();
                                  setSheetState(() {});
                                },
                                child: const Text('Activar GPS', style: TextStyle(fontSize: 11)),
                              ),
                            ],
                          ),
                        ),
                    ] else
                      const Text(
                        'Cualquier distancia en la ciudad',
                        style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                      ),

                    const SizedBox(height: 20),

                    // Botón Aplicar
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          offersProv.setAdvancedFilters(
                            maxPrice: enablePriceFilter ? tempMaxPrice : null,
                            maxDistanceKm: enableDistanceFilter ? tempMaxDistance : null,
                          );
                          Navigator.pop(sheetCtx);
                        },
                        icon: const Icon(Icons.check),
                        label: const Text('Aplicar Filtros', style: TextStyle(fontWeight: FontWeight.bold)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showNotificationsDialog() {
    final notifProv = Provider.of<NotificationsProvider>(context, listen: false);
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final userNotifs = notifProv.getNotificationsForUser(auth.currentUser?.id ?? '');

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Notificaciones Push (FCM)'),
              TextButton(
                onPressed: () {
                  notifProv.markAllAsRead(auth.currentUser?.id ?? '');
                },
                child: const Text('Marcar Leídas', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: userNotifs.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('No tienes notificaciones pendientes.'),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: userNotifs.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (_, index) {
                      final n = userNotifs[index];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: n.isRead
                              ? Colors.grey.shade200
                              : AppColors.primaryLight.withValues(alpha: 0.2),
                          child: Icon(
                            n.type == 'verification'
                                ? Icons.verified_user
                                : n.type == 'order'
                                    ? Icons.handshake
                                    : Icons.notifications,
                            color: n.isRead ? Colors.grey : AppColors.primary,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          n.title,
                          style: TextStyle(
                            fontWeight: n.isRead ? FontWeight.normal : FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        subtitle: Text(
                          n.message,
                          style: const TextStyle(fontSize: 11),
                        ),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cerrar'),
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
    final unreadCount = notifProv.getUnreadCount(auth.currentUser?.id ?? '');

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'FleaMarket Riobamba',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Text(
              'Cliente: ${auth.currentUser?.name ?? "Consumidor"}',
              style: const TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_outlined),
                tooltip: 'Notificaciones',
                onPressed: _showNotificationsDialog,
              ),
              if (unreadCount > 0)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '$unreadCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: [
          _buildExploreView(),
          _buildCategoriesView(),
          const ClientOrdersScreen(),
          _buildProfileView(),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.explore),
            label: 'Explorar',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.category_outlined),
            label: 'Categorías',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.assignment_outlined),
            label: 'Mis Trabajos',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            label: 'Mi Perfil',
          ),
        ],
      ),
    );
  }

  Widget _buildExploreView() {
    final offersProv = Provider.of<OffersProvider>(context);
    final catProv = Provider.of<CategoriesProvider>(context);
    final offers = offersProv.filteredOffers;

    return Column(
      children: [
        // Top Search Bar & Toggle View
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          color: Colors.white,
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (val) => offersProv.setSearchQuery(val),
                      decoration: InputDecoration(
                        hintText: 'Buscar plomero, electricista en Riobamba...',
                        prefixIcon: const Icon(Icons.search, size: 20),
                        suffixIcon: offersProv.searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  offersProv.setSearchQuery('');
                                },
                              )
                            : null,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Botón Filtros Avanzados (Precio / Distancia)
                  Stack(
                    alignment: Alignment.topRight,
                    children: [
                      IconButton.filledTonal(
                        icon: const Icon(Icons.tune_rounded),
                        tooltip: 'Filtros de Precio y Distancia GPS',
                        onPressed: _showAdvancedFiltersSheet,
                      ),
                      if (offersProv.hasAdvancedFilters)
                        Positioned(
                          right: 6,
                          top: 6,
                          child: Container(
                            width: 9,
                            height: 9,
                            decoration: const BoxDecoration(
                              color: Colors.red,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 6),
                  // Toggle Map / List
                  IconButton.filledTonal(
                    icon: Icon(_isMapView ? Icons.view_list_rounded : Icons.map_rounded),
                    tooltip: _isMapView ? 'Ver en Lista' : 'Ver en Mapa',
                    onPressed: () {
                      setState(() {
                        _isMapView = !_isMapView;
                      });
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Horizontal Category Chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    FilterChip(
                      label: const Text('Todas'),
                      selected: offersProv.selectedCategoryId == null,
                      onSelected: (_) => offersProv.setCategoryFilter(null),
                    ),
                    const SizedBox(width: 6),
                    ...catProv.activeCategories.map((cat) {
                      final isSelected = offersProv.selectedCategoryId == cat.id;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FilterChip(
                          avatar: Icon(cat.icon, size: 16),
                          label: Text(cat.name),
                          selected: isSelected,
                          onSelected: (_) {
                            offersProv.setCategoryFilter(isSelected ? null : cat.id);
                          },
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 4),

              // Sector Filter Chips in Riobamba
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    const Text('Sectores: ', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                    ...['Centro', 'ESPOCH', 'UNACH', 'San Alfonso', 'Bellavista', 'La Dolorosa', 'Terminal'].map((sec) {
                      final isSelected = offersProv.selectedSector == sec;
                      return Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: ActionChip(
                          label: Text(sec, style: TextStyle(fontSize: 11, color: isSelected ? Colors.white : Colors.black87)),
                          backgroundColor: isSelected ? AppColors.primary : Colors.grey.shade100,
                          onPressed: () {
                            offersProv.setSectorFilter(isSelected ? null : sec);
                          },
                        ),
                      );
                    }),
                  ],
                ),
              ),

              // Badges de Filtros Avanzados Activos (si existen)
              if (offersProv.hasAdvancedFilters)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        const Text('Activos: ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                        if (offersProv.maxPrice != null)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: InputChip(
                              avatar: const Icon(Icons.payments, size: 13, color: Colors.green),
                              label: Text('≤ \$${offersProv.maxPrice!.toInt()}'),
                              labelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                              onDeleted: () => offersProv.setMaxPrice(null),
                              deleteIconColor: Colors.grey,
                            ),
                          ),
                        if (offersProv.maxDistanceKm != null)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: InputChip(
                              avatar: const Icon(Icons.near_me, size: 13, color: Colors.blue),
                              label: Text('≤ ${offersProv.maxDistanceKm!.toInt()} km'),
                              labelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                              onDeleted: () => offersProv.setMaxDistanceKm(null),
                              deleteIconColor: Colors.grey,
                            ),
                          ),
                        TextButton(
                          onPressed: () => offersProv.clearAdvancedFilters(),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text('Limpiar', style: TextStyle(fontSize: 11, color: Colors.red)),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),

        // Body: Map or List
        Expanded(
          child: _isMapView
              ? RiobambaMapWidget(
                  offers: offers,
                  onOfferTap: _navigateToOfferDetail,
                )
              : offers.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.search_off, size: 54, color: Colors.grey.shade400),
                          const SizedBox(height: 10),
                          const Text(
                            'No se encontraron ofertas con estos filtros.',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          TextButton(
                            onPressed: () {
                              _searchController.clear();
                              offersProv.clearFilters();
                            },
                            child: const Text('Restablecer Filtros'),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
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
      ],
    );
  }

  Widget _buildCategoriesView() {
    final catProv = Provider.of<CategoriesProvider>(context);
    final offersProv = Provider.of<OffersProvider>(context);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Catálogo de Especialidades Laborales en Riobamba',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        const Text(
          'Explora oficios calificados y solicita trabajadores con validación QR.',
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 16),
        ...catProv.activeCategories.map((cat) {
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ExpansionTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                child: Icon(cat.icon, color: AppColors.primary),
              ),
              title: Text(
                cat.name,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              subtitle: Text(
                '${cat.subcategories.length} subcategorías',
                style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cat.description,
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: cat.subcategories.map((sub) {
                          return ActionChip(
                            label: Text(sub, style: const TextStyle(fontSize: 11)),
                            onPressed: () {
                              offersProv.setCategoryFilter(cat.id);
                              offersProv.setSearchQuery(sub);
                              setState(() {
                                _currentIndex = 0;
                                _isMapView = false;
                              });
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildProfileView() {
    final auth = Provider.of<AuthProvider>(context);
    final user = auth.currentUser;
    final photoUrl = user?.photoUrl;
    final hasPhoto = photoUrl != null && photoUrl.isNotEmpty;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          CircleAvatar(
            radius: 44,
            backgroundColor: AppColors.primary,
            backgroundImage: hasPhoto ? NetworkImage(photoUrl) : null,
            child: !hasPhoto
                ? Text(
                    (user != null && user.name.isNotEmpty) ? user.name[0].toUpperCase() : 'U',
                    style: const TextStyle(fontSize: 34, color: Colors.white, fontWeight: FontWeight.bold),
                  )
                : null,
          ),
          const SizedBox(height: 12),
          Text(
            user?.name ?? 'Usuario',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          Text(
            user?.email ?? '',
            style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue.shade200),
            ),
            child: const Text(
              'Rol: Usuario Cliente / Consumidor',
              style: TextStyle(fontSize: 11, color: Colors.blue, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 16),

          // Botón Editar Perfil
          ElevatedButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const EditProfileScreen()),
              );
            },
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Editar Perfil'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(44),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
          const SizedBox(height: 18),

          Card(
            child: Column(
              children: [
                if (user?.bio != null && user!.bio!.isNotEmpty) ...[
                  ListTile(
                    leading: const Icon(Icons.info_outline, color: AppColors.primary),
                    title: const Text('Sobre Mí', style: TextStyle(fontSize: 13)),
                    subtitle: Text(user.bio!, style: const TextStyle(fontWeight: FontWeight.w500)),
                  ),
                  const Divider(height: 1),
                ],
                ListTile(
                  leading: const Icon(Icons.phone, color: AppColors.primary),
                  title: const Text('Teléfono de Contacto', style: TextStyle(fontSize: 13)),
                  subtitle: Text(
                    user?.phone.isNotEmpty == true ? user!.phone : 'No registrado',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.badge, color: AppColors.primary),
                  title: const Text('Cédula de Identidad', style: TextStyle(fontSize: 13)),
                  subtitle: Text(
                    user?.cedulaNumber?.isNotEmpty == true
                        ? user!.cedulaNumber!
                        : 'No registrada',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.location_city, color: AppColors.primary),
                  title: const Text('Ciudad de Residencia', style: TextStyle(fontSize: 13)),
                  subtitle: const Text('Riobamba, Chimborazo - Ecuador', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          OutlinedButton.icon(
            onPressed: () => auth.logout(),
            icon: const Icon(Icons.logout, color: Colors.red),
            label: const Text('Cerrar Sesión', style: TextStyle(color: Colors.red)),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Colors.red),
              minimumSize: const Size.fromHeight(48),
            ),
          ),
        ],
      ),
    );
  }
}
