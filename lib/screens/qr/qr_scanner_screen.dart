import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/security_event_model.dart';
import '../../models/service_order_model.dart';
import '../../models/user_model.dart';
import '../../providers/admin_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/orders_provider.dart';
import '../../services/fraud_detection_service.dart';

class QrScannerScreen extends StatefulWidget {
  final String? expectedToken;
  final String? expectedOrderId;
  final String? orderTitle;

  const QrScannerScreen({
    super.key,
    this.expectedToken,
    this.expectedOrderId,
    this.orderTitle,
  });

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final MobileScannerController _cameraController = MobileScannerController();
  final TextEditingController _manualCodeController = TextEditingController();
  bool _isProcessing = false;
  bool _isTorchOn = false;

  @override
  void initState() {
    super.initState();
    // Pre-calienta la IP pública en segundo plano para auditoría antifraude sin bloquear la cámara
    FraudDetectionService().fetchPublicIp();
  }

  @override
  void dispose() {
    _cameraController.dispose();
    _manualCodeController.dispose();
    super.dispose();
  }

  void _handleBarcode(String rawValue) {
    if (_isProcessing) return;
    final cleanValue = rawValue.trim();
    if (cleanValue.isEmpty) return;

    setState(() {
      _isProcessing = true;
    });

    final ordersProv = Provider.of<OrdersProvider>(context, listen: false);
    final authProv = Provider.of<AuthProvider>(context, listen: false);
    final adminProv = Provider.of<AdminProvider>(context, listen: false);
    final notifProv = Provider.of<NotificationsProvider>(context, listen: false);
    final fraud = FraudDetectionService();
    final currentUser = authProv.currentUser;
    final currentUserId = currentUser?.id ?? 'anon_qr';
    final currentUserName = currentUser?.name ?? 'Usuario';
    final currentIp = currentUser?.lastIpAddress ?? fraud.cachedIpOrUnknown;

    // 1. Verificar si la IP está bloqueada por antifraude
    if (adminProv.isIpBlocked(currentIp)) {
      adminProv.recordSecurityEvent(
        eventType: SecurityEventType.ipBlocked,
        riskLevel: SecurityRiskLevel.critical,
        userId: currentUserId,
        userName: currentUserName,
        targetOrderId: widget.expectedOrderId,
        attemptedCode: cleanValue,
        ipAddress: currentIp,
        details:
            'Intento de validación QR rechazado automáticamente: la IP $currentIp está bloqueada.',
      );
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text(
            'Acceso bloqueado por seguridad',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Text(
            'Tu dirección IP ($currentIp) fue restringida preventivamente por actividad sospechosa. Contacta a soporte de FleaMarket Riobamba.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pop(context, false);
              },
              child: const Text('Entendido'),
            ),
          ],
        ),
      );
      return;
    }

    // 2. Verificar si el usuario está en enfriamiento temporal (rate limit tras 3 fallos QR)
    final lockout = fraud.getQrLockoutRemaining(currentUserId);
    if (lockout != null) {
      final mins = lockout.inMinutes;
      final secs = lockout.inSeconds % 60;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text(
            'Validación QR bloqueada temporalmente',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Text(
            'Se detectaron varios intentos fallidos de validación QR. Por seguridad antifraude, espera ${mins}m ${secs}s antes de volver a intentar.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                setState(() => _isProcessing = false);
              },
              child: const Text('Entendido'),
            ),
          ],
        ),
      );
      return;
    }

    // Verificación estricta: si se indicó un token esperado, debe coincidir exactamente
    final bool tokenMatchesExpected = widget.expectedToken == null ||
        widget.expectedToken!.trim().isEmpty ||
        cleanValue == widget.expectedToken!.trim();

    final ServiceOrder? matchedOrder = tokenMatchesExpected
        ? ordersProv.findOrderMatchingQr(
            cleanValue,
            expectedOrderId: widget.expectedOrderId,
            clientId: currentUser?.id,
          )
        : null;

    if (matchedOrder != null) {
      // 3. Detección antifraude: verificar posible auto-validación desde la misma IP
      final providerUser = authProv.allUsers
          .where((u) => u.id == matchedOrder.providerId)
          .firstOrNull;
      if (fraud.isSameIpQrSuspected(
        clientIp: currentIp,
        providerIp: providerUser?.lastIpAddress,
        clientId: matchedOrder.clientId,
        providerId: matchedOrder.providerId,
      )) {
        adminProv.recordSecurityEvent(
          eventType: SecurityEventType.sameIpQr,
          riskLevel: SecurityRiskLevel.high,
          userId: currentUserId,
          userName: currentUserName,
          targetOrderId: matchedOrder.id,
          attemptedCode: cleanValue,
          ipAddress: currentIp,
          details:
              'Posible auto-validación QR: Cliente ($currentUserName) y Prestador (${matchedOrder.providerName}) operan desde la misma IP ($currentIp) en la orden #${matchedOrder.id}.',
        );
        final adminIds = authProv.allUsers
            .where((u) => u.role == UserRole.admin)
            .map((u) => u.id)
            .toSet();
        if (adminIds.isEmpty) adminIds.add('user_admin_01');
        for (final adminId in adminIds) {
          notifProv.addNotification(
            targetUserId: adminId,
            type: 'system',
            relatedId: matchedOrder.id,
            title: 'Alerta Antifraude: Misma IP en QR',
            message:
                '$currentUserName y ${matchedOrder.providerName} validaron la orden "${matchedOrder.offerTitle}" desde la misma IP ($currentIp).',
          );
        }
      }

      fraud.resetQrFailures(currentUserId);
      _showFinalPriceConfirmationDialog(
        order: matchedOrder,
        scannedCode: cleanValue,
        clientId: currentUser?.id,
      );
    } else {
      // 4. Registrar intento QR fallido en el motor antifraude y Firestore
      final assessment = fraud.registerFailedQrAttempt(userId: currentUserId);
      adminProv.recordSecurityEvent(
        eventType: assessment.isLockedOut
            ? SecurityEventType.qrLockout
            : SecurityEventType.qrFailed,
        riskLevel: assessment.riskLevel,
        userId: currentUserId,
        userName: currentUserName,
        targetOrderId: widget.expectedOrderId,
        attemptedCode: cleanValue,
        ipAddress: currentIp,
        details: assessment.isLockedOut
            ? 'Bloqueo automático de 15 min activado tras ${assessment.recentFailures} intentos fallidos consecutivos de QR (último código: "$cleanValue").'
            : 'Intento fallido #${assessment.recentFailures} de validación QR con código "$cleanValue" desde IP $currentIp.',
      );

      if (assessment.isLockedOut) {
        final adminIds = authProv.allUsers
            .where((u) => u.role == UserRole.admin)
            .map((u) => u.id)
            .toSet();
        if (adminIds.isEmpty) adminIds.add('user_admin_01');
        for (final adminId in adminIds) {
          notifProv.addNotification(
            targetUserId: adminId,
            type: 'system',
            relatedId: widget.expectedOrderId,
            title: 'Alerta Antifraude: Bloqueo QR',
            message:
                '$currentUserName superó ${assessment.recentFailures} intentos fallidos de QR (IP: $currentIp). Validación bloqueada 15 min.',
          );
        }
      }

      final jobLabel = widget.orderTitle != null && widget.orderTitle!.isNotEmpty
          ? ' ("${widget.orderTitle}")'
          : '';
      final warningText = assessment.isLockedOut
          ? '\n\nSe alcanzó el límite de intentos fallidos. Tu escáner QR quedó bloqueado preventivamente por 15 minutos y se notificó a seguridad.'
          : '\n\nIntentos restantes antes del bloqueo temporal antifraude: ${assessment.remainingAttempts}.';
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            assessment.isLockedOut
                ? 'Bloqueo Antifraude Activado'
                : 'Código QR no corresponde',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Text(
            'El código escaneado ("$cleanValue") no corresponde al trabajo seleccionado$jobLabel o ya fue validado. Pide al técnico el Pase QR exacto de esta orden.$warningText',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                setState(() {
                  _isProcessing = false;
                });
              },
              child: Text(assessment.isLockedOut ? 'Entendido' : 'Reintentar'),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _showFinalPriceConfirmationDialog({
    required ServiceOrder order,
    required String scannedCode,
    required String? clientId,
  }) async {
    MaterialsResponsibility mode =
        order.materialsMode ?? MaterialsResponsibility.none;
    bool editingAmount = !order.hasFinalSettlement;

    String fmtInput(double v) => v <= 0
        ? ''
        : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2));

    final laborController =
        TextEditingController(text: fmtInput(order.effectiveLaborPrice));
    final matCostController = TextEditingController(
      text: order.effectiveMaterialsCost > 0
          ? fmtInput(order.effectiveMaterialsCost)
          : '',
    );
    final matDetailController =
        TextEditingController(text: order.materialsDetail ?? '');

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            final parsedLabor = (double.tryParse(
                      laborController.text.trim().replaceAll(',', '.'),
                    ) ??
                    0.0)
                .clamp(0.0, 99999.0);
            final parsedMat = mode == MaterialsResponsibility.provider
                ? (double.tryParse(
                          matCostController.text.trim().replaceAll(',', '.'),
                        ) ??
                        0.0)
                    .clamp(0.0, 99999.0)
                : 0.0;
            final total = editingAmount
                ? (parsedLabor + parsedMat)
                : order.effectivePrice;
            final isBelowMin = total > 0 && total < order.agreedPrice;

            Widget buildModeChip(
              MaterialsResponsibility value,
              IconData icon,
              String text,
            ) {
              final selected = mode == value;
              return InkWell(
                borderRadius: BorderRadius.circular(11),
                onTap: () => setDialogState(() => mode = value),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.primarySoftOf(dialogCtx)
                        : AppColors.surfaceOf(dialogCtx),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: selected
                          ? AppColors.primaryOf(dialogCtx)
                          : AppColors.borderOf(dialogCtx),
                      width: selected ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        icon,
                        size: 16,
                        color: selected
                            ? AppColors.primaryOf(dialogCtx)
                            : AppColors.textSecondaryOf(dialogCtx),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          text,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimaryOf(dialogCtx),
                          ),
                        ),
                      ),
                      Icon(
                        selected
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_off_rounded,
                        size: 16,
                        color: selected
                            ? AppColors.primaryOf(dialogCtx)
                            : AppColors.textSecondaryOf(dialogCtx),
                      ),
                    ],
                  ),
                ),
              );
            }

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
              ),
              titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
              contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              title: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.primarySoftOf(dialogCtx),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.qr_code_2_rounded,
                      color: AppColors.primaryOf(dialogCtx),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Confirmar Valor Final',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          'QR verificado correctamente',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.success,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.sandOf(dialogCtx),
                        borderRadius: BorderRadius.circular(14),
                        border:
                            Border.all(color: AppColors.borderOf(dialogCtx)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            order.offerTitle,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: AppColors.textPrimaryOf(dialogCtx),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Prestador: ${order.providerName} • Mín. ref.: \$${order.agreedPrice.toStringAsFixed(0)}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textSecondaryOf(dialogCtx),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    if (!editingAmount) ...[
                      Row(
                        children: [
                          Text(
                            'Materiales:',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondaryOf(dialogCtx),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              mode.label,
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimaryOf(dialogCtx),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (order.materialsDetail != null &&
                          order.materialsDetail!.trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.elevatedOf(dialogCtx),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Detalle: ${order.materialsDetail}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textSecondaryOf(dialogCtx),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Mano de obra',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondaryOf(dialogCtx),
                            ),
                          ),
                          Text(
                            '\$${order.effectiveLaborPrice.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimaryOf(dialogCtx),
                            ),
                          ),
                        ],
                      ),
                      if (mode == MaterialsResponsibility.provider) ...[
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Materiales incluidos',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondaryOf(dialogCtx),
                              ),
                            ),
                            Text(
                              '\$${order.effectiveMaterialsCost.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.secondaryOf(dialogCtx),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const Divider(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'TOTAL FINAL',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            '\$${total.toStringAsFixed(2)} USD',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: AppColors.primaryOf(dialogCtx),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () =>
                              setDialogState(() => editingAmount = true),
                          icon: const Icon(Icons.edit_rounded, size: 15),
                          label: const Text(
                            'Ajustar precio o materiales',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ] else ...[
                      Text(
                        '¿Cómo se manejaron los materiales?',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimaryOf(dialogCtx),
                        ),
                      ),
                      const SizedBox(height: 6),
                      buildModeChip(
                        MaterialsResponsibility.none,
                        Icons.handyman_rounded,
                        'Solo mano de obra (sin materiales)',
                      ),
                      const SizedBox(height: 6),
                      buildModeChip(
                        MaterialsResponsibility.client,
                        Icons.inventory_2_outlined,
                        'Yo (cliente) di los materiales',
                      ),
                      const SizedBox(height: 6),
                      buildModeChip(
                        MaterialsResponsibility.provider,
                        Icons.shopping_bag_outlined,
                        'El prestador puso materiales',
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: laborController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              onChanged: (_) => setDialogState(() {}),
                              decoration: InputDecoration(
                                labelText: mode ==
                                        MaterialsResponsibility.provider
                                    ? 'Mano de obra (\$)'
                                    : 'Precio real (\$)',
                                prefixText: '\$ ',
                                isDense: true,
                              ),
                            ),
                          ),
                          if (mode == MaterialsResponsibility.provider) ...[
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: matCostController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                onChanged: (_) => setDialogState(() {}),
                                decoration: const InputDecoration(
                                  labelText: 'Materiales (\$)',
                                  prefixText: '\$ ',
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (mode != MaterialsResponsibility.none) ...[
                        const SizedBox(height: 8),
                        TextField(
                          controller: matDetailController,
                          onChanged: (_) => setDialogState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Detalle de materiales (opcional)',
                            hintText: 'Ej. llave de paso, teflón...',
                            isDense: true,
                          ),
                        ),
                      ],
                      if (isBelowMin) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Aviso: el monto es menor a la tarifa mínima (\$${order.agreedPrice.toStringAsFixed(0)}). Puedes confirmar si acordaron descuento.',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.secondaryOf(dialogCtx),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'TOTAL FINAL',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            '\$${total.toStringAsFixed(2)} USD',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: AppColors.primaryOf(dialogCtx),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton.icon(
                  onPressed: total <= 0
                      ? null
                      : () {
                          final ordersProv = Provider.of<OrdersProvider>(
                            context,
                            listen: false,
                          );
                          final ok = ordersProv.validateOrderQrCode(
                            scannedCode,
                            expectedOrderId: widget.expectedOrderId,
                            clientId: clientId,
                            finalPrice: total,
                            laborPrice: editingAmount
                                ? parsedLabor
                                : order.effectiveLaborPrice,
                            materialsCost: editingAmount
                                ? parsedMat
                                : order.effectiveMaterialsCost,
                            materialsMode: mode,
                            materialsDetail: editingAmount
                                ? matDetailController.text.trim()
                                : order.materialsDetail,
                          );
                          Navigator.pop(ctx, ok);
                        },
                  icon: const Icon(Icons.verified_rounded, size: 17),
                  label: Text(
                    'Confirmar \$${total.toStringAsFixed(2)}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    laborController.dispose();
    matCostController.dispose();
    matDetailController.dispose();

    if (!mounted) return;
    if (confirmed == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('¡Conformidad y monto final validados con éxito!'),
          backgroundColor: AppColors.success,
        ),
      );
      Navigator.pop(context, true);
    } else {
      setState(() {
        _isProcessing = false;
      });
    }
  }

  void _showManualInputDialog() {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text(
            'Ingreso Manual de Código',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Ingresa el código que aparece en el Pase QR del técnico para este trabajo:',
                style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _manualCodeController,
                decoration: const InputDecoration(
                  labelText: 'Token de Verificación QR',
                  hintText: 'Ej. FM-VAL-02-MATEO-8842',
                  prefixIcon: Icon(Icons.qr_code_rounded),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () {
                final code = _manualCodeController.text.trim();
                Navigator.pop(ctx);
                if (code.isNotEmpty) {
                  _handleBarcode(code);
                }
              },
              child: const Text('Validar Conformidad'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF07242C),
      appBar: AppBar(
        backgroundColor: const Color(0xFF07242C),
        foregroundColor: Colors.white,
        title: const Text(
          'Validación Óptica QR',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            icon: Icon(_isTorchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded),
            tooltip: 'Linterna',
            onPressed: () {
              _cameraController.toggleTorch();
              setState(() {
                _isTorchOn = !_isTorchOn;
              });
            },
          ),
          IconButton(
            icon: const Icon(Icons.flip_camera_android_rounded),
            tooltip: 'Cambiar Cámara',
            onPressed: () => _cameraController.switchCamera(),
          ),
        ],
      ),
      body: Stack(
        children: [
          // Live Camera Scanner
          MobileScanner(
            controller: _cameraController,
            onDetect: (capture) {
              final barcodes = capture.barcodes;
              for (final barcode in barcodes) {
                if (barcode.rawValue != null) {
                  _handleBarcode(barcode.rawValue!);
                  break;
                }
              }
            },
          ),

          // High-Contrast Optical Dark Mask around 240x240 cutout
          ColorFiltered(
            colorFilter: ColorFilter.mode(
              Colors.black.withValues(alpha: 0.56),
              BlendMode.srcOut,
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Container(
                  decoration: const BoxDecoration(
                    color: Colors.black,
                    backgroundBlendMode: BlendMode.dstOut,
                  ),
                ),
                Center(
                  child: Container(
                    width: 240,
                    height: 240,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(28),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Context Pill at top
          Positioned(
            top: 18,
            left: 20,
            right: 20,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF0A3845).withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white24),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.verified_user_rounded, size: 15, color: Color(0xFF34D399)),
                    SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        'Validación oficial de conformidad FleaMarket',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Illuminated Terracotta Scanner Frame
          Center(
            child: SizedBox(
              width: 244,
              height: 244,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildCorner(true, true),
                          _buildCorner(true, false),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildCorner(false, true),
                          _buildCorner(false, false),
                        ],
                      ),
                    ],
                  ),
                  Container(
                    width: 200,
                    height: 2.5,
                    decoration: BoxDecoration(
                      color: AppColors.secondary,
                      borderRadius: BorderRadius.circular(2),
                      boxShadow: const [
                        BoxShadow(
                          color: AppColors.secondary,
                          blurRadius: 10,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Bottom Manual Fallback Card
          Positioned(
            bottom: 24,
            left: 18,
            right: 18,
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.surfaceOf(context),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.borderOf(context)),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black38,
                    blurRadius: 16,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Escanea el Pase QR del técnico al finalizar la obra',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimaryOf(context),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _showManualInputDialog,
                      icon: Icon(Icons.keyboard_alt_outlined,
                          size: 18, color: AppColors.primaryInkOf(context)),
                      label: const Text(
                        'Ingresar Token Manualmente',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: AppColors.elevatedOf(context),
                        padding: const EdgeInsets.symmetric(vertical: 12),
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

  Widget _buildCorner(bool isTop, bool isLeft) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        border: Border(
          top: isTop
              ? const BorderSide(color: AppColors.secondary, width: 4.5)
              : BorderSide.none,
          bottom: !isTop
              ? const BorderSide(color: AppColors.secondary, width: 4.5)
              : BorderSide.none,
          left: isLeft
              ? const BorderSide(color: AppColors.secondary, width: 4.5)
              : BorderSide.none,
          right: !isLeft
              ? const BorderSide(color: AppColors.secondary, width: 4.5)
              : BorderSide.none,
        ),
        borderRadius: BorderRadius.only(
          topLeft: isTop && isLeft ? const Radius.circular(18) : Radius.zero,
          topRight: isTop && !isLeft ? const Radius.circular(18) : Radius.zero,
          bottomLeft: !isTop && isLeft ? const Radius.circular(18) : Radius.zero,
          bottomRight: !isTop && !isLeft ? const Radius.circular(18) : Radius.zero,
        ),
      ),
    );
  }
}
