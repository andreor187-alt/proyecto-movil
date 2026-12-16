import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../models/service_order_model.dart';
import '../providers/auth_provider.dart';
import '../providers/notifications_provider.dart';
import '../providers/orders_provider.dart';
import '../services/content_moderation_service.dart';
import 'star_rating_widget.dart';

/// Diálogo único y a prueba de duplicados para calificar un servicio validado por QR.
/// Actualiza la reseña en Firestore, el promedio exacto del prestador y notifica al técnico
/// en una sola confirmación.
class ReviewOrderDialog {
  static Future<bool> show(BuildContext context, ServiceOrder order) async {
    final ordersProv = Provider.of<OrdersProvider>(context, listen: false);
    if (ordersProv.hasReviewForOrder(order.id)) {
      return false;
    }

    double selectedRating = 5.0;
    final commentController = TextEditingController();
    bool isSubmitting = false;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            return AlertDialog(
              title: const Text(
                'Calificar Servicio Ocasional',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '¿Cómo calificarías el trabajo realizado por ${order.providerName}?',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondaryOf(dialogCtx),
                      ),
                    ),
                    const SizedBox(height: 16),
                    StarRatingWidget(
                      rating: selectedRating,
                      size: 36,
                      isInteractive: !isSubmitting,
                      onRatingChanged: (newRating) {
                        setDialogState(() {
                          selectedRating = newRating;
                        });
                      },
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${selectedRating.toInt()} de 5 Estrellas',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: AppColors.secondaryOf(dialogCtx),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: commentController,
                      maxLines: 3,
                      enabled: !isSubmitting,
                      textCapitalization: TextCapitalization.sentences,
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
                  onPressed: isSubmitting ? null : () => Navigator.pop(ctx, false),
                  child: const Text('Más tarde'),
                ),
                ElevatedButton(
                  onPressed: isSubmitting
                      ? null
                      : () {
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

                          final localMod = ContentModerationService().evaluateLocally(
                            title: order.offerTitle,
                            description: comment,
                          );
                          if (!localMod.approved) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(localMod.reason),
                                backgroundColor: AppColors.error,
                              ),
                            );
                            return;
                          }

                          setDialogState(() => isSubmitting = true);

                          final auth =
                              Provider.of<AuthProvider>(context, listen: false);
                          final notifProv = Provider.of<NotificationsProvider>(
                            context,
                            listen: false,
                          );

                          final created = ordersProv.addReview(
                            orderId: order.id,
                            clientId: order.clientId,
                            clientName: order.clientName,
                            providerId: order.providerId,
                            offerTitle: order.offerTitle,
                            rating: selectedRating,
                            comment: comment,
                          );

                          if (created) {
                            final providerReviews = ordersProv
                                .getReviewsForProvider(order.providerId);
                            final exactAvg = providerReviews.isNotEmpty
                                ? providerReviews.fold<double>(
                                      0.0,
                                      (sum, r) => sum + r.rating,
                                    ) /
                                    providerReviews.length
                                : selectedRating;

                            auth.updateProviderRating(
                              order.providerId,
                              selectedRating,
                              exactAverage: exactAvg,
                              exactCount: providerReviews.length,
                            );

                            notifProv.addNotification(
                              targetUserId: order.providerId,
                              title:
                                  '¡Nueva calificación (${selectedRating.toInt()} ★)!',
                              message:
                                  '${order.clientName} calificó tu trabajo "${order.offerTitle}": "$comment"',
                              type: 'order',
                              relatedId: order.id,
                            );
                          }

                          Navigator.pop(ctx, true);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  '¡Calificación publicada! Ya aparece al prestador y en tu comprobante PDF.',
                                ),
                                backgroundColor: AppColors.success,
                              ),
                            );
                          }
                        },
                  child: const Text('Publicar Calificación'),
                ),
              ],
            );
          },
        );
      },
    );

    commentController.dispose();
    return result == true;
  }
}
