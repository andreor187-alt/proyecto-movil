import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/direct_launcher.dart';
import '../../core/utils/image_helper.dart';
import '../../models/order_message_model.dart';
import '../../models/report_model.dart';
import '../../models/service_order_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/orders_provider.dart';
import '../../services/content_moderation_service.dart';
import '../../services/firestore_service.dart';
import '../../services/storage_service.dart';
import '../../widgets/brand_widgets.dart';
import '../../widgets/review_order_dialog.dart';
import '../client/report_modal_sheet.dart';
import '../provider/qr_display_dialog.dart';
import '../qr/qr_scanner_screen.dart';

/// Chat interactivo en tiempo real vinculado a una orden de trabajo.
/// Incluye: aceptación directa de solicitud desde el chat (rol prestador),
/// envío de fotos de referencia/avance, acceso al Pase QR, avisos rápidos
/// y notificaciones automáticas a la contraparte.
class OrderChatScreen extends StatefulWidget {
  final ServiceOrder order;

  const OrderChatScreen({super.key, required this.order});

  @override
  State<OrderChatScreen> createState() => _OrderChatScreenState();
}

class _OrderChatScreenState extends State<OrderChatScreen> {
  static final Map<String, List<OrderMessage>> _localCache = {};

  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;
  List<OrderMessage> _messages = [];
  bool _sending = false;
  bool _uploadingPhoto = false;
  NotificationsProvider? _notifProvRef;

  @override
  void initState() {
    super.initState();
    _messages = List<OrderMessage>.from(_localCache[widget.order.id] ?? []);
    _listenFirestoreMessages();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = Provider.of<AuthProvider>(context, listen: false);
      _notifProvRef = Provider.of<NotificationsProvider>(context, listen: false);
      final uid = auth.currentUser?.id ?? '';
      if (uid.isNotEmpty) {
        _notifProvRef?.setActiveChatOrder(
          orderId: widget.order.id,
          userId: uid,
        );
      }
    });
  }

  void _listenFirestoreMessages() {
    try {
      _sub = FirestoreService()
          .ordersCol
          .doc(widget.order.id)
          .collection('messages')
          .orderBy('createdAt', descending: false)
          .snapshots()
          .listen(
        (snap) {
          final remote = snap.docs
              .map((d) => OrderMessage.fromJson(d.data()))
              .toList();
          if (!mounted) return;
          setState(() {
            _messages = remote;
            _localCache[widget.order.id] = remote;
          });
          _scrollToBottom();
        },
        onError: (e) {
          debugPrint('[OrderChatScreen] Error escuchando mensajes: $e');
        },
      );
    } catch (e) {
      debugPrint('[OrderChatScreen] Firestore no disponible, modo local: $e');
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage({
    String? presetText,
    String messageType = 'text',
    String? imageUrl,
  }) async {
    final text = (presetText ?? _messageController.text).trim();
    if (text.isEmpty && imageUrl == null) return;
    if (_sending) return;

    // Filtro preventivo de lenguaje ofensivo o contenido ilegal en mensajes de texto del chat
    if (messageType == 'text' && text.isNotEmpty) {
      final mod = ContentModerationService().evaluateLocally(
        title: '',
        description: text,
      );
      if (!mod.approved) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(mod.reason),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }
    }

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final notifProv = Provider.of<NotificationsProvider>(context, listen: false);
    final user = auth.currentUser;
    if (user == null) return;

    final msg = OrderMessage(
      id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
      orderId: widget.order.id,
      senderId: user.id,
      senderName: user.name,
      senderRole: user.role.name,
      text: text,
      messageType: messageType,
      imageUrl: imageUrl,
      createdAt: DateTime.now(),
    );

    if (presetText == null) {
      _messageController.clear();
    }

    setState(() {
      _sending = true;
      _messages = [..._messages, msg];
      _localCache[widget.order.id] = _messages;
    });
    _scrollToBottom();

    // Notificar a la contraparte (nunca a sí mismo) para que al tocar la notificación venga directo al chat
    final recipientId = user.id == widget.order.clientId
        ? widget.order.providerId
        : widget.order.clientId;
    if (messageType != 'system' &&
        recipientId.isNotEmpty &&
        recipientId != user.id) {
      notifProv.addNotification(
        targetUserId: recipientId,
        title: 'Nuevo mensaje de ${user.name}',
        message: imageUrl != null
            ? '📷 Envió una foto en "${widget.order.offerTitle}"'
            : text,
        type: 'chat',
        relatedId: widget.order.id,
      );
    }

    try {
      await FirestoreService()
          .ordersCol
          .doc(widget.order.id)
          .collection('messages')
          .doc(msg.id)
          .set(msg.toJson());
    } catch (e) {
      debugPrint('[OrderChatScreen] Mensaje guardado en respaldo local: $e');
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  Future<void> _sendPhotoMessage() async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final user = auth.currentUser;
    if (user == null || _uploadingPhoto) return;

    final bool isDesktop = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.macOS ||
            defaultTargetPlatform == TargetPlatform.linux);

    ImageSource? selectedSource;
    if (isDesktop) {
      selectedSource = ImageSource.gallery;
    } else {
      selectedSource = await showModalBottomSheet<ImageSource>(
        context: context,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Enviar foto del problema o avance',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
                const SizedBox(height: 12),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primarySoft,
                    child: Icon(Icons.photo_camera_rounded, color: AppColors.primary),
                  ),
                  title: const Text('Tomar foto con la cámara',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Captura la avería, tablero o avance al momento'),
                  onTap: () => Navigator.pop(ctx, ImageSource.camera),
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.secondarySoft,
                    child: Icon(Icons.photo_library_rounded, color: AppColors.secondary),
                  ),
                  title: const Text('Elegir desde galería',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Selecciona una imagen guardada en tu dispositivo'),
                  onTap: () => Navigator.pop(ctx, ImageSource.gallery),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (selectedSource == null || !mounted) return;

    try {
      final file = await StorageService().pickImage(source: selectedSource);
      if (file == null || !mounted) return;
      setState(() => _uploadingPhoto = true);

      // Revisión automática de la foto antes de enviarla al chat
      final rawBytes = await file.readAsBytes();
      final modResult = await ContentModerationService().moderatePublication(
        title: widget.order.offerTitle,
        description: _messageController.text.trim(),
        contextType: 'foto_chat',
        imageBytes: rawBytes,
      );
      if (!mounted) return;
      if (!modResult.approved) {
        setState(() => _uploadingPhoto = false);
        showDialog(
          context: context,
          builder: (alertCtx) => AlertDialog(
            title: const Text(
              'Imagen bloqueada por seguridad',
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

      final url = await StorageService().uploadOrderPhoto(
        userId: user.id,
        file: file,
      );
      if (!mounted) return;
      final caption = _messageController.text.trim();
      _messageController.clear();
      setState(() => _uploadingPhoto = false);
      await _sendMessage(
        presetText: caption,
        messageType: 'image',
        imageUrl: url,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _uploadingPhoto = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo enviar la foto: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _acceptFromChat(ServiceOrder liveOrder, UserModel user) async {
    final ordersProv = Provider.of<OrdersProvider>(context, listen: false);
    final notifProv = Provider.of<NotificationsProvider>(context, listen: false);

    await ordersProv.acceptOrder(
      orderId: liveOrder.id,
      providerName: user.name,
    );
    notifProv.addNotification(
      targetUserId: liveOrder.clientId,
      title: '¡Solicitud Aceptada!',
      message:
          '${user.name} aceptó tu servicio "${liveOrder.offerTitle}". Revisa el chat para coordinar.',
      type: 'chat',
      relatedId: liveOrder.id,
    );
    await _sendMessage(
      presetText: '✅ ${user.name} aceptó la solicitud de servicio. ¡Trabajo en progreso!',
      messageType: 'system',
    );
  }

  void _showImageZoom(String url) {
    Navigator.push(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (ctx) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            elevation: 0,
            title: const Text(
              'Foto del chat',
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
            ),
          ),
          body: Center(
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 5.0,
              child: buildSmartImage(
                url,
                width: double.infinity,
                height: double.infinity,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _notifProvRef?.clearActiveChatOrder(widget.order.id);
    _sub?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final ordersProv = Provider.of<OrdersProvider>(context);
    final user = auth.currentUser;
    final currentUserId = user?.id ?? '';
    final liveOrder =
        ordersProv.getOrderById(widget.order.id) ?? widget.order;
    final isClient = currentUserId == liveOrder.clientId;
    final isProvider = !isClient;
    final counterpart =
        isClient ? liveOrder.providerName : liveOrder.clientName;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final isPending = liveOrder.status == ServiceOrderStatus.pendiente;
    final isInProgress = liveOrder.status == ServiceOrderStatus.enProgreso;

    final quickReplies = isClient
        ? const [
            '¿A qué hora podrías llegar?',
            'Te comparto la referencia exacta',
            'Ya tengo listo el espacio',
            'Listo para escanear el código QR',
          ]
        : const [
            '🚗 Ya voy en camino a tu sector',
            '📍 Llegué a la dirección indicada',
            '🧰 Confirmo materiales y tarifa',
            '✅ Trabajo terminado, listo para QR',
          ];

    return Scaffold(
      appBar: BrandGradientAppBar(
        title: counterpart,
        subtitle: liveOrder.offerTitle,
        showLogo: false,
        actions: [
          if (isInProgress)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: TextButton.icon(
                onPressed: () async {
                  if (isProvider) {
                    QrDisplayDialog.show(context, liveOrder);
                  } else {
                    final scanned = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => QrScannerScreen(
                          expectedToken: liveOrder.qrVerificationCode,
                          expectedOrderId: liveOrder.id,
                          orderTitle: liveOrder.offerTitle,
                        ),
                      ),
                    );
                    if (scanned == true && context.mounted) {
                      final ordersProvRef =
                          Provider.of<OrdersProvider>(context, listen: false);
                      if (!ordersProvRef.hasReviewForOrder(liveOrder.id)) {
                        await ReviewOrderDialog.show(context, liveOrder);
                      }
                    }
                  }
                },
                style: TextButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.16),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                icon: Icon(
                  isProvider
                      ? Icons.qr_code_2_rounded
                      : Icons.qr_code_scanner_rounded,
                  size: 16,
                  color: Colors.white,
                ),
                label: Text(
                  isProvider ? 'Pase QR' : 'Validar QR',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          IconButton(
            tooltip: 'Reportar usuario',
            icon: const Icon(Icons.flag_outlined, color: Colors.white, size: 20),
            onPressed: () {
              final targetId =
                  isProvider ? liveOrder.clientId : liveOrder.providerId;
              ReportModalSheet.show(
                context,
                targetType: ReportTargetType.usuario,
                targetId: liveOrder.id,
                targetTitle: '$counterpart (Chat: ${liveOrder.offerTitle})',
                targetUserId: targetId,
              );
            },
          ),
        ],
      ),
      body: ResponsiveContent(
        maxWidth: 840,
        child: Column(
          children: [
            // Banner interactivo de la orden + resumen + botón Aceptar directo para el prestador
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.darkSurface
                    : (isPending
                        ? AppColors.secondarySoft.withValues(alpha: 0.75)
                        : AppColors.primarySoft.withValues(alpha: 0.65)),
                border: Border(
                  bottom: BorderSide(color: AppColors.borderOf(context)),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        isPending
                            ? Icons.hourglass_top_rounded
                            : Icons.verified_outlined,
                        size: 16,
                        color: isPending ? AppColors.secondary : AppColors.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${isPending ? "Pendiente de aceptación" : liveOrder.status == ServiceOrderStatus.completado ? "Validado QR ✓" : "En progreso"} • \$${liveOrder.agreedPrice.toStringAsFixed(0)} • ${DateFormat("dd/MM").format(liveOrder.scheduledDate)}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: isDark
                                ? Colors.white
                                : AppColors.primaryDark,
                          ),
                        ),
                      ),
                      if (isProvider && isPending && user != null)
                        ElevatedButton.icon(
                          onPressed: () => _acceptFromChat(liveOrder, user),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            minimumSize: Size.zero,
                          ),
                          icon: const Icon(Icons.check_rounded, size: 15),
                          label: const Text(
                            'Aceptar',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if ((liveOrder.serviceSummary != null &&
                          liveOrder.serviceSummary!.trim().isNotEmpty) ||
                      (liveOrder.problemPhotoUrl != null &&
                          liveOrder.problemPhotoUrl!.trim().isNotEmpty)) ...[
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        if (liveOrder.problemPhotoUrl != null &&
                            liveOrder.problemPhotoUrl!.trim().isNotEmpty) ...[
                          GestureDetector(
                            onTap: () =>
                                _showImageZoom(liveOrder.problemPhotoUrl!),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: buildSmartImage(
                                liveOrder.problemPhotoUrl!,
                                width: 42,
                                height: 42,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        if (liveOrder.serviceSummary != null &&
                            liveOrder.serviceSummary!.trim().isNotEmpty)
                          Expanded(
                            child: Text(
                              'Requerimiento: "${liveOrder.serviceSummary!}"',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontStyle: FontStyle.italic,
                                color: isDark
                                    ? const Color(0xFFBEE3E0)
                                    : AppColors.textSecondary,
                              ),
                            ),
                          )
                        else
                          Expanded(
                            child: Text(
                              'Foto de referencia del problema (toca para ampliar)',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? const Color(0xFFBEE3E0)
                                    : AppColors.primary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                  if (liveOrder.hasWorkLocation) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_rounded,
                          size: 15,
                          color: AppColors.secondaryOf(context),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            liveOrder.workAddressReference != null &&
                                    liveOrder.workAddressReference!.isNotEmpty
                                ? liveOrder.workAddressReference!
                                : 'Ubicación compartida (${liveOrder.workLatitude!.toStringAsFixed(4)}, ${liveOrder.workLongitude!.toStringAsFixed(4)})',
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
                          onPressed: () => DirectLauncher.openMapsDirections(
                            context: context,
                            latitude: liveOrder.workLatitude!,
                            longitude: liveOrder.workLongitude!,
                            label: liveOrder.workAddressReference,
                          ),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            minimumSize: Size.zero,
                          ),
                          icon: const Icon(Icons.directions_rounded, size: 15),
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
                  ],
                ],
              ),
            ),

            // Lista de mensajes
            Expanded(
              child: _messages.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 62,
                              height: 62,
                              decoration: BoxDecoration(
                                color: AppColors.primarySoft,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: const Icon(
                                Icons.forum_rounded,
                                size: 30,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              isProvider
                                  ? 'Conversa directamente con ${liveOrder.clientName}'
                                  : 'Coordina tu servicio con ${liveOrder.providerName}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 5),
                            const Text(
                              'Usa los botones rápidos de abajo o envía fotos y mensajes para acordar hora, dirección o materiales.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      itemCount: _messages.length,
                      itemBuilder: (context, idx) {
                        final m = _messages[idx];
                        if (m.messageType == 'system') {
                          return Center(
                            child: Container(
                              margin: const EdgeInsets.symmetric(vertical: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primarySoftOf(context),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                m.text,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primaryInkOf(context),
                                ),
                              ),
                            ),
                          );
                        }

                        final isMine = m.senderId == currentUserId;
                        final hasImage =
                            m.imageUrl != null && m.imageUrl!.isNotEmpty;
                        final screenW = MediaQuery.of(context).size.width;
                        final maxBubbleWidth = hasImage
                            ? (screenW * 0.72).clamp(220.0, 310.0)
                            : (screenW * 0.74).clamp(220.0, 520.0);

                        return Align(
                          alignment: isMine
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            constraints: BoxConstraints(
                              maxWidth: maxBubbleWidth,
                            ),
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: EdgeInsets.fromLTRB(
                              hasImage ? 8 : 13,
                              hasImage ? 8 : 10,
                              hasImage ? 8 : 13,
                              8,
                            ),
                            decoration: BoxDecoration(
                              color: isMine
                                  ? (isDark ? const Color(0xFF0D5658) : AppColors.primaryDark)
                                  : AppColors.surfaceOf(context),
                              borderRadius: BorderRadius.only(
                                topLeft: const Radius.circular(16),
                                topRight: const Radius.circular(16),
                                bottomLeft: Radius.circular(isMine ? 16 : 4),
                                bottomRight: Radius.circular(isMine ? 4 : 16),
                              ),
                              border: isMine
                                  ? null
                                  : Border.all(color: AppColors.borderOf(context)),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (!isMine)
                                  Padding(
                                    padding: EdgeInsets.only(
                                      left: hasImage ? 4 : 0,
                                      bottom: 4,
                                    ),
                                    child: Text(
                                      m.senderName,
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ),
                                if (hasImage) ...[
                                  SmartPhotoPreview(
                                    source: m.imageUrl!,
                                    height: 220,
                                    borderRadius: 11,
                                    onTap: () => _showImageZoom(m.imageUrl!),
                                  ),
                                  if (m.text.isNotEmpty)
                                    const SizedBox(height: 6),
                                ],
                                if (m.text.isNotEmpty)
                                  Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: hasImage ? 4 : 0,
                                    ),
                                    child: Text(
                                      m.text,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        height: 1.32,
                                        color: isMine
                                            ? Colors.white
                                            : (isDark
                                                ? Colors.white
                                                : AppColors.textPrimary),
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Text(
                                      DateFormat('HH:mm').format(m.createdAt),
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: isMine
                                            ? Colors.white70
                                            : AppColors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),

            // Respuestas y avisos rápidos de 1 toque
            SizedBox(
              height: 40,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                scrollDirection: Axis.horizontal,
                itemCount: quickReplies.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (_, idx) {
                  return ActionChip(
                    label: Text(
                      quickReplies[idx],
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onPressed: () => _sendMessage(presetText: quickReplies[idx]),
                  );
                },
              ),
            ),
            const SizedBox(height: 6),

            // Barra de entrada con botón de foto + texto + enviar
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceOf(context),
                  border: Border(
                    top: BorderSide(color: AppColors.borderOf(context)),
                  ),
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Enviar foto de referencia o avance',
                      onPressed: _uploadingPhoto ? null : _sendPhotoMessage,
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.primarySoftOf(context),
                        foregroundColor: AppColors.primaryOf(context),
                        minimumSize: const Size(44, 44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      icon: _uploadingPhoto
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.photo_camera_outlined, size: 20),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _messageController,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _sendMessage(),
                        decoration: const InputDecoration(
                          hintText: 'Escribe un mensaje...',
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: _sending ? null : () => _sendMessage(),
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.secondary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(46, 46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.send_rounded, size: 20),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
