import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/riobamba_locations.dart';
import '../../models/service_offer_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/categories_provider.dart';
import '../../providers/offers_provider.dart';
import '../../services/content_moderation_service.dart';
import '../../widgets/brand_widgets.dart';

class CreateOfferScreen extends StatefulWidget {
  final ServiceOffer? initialOffer;

  const CreateOfferScreen({super.key, this.initialOffer});

  @override
  State<CreateOfferScreen> createState() => _CreateOfferScreenState();
}

class _CreateOfferScreenState extends State<CreateOfferScreen> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _scheduleController = TextEditingController(text: 'Lunes a Sábado: 08:00 - 18:00');

  String? _selectedCategoryId;
  String? _selectedSubcategory;
  RiobambaLocationItem? _selectedLocation;

  @override
  void initState() {
    super.initState();
    _selectedLocation = RiobambaLocations.predefinedLocations.first;

    if (widget.initialOffer != null) {
      final off = widget.initialOffer!;
      _titleController.text = off.title;
      _descriptionController.text = off.description;
      _priceController.text = off.priceRef.toStringAsFixed(0);
      _scheduleController.text = off.schedule;
      _selectedCategoryId = off.categoryId;
      _selectedSubcategory = off.subcategory;
      final matchLoc = RiobambaLocations.predefinedLocations
          .where((l) => l.name == off.sectorName)
          .firstOrNull;
      if (matchLoc != null) {
        _selectedLocation = matchLoc;
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _scheduleController.dispose();
    super.dispose();
  }

  bool _isSubmitting = false;

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();
    final price = double.tryParse(_priceController.text.trim());
    final schedule = _scheduleController.text.trim();

    if (title.isEmpty ||
        description.isEmpty ||
        price == null ||
        _selectedCategoryId == null ||
        _selectedSubcategory == null ||
        _selectedLocation == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor completa todos los campos requeridos.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    final modResult = await ContentModerationService().moderatePublication(
      title: title,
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

    final newOffer = ServiceOffer(
      id: widget.initialOffer?.id ?? 'offer_${DateTime.now().millisecondsSinceEpoch}',
      providerId: user?.id ?? 'user_prestador_01',
      providerName: user?.name ?? 'Mateo Yucta',
      providerRating: user?.rating ?? 5.0,
      providerPhone: user?.phone ?? '0998123456',
      providerIsVerified: user?.isVerified ?? false,
      title: title,
      description: description,
      categoryId: _selectedCategoryId!,
      categoryName: cat?.name ?? 'Servicios Generales',
      subcategory: _selectedSubcategory!,
      priceRef: price,
      schedule: schedule,
      latitude: _selectedLocation!.position.latitude,
      longitude: _selectedLocation!.position.longitude,
      sectorName: _selectedLocation!.name,
      isActive: widget.initialOffer?.isActive ?? true,
      createdAt: widget.initialOffer?.createdAt ?? DateTime.now(),
    );

    if (widget.initialOffer == null) {
      offersProv.addOffer(newOffer);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            modResult.usedAi
                ? '¡Oferta aprobada por revisión IA y publicada en Riobamba!'
                : '¡Oferta publicada con éxito en el mapa de Riobamba!',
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
      _selectedSubcategory = catProv.activeCategories.first.subcategories.firstOrNull;
    }

    final currentCategory = _selectedCategoryId != null
        ? catProv.getCategoryById(_selectedCategoryId!)
        : null;

    if (currentCategory != null &&
        _selectedSubcategory != null &&
        !currentCategory.subcategories.contains(_selectedSubcategory)) {
      _selectedSubcategory = currentCategory.subcategories.firstOrNull;
    }

    return Scaffold(
      appBar: BrandGradientAppBar(
        title: widget.initialOffer == null ? 'Publicar Servicio en Riobamba' : 'Editar Oferta',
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
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                  onChanged: (catId) {
                    setState(() {
                      _selectedCategoryId = catId;
                      final cat = catProv.getCategoryById(catId!);
                      _selectedSubcategory = cat?.subcategories.firstOrNull;
                    });
                  },
                ),
                const SizedBox(height: 12),
                if (currentCategory != null) ...[
                  DropdownButtonFormField<String>(
                    initialValue: _selectedSubcategory,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Tarea Específica *',
                      prefixIcon: Icon(Icons.check_circle_outline_rounded),
                    ),
                    items: currentCategory.subcategories.map((sub) {
                      return DropdownMenuItem(
                        value: sub,
                        child: Text(sub, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                      );
                    }).toList(),
                    onChanged: (sub) {
                      setState(() {
                        _selectedSubcategory = sub;
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                ],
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

            // Section 2: Ubicación y Tarifa
            _buildSectionCard(
              stepTitle: '2. UBICACIÓN EN RIOBAMBA Y TARIFA',
              children: [
                DropdownButtonFormField<RiobambaLocationItem>(
                  initialValue: _selectedLocation,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Sector de Atención *',
                    prefixIcon: Icon(Icons.place_rounded, color: AppColors.secondary),
                  ),
                  items: RiobambaLocations.predefinedLocations.map((loc) {
                    return DropdownMenuItem(
                      value: loc,
                      child: Text(
                        '${loc.name} (${loc.sector})',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13),
                      ),
                    );
                  }).toList(),
                  onChanged: (loc) {
                    setState(() {
                      _selectedLocation = loc;
                    });
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: TextField(
                        controller: _priceController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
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
                    hintText: 'Detalla qué incluye el servicio, herramientas y experiencia...',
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
                onPressed: _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  minimumSize: const Size.fromHeight(50),
                ),
                icon: const Icon(Icons.publish_rounded, color: Colors.white),
                label: Text(
                  widget.initialOffer == null ? 'Publicar en el Mapa de Riobamba' : 'Guardar Cambios',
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
