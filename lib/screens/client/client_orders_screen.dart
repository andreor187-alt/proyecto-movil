import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/direct_launcher.dart';
import '../../models/service_order_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/orders_provider.dart';
import '../qr/qr_scanner_screen.dart';
import '../../widgets/star_rating_widget.dart';

class ClientOrdersScreen extends StatefulWidget {
  const ClientOrdersScreen({super.key});

  @override
  State<ClientOrdersScreen> createState() => _ClientOrdersScreenState();
}

class _ClientOrdersScreenState extends State<ClientOrdersScreen> {
  void _openReviewDialog(ServiceOrder order) {
    double selectedRating = 5.0;
    final commentController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            return AlertDialog(
              title: const Text('Calificar Servicio Ocasional'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '¿Cómo calificarías el trabajo realizado por ${order.providerName}?',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    StarRatingWidget(
                      rating: selectedRating,
                      size: 36,
                      isInteractive: true,
                      onRatingChanged: (newRating) {
                        setDialogState(() {
                          selectedRating = newRating;
                        });
                      },
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${selectedRating.toInt()} de 5 Estrellas',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Colors.amber,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: commentController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Comentario u opinión *',
                        hintText: 'Puntualidad, calidad del trabajo, amabilidad...',
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Omitir'),
                ),
                ElevatedButton(
                  onPressed: () {
                    final comment = commentController.text.trim();
                    if (comment.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Por favor escribe un breve comentario'),
                          backgroundColor: AppColors.error,
                        ),
                      );
                      return;
                    }

                    final ordersProv = Provider.of<OrdersProvider>(context, listen: false);
                    final auth = Provider.of<AuthProvider>(context, listen: false);

                    ordersProv.addReview(
                      orderId: order.id,
                      clientId: order.clientId,
                      clientName: order.clientName,
                      providerId: order.providerId,
                      offerTitle: order.offerTitle,
                      rating: selectedRating,
                      comment: comment,
                    );

                    // Update provider overall rating
                    auth.updateProviderRating(order.providerId, selectedRating);

                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('¡Reseña publicada con éxito! Gracias por calificar.'),
                        backgroundColor: AppColors.success,
                      ),
                    );
                  },
                  child: const Text('Publicar Calificación'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _scanQr(ServiceOrder order) async {
    final scanned = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => QrScannerScreen(expectedToken: order.qrVerificationCode),
      ),
    );

    if (scanned == true && mounted) {
      // Prompt review dialog immediately
      _openReviewDialog(order);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final ordersProv = Provider.of<OrdersProvider>(context);
    final userId = auth.currentUser?.id ?? '';
    final myOrders = ordersProv.getOrdersByClient(userId);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis Solicitudes y Trabajos'),
      ),
      body: myOrders.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.assignment_outlined, size: 64, color: Colors.grey.shade400),
                  const SizedBox(height: 14),
                  const Text(
                    'No tienes servicios solicitados actualmente.',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Explora las ofertas en Riobamba y contrata a técnicos confiables.',
                    style: TextStyle(fontSize: 13, color: AppColors.textMuted),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              itemCount: myOrders.length,
              itemBuilder: (context, index) {
                final order = myOrders[index];
                return _buildOrderCard(order);
              },
            ),
    );
  }

  Widget _buildOrderCard(ServiceOrder order) {
    Color statusColor;
    String statusText;
    IconData statusIcon;

    switch (order.status) {
      case ServiceOrderStatus.pendiente:
        statusColor = Colors.orange;
        statusText = 'Pendiente de Inicio';
        statusIcon = Icons.hourglass_top;
        break;
      case ServiceOrderStatus.enProgreso:
        statusColor = Colors.blue;
        statusText = 'En Progreso';
        statusIcon = Icons.engineering;
        break;
      case ServiceOrderStatus.completado:
        statusColor = Colors.green;
        statusText = 'Validado por QR (Completado)';
        statusIcon = Icons.check_circle;
        break;
      case ServiceOrderStatus.cancelado:
        statusColor = Colors.red;
        statusText = 'Cancelado';
        statusIcon = Icons.cancel;
        break;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status and Date
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    children: [
                      Icon(statusIcon, size: 14, color: statusColor),
                      const SizedBox(width: 4),
                      Text(
                        statusText,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: statusColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  DateFormat('dd/MM/yyyy').format(order.createdAt),
                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Title
            Text(
              order.offerTitle,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              'Categoría: ${order.categoryName}',
              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 10),

            // Worker info and agreed price
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Prestador asignado:',
                        style: TextStyle(fontSize: 10, color: AppColors.textMuted),
                      ),
                      Text(
                        order.providerName,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text(
                        'Precio Acordado:',
                        style: TextStyle(fontSize: 10, color: AppColors.textMuted),
                      ),
                      Text(
                        '\$${order.agreedPrice.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: Colors.green,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Contact shortcuts
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () {
                    DirectLauncher.openWhatsApp(
                      context: context,
                      phoneNumber: order.providerPhone,
                      message: 'Hola ${order.providerName}, sobre el servicio "${order.offerTitle}".',
                    );
                  },
                  icon: const Icon(Icons.chat, size: 16, color: Colors.green),
                  label: const Text('WhatsApp', style: TextStyle(color: Colors.green, fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.green),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () {
                    DirectLauncher.makePhoneCall(
                      context: context,
                      phoneNumber: order.providerPhone,
                    );
                  },
                  icon: const Icon(Icons.phone, size: 16, color: AppColors.primary),
                  label: const Text('Llamar', style: TextStyle(color: AppColors.primary, fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.primary),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Action based on status
            if (order.status == ServiceOrderStatus.enProgreso) ...[
              const Divider(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _scanQr(order),
                  icon: const Icon(Icons.qr_code_scanner, color: Colors.white),
                  label: const Text('Escanear QR para Validar Conformidad'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ] else if (order.status == ServiceOrderStatus.completado) ...[
              const Divider(height: 16),
              if (!order.clientReviewed)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _openReviewDialog(order),
                    icon: const Icon(Icons.star, color: Colors.amber),
                    label: const Text('Dejar Reseña y Calificar (1-5 ⭐)'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.amber.shade800,
                      foregroundColor: Colors.white,
                    ),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check, size: 16, color: Colors.green),
                      SizedBox(width: 6),
                      Text(
                        '¡Trabajo calificado con éxito!',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.green,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
