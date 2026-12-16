import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/constants/app_colors.dart';
import '../../models/service_order_model.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/orders_provider.dart';
import '../../widgets/brand_widgets.dart';

class QrDisplayDialog extends StatefulWidget {
  final ServiceOrder order;

  const QrDisplayDialog({super.key, required this.order});

  static void show(BuildContext context, ServiceOrder order) {
    showDialog(
      context: context,
      builder: (_) => QrDisplayDialog(order: order),
    );
  }

  @override
  State<QrDisplayDialog> createState() => _QrDisplayDialogState();
}

class _QrDisplayDialogState extends State<QrDisplayDialog> {
  static const List<String> _quickMaterialChips = [
    'Llave / grifería',
    'Tubo PVC / codos',
    'Cable / breaker',
    'Cinta teflón',
    'Cemento / pintura',
    'Repuesto',
  ];

  late MaterialsResponsibility _materialsMode;
  late TextEditingController _laborController;
  late TextEditingController _materialsCostController;
  late TextEditingController _materialsDetailController;
  late bool _isEditingSettlement;
  bool _isSaving = false;
  late ServiceOrder _currentOrder;

  @override
  void initState() {
    super.initState();
    _currentOrder = widget.order;
    _materialsMode =
        _currentOrder.materialsMode ?? MaterialsResponsibility.none;
    _laborController = TextEditingController(
      text: _formatNumberInput(_currentOrder.effectiveLaborPrice),
    );
    _materialsCostController = TextEditingController(
      text: _currentOrder.effectiveMaterialsCost > 0
          ? _formatNumberInput(_currentOrder.effectiveMaterialsCost)
          : '',
    );
    _materialsDetailController = TextEditingController(
      text: _currentOrder.materialsDetail ?? '',
    );
    _isEditingSettlement =
        !_currentOrder.hasFinalSettlement && !_currentOrder.isQrValidated;
  }

  @override
  void dispose() {
    _laborController.dispose();
    _materialsCostController.dispose();
    _materialsDetailController.dispose();
    super.dispose();
  }

  String _formatNumberInput(double value) {
    if (value <= 0) return '';
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(2);
  }

  double get _parsedLabor {
    final raw = _laborController.text.trim().replaceAll(',', '.');
    return (double.tryParse(raw) ?? 0.0).clamp(0.0, 99999.0);
  }

  double get _parsedMaterialsCost {
    if (_materialsMode != MaterialsResponsibility.provider) return 0.0;
    final raw = _materialsCostController.text.trim().replaceAll(',', '.');
    return (double.tryParse(raw) ?? 0.0).clamp(0.0, 99999.0);
  }

  double get _computedTotal => _parsedLabor + _parsedMaterialsCost;

  OrdersProvider? _tryReadOrdersProvider() {
    try {
      return Provider.of<OrdersProvider>(context, listen: false);
    } catch (_) {
      return null;
    }
  }

  NotificationsProvider? _tryReadNotificationsProvider() {
    try {
      return Provider.of<NotificationsProvider>(context, listen: false);
    } catch (_) {
      return null;
    }
  }

  void _appendQuickMaterial(String item) {
    final current = _materialsDetailController.text.trim();
    if (current.isEmpty) {
      _materialsDetailController.text = item;
    } else if (!current.toLowerCase().contains(item.toLowerCase())) {
      _materialsDetailController.text = '$current, $item';
    }
    setState(() {});
  }

  Future<void> _saveSettlement() async {
    final total = _computedTotal;
    if (total <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ingresa un precio real mayor a \$0 para generar el cierre QR.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    final ordersProv = _tryReadOrdersProvider();
    final notifProv = _tryReadNotificationsProvider();

    ServiceOrder updated;
    if (ordersProv != null) {
      final saved = await ordersProv.saveOrderFinalSettlement(
        orderId: _currentOrder.id,
        laborPrice: _parsedLabor,
        materialsMode: _materialsMode,
        materialsCost: _parsedMaterialsCost,
        materialsDetail: _materialsDetailController.text.trim(),
        markReadyForQr: true,
      );
      updated = saved ??
          _currentOrder.copyWith(
            finalPrice: total,
            laborPrice: _parsedLabor,
            materialsCost: _parsedMaterialsCost,
            materialsMode: _materialsMode,
            materialsDetail: _materialsDetailController.text.trim().isNotEmpty
                ? _materialsDetailController.text.trim()
                : null,
          );
    } else {
      updated = _currentOrder.copyWith(
        finalPrice: total,
        laborPrice: _parsedLabor,
        materialsCost: _parsedMaterialsCost,
        materialsMode: _materialsMode,
        materialsDetail: _materialsDetailController.text.trim().isNotEmpty
            ? _materialsDetailController.text.trim()
            : null,
      );
    }

    notifProv?.addNotification(
      targetUserId: updated.clientId,
      type: 'order',
      relatedId: updated.id,
      title: 'Pase QR listo · \$${total.toStringAsFixed(2)} USD',
      message:
          '${updated.providerName} liquidó "${updated.offerTitle}" (${_materialsMode.shortLabel}). Escanea el QR para confirmar el monto y finalizar.',
    );

    if (!mounted) return;
    setState(() {
      _currentOrder = updated;
      _isSaving = false;
      _isEditingSettlement = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Liquidación guardada (\$${total.toStringAsFixed(2)} USD). Ya puedes mostrar el QR al cliente.',
        ),
        backgroundColor: AppColors.success,
      ),
    );
  }

  Widget _buildMaterialOption({
    required MaterialsResponsibility mode,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final selected = _materialsMode == mode;
    final primary = AppColors.primaryOf(context);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() => _materialsMode = mode),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primarySoftOf(context)
              : AppColors.surfaceOf(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? primary : AppColors.borderOf(context),
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? primary : AppColors.textSecondaryOf(context),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimaryOf(context),
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: AppColors.textSecondaryOf(context),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              size: 18,
              color: selected ? primary : AppColors.textSecondaryOf(context),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final qrCode = _currentOrder.qrVerificationCode.trim().isNotEmpty
        ? _currentOrder.qrVerificationCode.trim()
        : 'FM-VAL-${_currentOrder.id}';
    final minPrice = _currentOrder.agreedPrice;
    final displayTotal = _isEditingSettlement && _computedTotal > 0
        ? _computedTotal
        : _currentOrder.effectivePrice;
    final isBelowMin = _isEditingSettlement &&
        _computedTotal > 0 &&
        _computedTotal < minPrice;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Official Credential Header with Transparent Isotipo
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
                decoration: BoxDecoration(
                  gradient: AppColors.brandGradientOf(context),
                ),
                child: Row(
                  children: [
                    const BrandLogo.compact(size: 44),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'PASE DE CONFORMIDAD',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              color: Color(0xFFF7B27A),
                            ),
                          ),
                          const SizedBox(height: 1),
                          const Text(
                            'Código QR del Servicio',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Tarifa mínima: \$${minPrice.toStringAsFixed(0)} USD',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.white70,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _currentOrder.offerTitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        color: AppColors.textPrimaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Cliente: ${_currentOrder.clientName}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Sección de liquidación real + menú rápido de materiales
                    if (_isEditingSettlement)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.sandOf(context),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.borderOf(context)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.receipt_long_rounded,
                                    size: 16,
                                    color: AppColors.primaryOf(context)),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Precio real y materiales del trabajo',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w900,
                                      color: AppColors.textPrimaryOf(context),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            _buildMaterialOption(
                              mode: MaterialsResponsibility.none,
                              icon: Icons.handyman_rounded,
                              title: 'Solo mano de obra',
                              subtitle: 'No se utilizaron materiales',
                            ),
                            const SizedBox(height: 6),
                            _buildMaterialOption(
                              mode: MaterialsResponsibility.client,
                              icon: Icons.inventory_2_outlined,
                              title: 'El cliente dio los materiales',
                              subtitle: 'Se cobra únicamente la mano de obra',
                            ),
                            const SizedBox(height: 6),
                            _buildMaterialOption(
                              mode: MaterialsResponsibility.provider,
                              icon: Icons.shopping_bag_outlined,
                              title: 'El prestador puso materiales',
                              subtitle: 'Desglose de mano de obra + materiales',
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _laborController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    onChanged: (_) => setState(() {}),
                                    decoration: InputDecoration(
                                      labelText: _materialsMode ==
                                              MaterialsResponsibility.provider
                                          ? 'Mano de obra (\$)'
                                          : 'Precio real (\$)',
                                      prefixText: '\$ ',
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                if (_materialsMode ==
                                    MaterialsResponsibility.provider) ...[
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextField(
                                      controller: _materialsCostController,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      onChanged: (_) => setState(() {}),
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
                            if (_materialsMode !=
                                MaterialsResponsibility.none) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 5,
                                runSpacing: 5,
                                children: _quickMaterialChips.map((chip) {
                                  return InkWell(
                                    borderRadius: BorderRadius.circular(8),
                                    onTap: () => _appendQuickMaterial(chip),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.surfaceOf(context),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: AppColors.borderOf(context),
                                        ),
                                      ),
                                      child: Text(
                                        '+ $chip',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color:
                                              AppColors.primaryInkOf(context),
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _materialsDetailController,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  labelText: 'Detalle de materiales (opcional)',
                                  hintText: 'Ej. 1 llave de paso, teflón...',
                                  isDense: true,
                                ),
                              ),
                            ],
                            if (isBelowMin) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.secondarySoftOf(context),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'Aviso: el monto (\$${_computedTotal.toStringAsFixed(2)}) es menor a la tarifa mínima (\$${minPrice.toStringAsFixed(0)}). Puedes guardarlo si acordaron descuento.',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.secondaryOf(context),
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'Total real:',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textSecondaryOf(context),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerRight,
                                    child: Text(
                                      '\$${_computedTotal.toStringAsFixed(2)} USD',
                                      style: TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w900,
                                        color: AppColors.primaryOf(context),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: _isSaving ? null : _saveSettlement,
                                icon: _isSaving
                                    ? const SizedBox(
                                        width: 15,
                                        height: 15,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.check_circle_rounded,
                                        size: 17),
                                label: Text(
                                  _isSaving
                                      ? 'Guardando...'
                                      : 'Aplicar \$${_computedTotal.toStringAsFixed(2)} al QR',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 11),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoftOf(context),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.primaryOf(context)
                                .withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.verified_rounded,
                                size: 20, color: AppColors.primaryOf(context)),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Total en QR: \$${displayTotal.toStringAsFixed(2)} USD',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w900,
                                      color: AppColors.primaryInkOf(context),
                                    ),
                                  ),
                                  if (_currentOrder.materialsMode != null)
                                    Text(
                                      _currentOrder.materialsMode!.shortLabel +
                                          (_currentOrder.effectiveMaterialsCost >
                                                  0
                                              ? ' (Mano obra \$${_currentOrder.effectiveLaborPrice.toStringAsFixed(2)} + Mat. \$${_currentOrder.effectiveMaterialsCost.toStringAsFixed(2)})'
                                              : ''),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color:
                                            AppColors.textSecondaryOf(context),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            if (!_currentOrder.isQrValidated)
                              TextButton(
                                onPressed: () => setState(
                                    () => _isEditingSettlement = true),
                                child: const Text(
                                  'Editar',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),

                    const SizedBox(height: 14),

                    // Fondo blanco puro detrás de QrImageView para escaneo confiable incluso en modo oscuro
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                            color: AppColors.borderOf(context), width: 1.6),
                      ),
                      child: SizedBox(
                        width: 190,
                        height: 190,
                        child: QrImageView(
                          data: qrCode,
                          version: QrVersions.auto,
                          size: 190.0,
                          backgroundColor: Colors.white,
                          eyeStyle: const QrEyeStyle(
                            eyeShape: QrEyeShape.square,
                            color: AppColors.primaryDark,
                          ),
                          dataModuleStyle: const QrDataModuleStyle(
                            dataModuleShape: QrDataModuleShape.square,
                            color: AppColors.primary,
                          ),
                          errorStateBuilder: (ctx, err) {
                            return Center(
                              child: Text(
                                'No se pudo renderizar QR ($err)',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    fontSize: 11, color: AppColors.error),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Copyable Token Pill
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: qrCode));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Token QR copiado al portapapeles.'),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppColors.sandOf(context),
                          borderRadius: BorderRadius.circular(12),
                          border:
                              Border.all(color: AppColors.borderOf(context)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                'Token: $qrCode',
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primaryInkOf(context),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(Icons.copy_rounded,
                                size: 16, color: AppColors.primaryOf(context)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Muestra este QR al cliente para que confirme el valor final (\$${displayTotal.toStringAsFixed(2)} USD), valide el trabajo y te califique.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondaryOf(context),
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: AppColors.terracottaGradient,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: ElevatedButton(
                          onPressed: () => Navigator.pop(context),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                          ),
                          child: const Text(
                            'Cerrar Credencial',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
