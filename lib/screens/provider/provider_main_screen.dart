import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/user_model.dart';
import '../../models/service_order_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/offers_provider.dart';
import '../../providers/orders_provider.dart';
import '../../providers/notifications_provider.dart';
import 'create_offer_screen.dart';
import 'identity_upload_screen.dart';
import 'qr_display_dialog.dart';
import '../profile/edit_profile_screen.dart';
import '../../widgets/star_rating_widget.dart';

class ProviderMainScreen extends StatefulWidget {
  const ProviderMainScreen({super.key});

  @override
  State<ProviderMainScreen> createState() => _ProviderMainScreenState();
}

class _ProviderMainScreenState extends State<ProviderMainScreen> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final notifProv = Provider.of<NotificationsProvider>(context);
    final user = auth.currentUser;
    final unreadCount = notifProv.getUnreadCount(user?.id ?? '');

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Panel del Prestador',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Row(
              children: [
                Text(
                  user?.name ?? 'Técnico Independiente',
                  style: const TextStyle(fontSize: 11, color: Colors.white70),
                ),
                if (user?.isVerified == true) ...[
                  const SizedBox(width: 4),
                  const Icon(Icons.verified, size: 13, color: Colors.white),
                ],
              ],
            ),
          ],
        ),
        actions: [
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.notifications_outlined),
                onPressed: () {
                  _showNotifications(user?.id ?? '');
                },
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
          _buildOffersTab(),
          _buildClientRequestsTab(),
          _buildProfileTab(),
        ],
      ),
      floatingActionButton: _currentIndex == 0
          ? FloatingActionButton.extended(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CreateOfferScreen()),
                );
              },
              icon: const Icon(Icons.add),
              label: const Text('Nueva Oferta'),
            )
          : null,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.storefront_outlined),
            activeIcon: Icon(Icons.storefront),
            label: 'Mis Ofertas',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.qr_code_2_outlined),
            activeIcon: Icon(Icons.qr_code_2),
            label: 'Trabajos & QR',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: 'Mi Perfil & Cédula',
          ),
        ],
      ),
    );
  }

  Widget _buildOffersTab() {
    final auth = Provider.of<AuthProvider>(context);
    final offersProv = Provider.of<OffersProvider>(context);
    final user = auth.currentUser;
    final myOffers = offersProv.getOffersByProvider(user?.id ?? '');

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Security verification alert if not verified
        if (user?.identityStatus != IdentityStatus.verificado)
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: user?.identityStatus == IdentityStatus.pendiente
                  ? Colors.amber.shade50
                  : Colors.orange.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: user?.identityStatus == IdentityStatus.pendiente
                    ? Colors.amber.shade300
                    : Colors.orange.shade300,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  user?.identityStatus == IdentityStatus.pendiente
                      ? Icons.hourglass_top
                      : Icons.warning_amber_rounded,
                  color: Colors.orange.shade900,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.identityStatus == IdentityStatus.pendiente
                            ? 'Cédula en Revisión Administrativa'
                            : 'Certifica tu Identidad con Cédula',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: Colors.orange.shade900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user?.identityStatus == IdentityStatus.pendiente
                            ? 'El administrador está validando tu documento para otorgarte la insignia de confianza.'
                            : 'Sube tu documento de identidad para generar mayor confianza en los clientes de Riobamba.',
                        style: const TextStyle(fontSize: 11, color: Colors.black87),
                      ),
                    ],
                  ),
                ),
                if (user?.identityStatus != IdentityStatus.pendiente)
                  TextButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const IdentityUploadScreen(),
                        ),
                      );
                    },
                    child: const Text('Subir'),
                  ),
              ],
            ),
          ),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Publicaciones Activas (${myOffers.length})',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            Text(
              'Riobamba, EC',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ],
        ),
        const SizedBox(height: 10),

        if (myOffers.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Column(
                children: [
                  Icon(Icons.handyman_outlined, size: 54, color: Colors.grey.shade400),
                  const SizedBox(height: 10),
                  const Text(
                    'No tienes ofertas publicadas todavía.',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Toca en "Nueva Oferta" para publicar tus servicios ocasionales.',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
          )
        else
          ...myOffers.map((offer) {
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
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            offer.categoryName,
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        Text(
                          'Ref. \$${offer.priceRef.toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: Colors.green,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      offer.title,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      offer.description,
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.location_on, size: 14, color: Colors.redAccent),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            offer.sectorName,
                            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Switch.adaptive(
                              value: offer.isActive,
                              onChanged: (_) {
                                offersProv.toggleOfferStatus(offer.id);
                              },
                            ),
                            Text(
                              offer.isActive ? 'Visible' : 'Pausada',
                              style: TextStyle(
                                fontSize: 12,
                                color: offer.isActive ? Colors.green : Colors.grey,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 20),
                              tooltip: 'Editar',
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => CreateOfferScreen(initialOffer: offer),
                                  ),
                                );
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 20, color: Colors.redAccent),
                              tooltip: 'Eliminar',
                              onPressed: () {
                                offersProv.deleteOffer(offer.id);
                              },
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

  void _showCancelOrderDialog(ServiceOrder order) {
    final reasonController = TextEditingController();
    bool isCancelling = false;

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Row(
                children: [
                  CircleAvatar(
                    backgroundColor: Colors.redAccent,
                    radius: 18,
                    child: Icon(Icons.cancel_outlined, color: Colors.white, size: 22),
                  ),
                  SizedBox(width: 10),
                  Text('Cancelar Solicitud', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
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
                      'Indica el motivo. Se notificará en tiempo real al cliente:',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: reasonController,
                      maxLines: 2,
                      decoration: InputDecoration(
                        hintText: 'Ej. Inconveniente de horario / Falta de material',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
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
                                backgroundColor: Colors.orange,
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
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

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Trabajos y Conformidad con Código QR',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        const Text(
          'Al finalizar cada labor, muestra el código QR generado para que el cliente lo escanee.',
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 14),

        if (myJobs.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Column(
                children: [
                  Icon(Icons.assignment_turned_in_outlined, size: 54, color: Colors.grey.shade400),
                  const SizedBox(height: 10),
                  const Text('No tienes solicitudes de clientes activas.'),
                ],
              ),
            ),
          )
        else
          ...myJobs.map((order) {
            final isCompleted = order.status == ServiceOrderStatus.completado;
            final isCancelled = order.status == ServiceOrderStatus.cancelado;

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
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: isCancelled
                                ? Colors.red.shade50
                                : isCompleted
                                    ? Colors.green.shade50
                                    : Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isCancelled
                                ? 'Cancelado'
                                : isCompleted
                                    ? 'Validado con QR'
                                    : 'En Progreso',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: isCancelled
                                  ? Colors.red.shade800
                                  : isCompleted
                                      ? Colors.green.shade800
                                      : Colors.blue.shade800,
                            ),
                          ),
                        ),
                        Text(
                          '\$${order.agreedPrice.toStringAsFixed(0)}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: isCancelled ? Colors.grey : Colors.green,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      order.offerTitle,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Cliente: ${order.clientName}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 12),

                    // Actions / Status detail
                    if (isCancelled) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.cancel_outlined, size: 16, color: Colors.red),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                order.cancellationReason?.isNotEmpty == true
                                    ? 'Motivo: "${order.cancellationReason}"'
                                    : 'Este servicio fue cancelado.',
                                style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.red),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else if (!isCompleted) ...[
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () => QrDisplayDialog.show(context, order),
                              icon: const Icon(Icons.qr_code_2, size: 18),
                              label: const Text('Mostrar Código QR'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: () => _showCancelOrderDialog(order),
                            icon: const Icon(Icons.cancel_outlined, size: 16, color: Colors.red),
                            label: const Text('Cancelar', style: TextStyle(color: Colors.red, fontSize: 12)),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Colors.red),
                            ),
                          ),
                        ],
                      ),
                    ] else
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.verified, color: Colors.green, size: 18),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Trabajo validado por el cliente mediante escaneo óptico.',
                                style: TextStyle(fontSize: 11, color: Colors.green, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildProfileTab() {
    final auth = Provider.of<AuthProvider>(context);
    final ordersProv = Provider.of<OrdersProvider>(context);
    final user = auth.currentUser;
    final reviews = ordersProv.getReviewsForProvider(user?.id ?? '');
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
                    (user != null && user.name.isNotEmpty) ? user.name[0].toUpperCase() : 'P',
                    style: const TextStyle(fontSize: 34, color: Colors.white, fontWeight: FontWeight.bold),
                  )
                : null,
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                user?.name ?? '',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              if (user?.isVerified == true) ...[
                const SizedBox(width: 6),
                const Icon(Icons.verified, color: Colors.blue, size: 20),
              ],
            ],
          ),
          Text(
            user?.email ?? '',
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          if (user != null && user.phone.isNotEmpty) ...[
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.phone, size: 14, color: AppColors.primary),
                const SizedBox(width: 4),
                Text(
                  user.phone,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ],
          if (user != null && user.bio != null && user.bio!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                user.bio!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
              ),
            ),
          ],
          const SizedBox(height: 14),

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
              minimumSize: const Size.fromHeight(42),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
          const SizedBox(height: 14),

          // Rating summary card
          Card(
            color: Colors.amber.shade50,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Column(
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.star, color: Colors.amber, size: 22),
                          const SizedBox(width: 4),
                          Text(
                            user?.rating.toStringAsFixed(1) ?? '5.0',
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const Text('Reputación', style: TextStyle(fontSize: 11)),
                    ],
                  ),
                  Container(height: 30, width: 1, color: Colors.amber.shade200),
                  Column(
                    children: [
                      Text(
                        '${reviews.length}',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                      const Text('Reseñas QR', style: TextStyle(fontSize: 11)),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Identity status action card
          Card(
            child: ListTile(
              leading: Icon(
                user?.isVerified == true ? Icons.verified_user : Icons.shield_outlined,
                color: user?.isVerified == true ? Colors.green : Colors.orange,
              ),
              title: const Text('Certificación de Cédula (Seguridad)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
              subtitle: Text(
                user?.isVerified == true
                    ? 'Documento aprobado por la administración.'
                    : 'Sube tu cédula para validar tu perfil en Riobamba.',
                style: const TextStyle(fontSize: 11),
              ),
              trailing: const Icon(Icons.arrow_forward_ios, size: 14),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const IdentityUploadScreen()),
                );
              },
            ),
          ),
          const SizedBox(height: 16),

          // Reviews List
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Comentarios de Clientes (${reviews.length})',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
            ],
          ),
          const SizedBox(height: 10),

          if (reviews.isEmpty)
            const Text(
              'Aún no registras calificaciones de trabajos completados.',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
            )
          else
            ...reviews.map((r) {
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(r.clientName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        StarRatingWidget(rating: r.rating, size: 13),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(r.comment, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  ],
                ),
              );
            }),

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

  void _showNotifications(String userId) {
    final notifProv = Provider.of<NotificationsProvider>(context, listen: false);
    final userNotifs = notifProv.getNotificationsForUser(userId);

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Notificaciones en Tiempo Real'),
          content: SizedBox(
            width: double.maxFinite,
            child: userNotifs.isEmpty
                ? const Text('No tienes notificaciones.')
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: userNotifs.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (_, i) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(userNotifs[i].title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      subtitle: Text(userNotifs[i].message, style: const TextStyle(fontSize: 11)),
                    ),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                notifProv.markAllAsRead(userId);
                Navigator.pop(ctx);
              },
              child: const Text('Marcar Leídas y Cerrar'),
            ),
          ],
        );
      },
    );
  }
}
