import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/riobamba_locations.dart';
import '../../models/service_offer_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/offers_provider.dart';
import '../../providers/categories_provider.dart';

class CreateOfferScreen extends StatefulWidget {
  final ServiceOffer? initialOffer; // For edit mode if needed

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

  void _submit() {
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
      isActive: true,
      createdAt: DateTime.now(),
    );

    if (widget.initialOffer == null) {
      offersProv.addOffer(newOffer);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('¡Oferta de empleo/servicio publicada con éxito en Riobamba!'),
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

    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final catProv = Provider.of<CategoriesProvider>(context);

    // Default select first category if null
    if (_selectedCategoryId == null && catProv.activeCategories.isNotEmpty) {
      _selectedCategoryId = catProv.activeCategories.first.id;
      _selectedSubcategory = catProv.activeCategories.first.subcategories.first;
    }

    final currentCategory = _selectedCategoryId != null
        ? catProv.getCategoryById(_selectedCategoryId!)
        : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.initialOffer == null ? 'Publicar Nueva Oferta' : 'Editar Oferta'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Información del Empleo o Servicio Ocasional',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 14),

            TextField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Título de la Publicación *',
                hintText: 'Ej. Reparación de cortocircuitos e instalaciones eléctricas',
                prefixIcon: Icon(Icons.title),
              ),
            ),
            const SizedBox(height: 14),

            // Category Dropdown
            DropdownButtonFormField<String>(
              initialValue: _selectedCategoryId,
              decoration: const InputDecoration(
                labelText: 'Categoría Ocupacional *',
                prefixIcon: Icon(Icons.category),
              ),
              items: catProv.activeCategories.map((c) {
                return DropdownMenuItem(
                  value: c.id,
                  child: Row(
                    children: [
                      Icon(c.icon, size: 18, color: AppColors.primary),
                      const SizedBox(width: 8),
                      Text(c.name, style: const TextStyle(fontSize: 13)),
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
            const SizedBox(height: 14),

            // Subcategory Dropdown
            if (currentCategory != null)
              DropdownButtonFormField<String>(
                initialValue: _selectedSubcategory,
                decoration: const InputDecoration(
                  labelText: 'Subcategoría o Tarea Específica *',
                  prefixIcon: Icon(Icons.subdirectory_arrow_right),
                ),
                items: currentCategory.subcategories.map((sub) {
                  return DropdownMenuItem(
                    value: sub,
                    child: Text(sub, style: const TextStyle(fontSize: 13)),
                  );
                }).toList(),
                onChanged: (sub) {
                  setState(() {
                    _selectedSubcategory = sub;
                  });
                },
              ),
            const SizedBox(height: 14),

            // Sector in Riobamba
            DropdownButtonFormField<RiobambaLocationItem>(
              initialValue: _selectedLocation,
              decoration: const InputDecoration(
                labelText: 'Ubicación / Sector en Riobamba *',
                prefixIcon: Icon(Icons.location_on, color: Colors.redAccent),
              ),
              items: RiobambaLocations.predefinedLocations.map((loc) {
                return DropdownMenuItem(
                  value: loc,
                  child: Text('${loc.name} (${loc.sector})', style: const TextStyle(fontSize: 13)),
                );
              }).toList(),
              onChanged: (loc) {
                setState(() {
                  _selectedLocation = loc;
                });
              },
            ),
            const SizedBox(height: 14),

            // Price and Schedule
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _priceController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Precio Ref. (\$) *',
                      prefixText: '\$ ',
                      prefixIcon: Icon(Icons.attach_money),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _scheduleController,
                    decoration: const InputDecoration(
                      labelText: 'Horario *',
                      prefixIcon: Icon(Icons.access_time),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Description
            TextField(
              controller: _descriptionController,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Descripción detallada de la labor *',
                hintText: 'Detalla qué incluye el servicio, herramientas que posees y garantías...',
                prefixIcon: Icon(Icons.description_outlined),
              ),
            ),
            const SizedBox(height: 24),

            ElevatedButton(
              onPressed: _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: Text(
                widget.initialOffer == null ? 'Publicar en el Mapa de Riobamba' : 'Guardar Cambios',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
