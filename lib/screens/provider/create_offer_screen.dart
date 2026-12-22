import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/service_offer_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/categories_provider.dart';
import '../../providers/offers_provider.dart';
import '../../services/content_moderation_service.dart';
import '../../widgets/brand_widgets.dart';
import '../../widgets/location_picker_sheet.dart';
import '../../widgets/suggest_category_dialog.dart';

class CreateOfferScreen extends StatefulWidget {
  final ServiceOffer? initialOffer;

  const CreateOfferScreen({super.key, this.initialOffer});

  @override
  State<CreateOfferScreen> createState() => _CreateOfferScreenState();
}

class _CreateOfferScreenState extends State<CreateOfferScreen> {
  final _titleController = TextEditingController();
  final _subcategoryController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _scheduleController =
      TextEditingController(text: 'Lunes a Sábado: 08:00 - 18:00');

  String? _selectedCategoryId;
  double? _selectedLat;
  double? _selectedLng;
  String _selectedAddressRef = '';

  @override
  void initState() {
    super.initState();

    if (widget.initialOffer != null) {
      final off = widget.initialOffer!;
      _titleController.text = off.title;
      _subcategoryController.text = off.subcategory;
      _descriptionController.text = off.description;
      _priceController.text = off.priceRef.toStringAsFixed(0);
      _scheduleController.text = off.schedule;
      _selectedCategoryId = off.categoryId;
      _selectedLat = off.latitude;
      _selectedLng = off.longitude;
      _selectedAddressRef = off.sectorName;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _subcategoryController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _scheduleController.dispose();
    super.dispose();
  }

  bool _isSubmitting = false;

  Future<void> _pickExactLocation() async {
    final picked = await LocationPickerSheet.show(
      context,
      initialLat: _selectedLat,
      initialLng: _selectedLng,
      initialReference: _selectedAddressRef,
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedLat = picked.latitude;
        _selectedLng = picked.longitude;
        _selectedAddressRef = picked.reference.trim().isNotEmpty
            ? picked.reference.trim()
            : 'Riobamba (${picked.latitude.toStringAsFixed(4)}, ${picked.longitude.toStringAsFixed(4)})';
      });
    }
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final title = _titleController.text.trim();
    final subcategory = _subcategoryController.text.trim();
    final description = _descriptionController.text.trim();
    final price = double.tryParse(_priceController.text.trim().replaceAll(',', '.'));
    final schedule = _scheduleController.text.trim();

    if (title.isEmpty ||
        subcategory.isEmpty ||
        description.isEmpty ||
        price == null ||
        price <= 0 ||
        _selectedCategoryId == null ||
        _selectedLat == null ||
        _selectedLng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            (_selectedLat == null || _selectedLng == null)
                ? 'Selecciona tu ubicación exacta en el mapa o con GPS.'
                : 'Por favor completa todos los campos requeridos (incluyendo tu tarea específica y tarifa mínima).',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    final modResult = await ContentModerationService().moderatePublication(
      title: '$title ($subcategory)',
      description: description,
      contextType: 'oferta',
    );
    if (!mounted) return;
    if (!modResult.approved) {
      setState(() => _isSubmitting = false);
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text(
            'Contenido bloqueado automáticamente',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          content: Text(modResult.reason),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Corregir'),
            ),
          ],
        ),
      );
      return;
    }

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final catProv = Provider.of<CategoriesProvider>(context, listen: false);
    final offersProv = Provider.of<OffersProvider>(context, listen: false);

    final cat = catProv.getCategoryById(_selectedCategoryId!);
    final user = auth.currentUser;
    final locationLabel = _selectedAddressRef.trim().isNotEmpty
        ? _selectedAddressRef.trim()
        : 'Riobamba (${_selectedLat!.toStringAsFixed(4)}, ${_selectedLng!.toStringAsFixed(4)})';

    final newOffer = ServiceOffer(
      id: widget.initialOffer?.id ??
          'offer_${DateTime.now().millisecondsSinceEpoch}',
      providerId: user?.id ?? 'user_prestador_01',
      providerName: user?.name ?? 'Mateo Yucta',
      providerRating: user?.rating ?? 5.0,
      providerPhone: user?.phone ?? '0998123456',
      providerIsVerified: user?.isVerified ?? false,
      title: title,
      description: description,
      categoryId: _selectedCategoryId!,
      categoryName: cat?.name ?? 'Servicios Generales',
      subcategory: subcategory,
      priceRef: price,
      schedule: schedule.isNotEmpty ? schedule : 'Horario a convenir',
      latitude: _selectedLat!,
      longitude: _selectedLng!,
      sectorName: locationLabel,
      isActive: widget.initialOffer?.isActive ?? true,
      createdAt: widget.initialOffer?.createdAt ?? DateTime.now(),
    );

    if (widget.initialOffer == null) {
      offersProv.addOffer(newOffer);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            modResult.usedAi
                ? '¡Oferta aprobada por revisión IA y publicada con ubicación exacta!'
                : '¡Oferta publicada con éxito en tu ubicación exacta en Riobamba!',
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } else {
      offersProv.updateOffer(newOffer);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('¡Oferta actualizada exitosamente!'),
          backgroundColor: AppColors.success,
        ),
      );
    }

    setState(() => _isSubmitting = false);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final catProv = Provider.of<CategoriesProvider>(context);

    if (_selectedCategoryId == null && catProv.activeCategories.isNotEmpty) {
      _selectedCategoryId = catProv.activeCategories.first.id;
    }

    final currentCategory = _selectedCategoryId != null
        ? catProv.getCategoryById(_selectedCategoryId!)
        : null;
    final hasExactLocation = _selectedLat != null && _selectedLng != null;

    return Scaffold(
      appBar: BrandGradientAppBar(
        title: widget.initialOffer == null
            ? 'Publicar Servicio en Riobamba'
            : 'Editar Oferta',
        subtitle: 'Catálogo Laboral FleaMarket',
        showLogo: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ResponsiveContent(
          maxWidth: 680,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Section 1: Especialidad y Título
              _buildSectionCard(
                stepTitle: '1. ESPECIALIDAD Y TÍTULO',
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _selectedCategoryId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Categoría Ocupacional *',
                      prefixIcon: Icon(Icons.handyman_outlined),
                    ),
                    items: catProv.activeCategories.map((c) {
                      final style = CategoryVisualStyle.resolve(
                        '${c.id} ${c.name}',
                        customIcon: c.icon,
                      );
                      return DropdownMenuItem(
                        value: c.id,
                        child: Row(
                          children: [
                            Icon(style.icon, size: 18, color: style.accent),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                c.name,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                    onChanged: (catId) {
                      setState(() {
                        _selectedCategoryId = catId;
                      });
                    },
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => showSuggestCategoryDialog(context),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: Icon(
                        Icons.lightbulb_outline_rounded,
                        size: 15,
                        color: AppColors.primaryOf(context),
                      ),
                      label: Text(
                        '¿No encuentras tu oficio? Sugerir al administrador',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryOf(context),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Campo libre para que el prestador escriba su tarea específica + sugerencias rápidas
                  TextField(
                    controller: _subcategoryController,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Tarea Específica / Especialidad *',
                      hintText:
                          'Escribe tu tarea exacta o elige una sugerencia abajo...',
                      prefixIcon:
                          const Icon(Icons.check_circle_outline_rounded),
                      suffixIcon: _subcategoryController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 18),
                              onPressed: () {
                                _subcategoryController.clear();
                                setState(() {});
                              },
                            )
                          : null,
                    ),
                  ),
                  if (currentCategory != null &&
                      currentCategory.subcategories.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Sugerencias rápidas (toca para rellenar o escribe la tuya):',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: currentCategory.subcategories.map((sub) {
                        final selected =
                            _subcategoryController.text.trim().toLowerCase() ==
                                sub.trim().toLowerCase();
                        return ChoiceChip(
                          label: Text(
                            sub,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight:
                                  selected ? FontWeight.w800 : FontWeight.w600,
                            ),
                          ),
                          selected: selected,
                          selectedColor: AppColors.primarySoftOf(context),
                          onSelected: (_) {
                            setState(() {
                              _subcategoryController.text = sub;
                            });
                          },
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 14),
                  TextField(
                    controller: _titleController,
                    decoration: const InputDecoration(
                      labelText: 'Título de tu Publicación *',
                      hintText: 'Ej. Reparación de cortocircuitos y tableros',
                      prefixIcon: Icon(Icons.title_rounded),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Section 2: Ubicación Exacta en Mapa y Tarifa
              _buildSectionCard(
                stepTitle: '2. UBICACIÓN EXACTA EN RIOBAMBA Y TARIFA',
                children: [
                  if (hasExactLocation)
                    Container(
                      padding: const EdgeInsets.all(12),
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
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: const Icon(
                              Icons.location_on_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _selectedAddressRef.isNotEmpty
                                      ? _selectedAddressRef
                                      : 'Ubicación fijada en el mapa',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primaryInkOf(context),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'GPS exacto: ${_selectedLat!.toStringAsFixed(5)}, ${_selectedLng!.toStringAsFixed(5)}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontFamily: 'monospace',
                                    color: AppColors.textSecondaryOf(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: _pickExactLocation,
                            child: const Text(
                              'Cambiar',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.sandOf(context),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.borderOf(context)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Fija tu ubicación exacta de trabajo o taller en el mapa de Riobamba para que los clientes cercanos te encuentren.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondaryOf(context),
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 10),
                          ElevatedButton.icon(
                            onPressed: _pickExactLocation,
                            icon: const Icon(Icons.my_location_rounded,
                                size: 18, color: Colors.white),
                            label: const Text(
                              'Elegir ubicación exacta en el mapa / GPS',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                                color: Colors.white,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        flex: 4,
                        child: TextField(
                          controller: _priceController,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            color: AppColors.secondary,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Precio mínimo (\$) *',
                            prefixText: 'Desde \$ ',
                            fillColor: AppColors.secondarySoft,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 6,
                        child: TextField(
                          controller: _scheduleController,
                          decoration: const InputDecoration(
                            labelText: 'Horario *',
                            prefixIcon: Icon(Icons.access_time_rounded),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tarifa mínima referencial. El precio real final y los materiales se registran al validar el Pase QR.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondaryOf(context),
                      height: 1.3,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Section 3: Descripción Detallada
              _buildSectionCard(
                stepTitle: '3. DETALLE DEL SERVICIO',
                children: [
                  TextField(
                    controller: _descriptionController,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Descripción detallada de la labor *',
                      hintText:
                          'Detalla qué incluye el servicio, herramientas y experiencia...',
                      alignLabelWithHint: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),

              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: AppColors.terracottaGradient,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.secondary.withValues(alpha: 0.25),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: ElevatedButton.icon(
                  onPressed: _isSubmitting ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    minimumSize: const Size.fromHeight(50),
                  ),
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.publish_rounded, color: Colors.white),
                  label: Text(
                    _isSubmitting
                        ? 'Revisando y publicando...'
                        : (widget.initialOffer == null
                            ? 'Publicar en el Mapa de Riobamba'
                            : 'Guardar Cambios'),
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required String stepTitle,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            stepTitle,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: AppColors.primaryOf(context),
            ),
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}
