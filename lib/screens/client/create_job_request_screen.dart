import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../models/category_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/categories_provider.dart';
import '../../providers/job_requests_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/offers_provider.dart';
import '../../services/content_moderation_service.dart';
import '../../services/location_service.dart';
import '../../services/storage_service.dart';
import '../../widgets/brand_widgets.dart';

/// Pantalla para que el Cliente publique una necesidad de trabajo (sin precio fijo)
/// marcando su ubicación exacta en el mapa (GPS o tocando el punto exacto),
/// para que los prestadores la vean en el mapa y envíen sus cotizaciones.
class CreateJobRequestScreen extends StatefulWidget {
  const CreateJobRequestScreen({super.key});

  @override
  State<CreateJobRequestScreen> createState() => _CreateJobRequestScreenState();
}

class _CreateJobRequestScreenState extends State<CreateJobRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _referenceController = TextEditingController();
  final MapController _mapController = MapController();

  String? _selectedCategoryId;
  DateTime _selectedDate = DateTime.now();
  LatLng _selectedPoint = AppConstants.riobambaCenter;
  bool _hasCustomLocation = false;
  bool _locatingGps = false;
  bool _isSubmitting = false;

  XFile? _photoFile;
  Uint8List? _photoPreviewBytes;

  bool get _isDesktop {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.linux;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final loc = Provider.of<LocationService>(context, listen: false);
      if (loc.currentPosition != null) {
        final pos = LatLng(
          loc.currentPosition!.latitude,
          loc.currentPosition!.longitude,
        );
        setState(() {
          _selectedPoint = pos;
          _hasCustomLocation = true;
        });
        _mapController.move(pos, 15.8);
      }
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _referenceController.dispose();
    super.dispose();
  }

  Future<void> _useExactGps() async {
    setState(() => _locatingGps = true);
    try {
      final loc = Provider.of<LocationService>(context, listen: false);
      final pos = await loc.determinePosition();
      if (!mounted) return;
      if (pos != null) {
        final exact = LatLng(pos.latitude, pos.longitude);
        setState(() {
          _selectedPoint = exact;
          _hasCustomLocation = true;
        });
        _mapController.move(exact, 16.5);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ubicación GPS exacta fijada en el mapa.'),
            backgroundColor: AppColors.success,
            duration: Duration(seconds: 2),
          ),
        );
      } else if (loc.errorMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(loc.errorMessage!),
            backgroundColor: AppColors.warning,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _locatingGps = false);
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await StorageService().pickImage(source: source);
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _photoFile = picked;
        _photoPreviewBytes = bytes;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo cargar la foto: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final catProv = Provider.of<CategoriesProvider>(context, listen: false);
    final jobReqProv = Provider.of<JobRequestsProvider>(context, listen: false);
    final user = auth.currentUser;
    if (user == null) return;

    final activeCats = catProv.activeCategories;
    final ServiceCategory? chosenCat = activeCats
        .where((c) => c.id == _selectedCategoryId)
        .cast<ServiceCategory?>()
        .firstOrNull;
    if (chosenCat == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecciona el tipo de servicio que necesitas.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    // Revisión automática de texto + imagen (Local + Gemini Flash IA si está configurado)
    final modResult = await ContentModerationService().moderatePublication(
      title: _titleController.text.trim(),
      description: _descController.text.trim(),
      contextType: 'solicitud',
      imageBytes: _photoPreviewBytes,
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

    String? uploadedPhotoUrl;
    if (_photoFile != null) {
      try {
        uploadedPhotoUrl = await StorageService().uploadOrderPhoto(
          userId: user.id,
          file: _photoFile!,
        );
      } catch (e) {
        debugPrint('[CreateJobRequestScreen] Error subiendo foto: $e');
      }
    }

    if (!mounted) return;

    final createdReq = jobReqProv.publishRequest(
      clientId: user.id,
      clientName: user.name,
      clientPhone: user.phone,
      categoryId: chosenCat.id,
      categoryName: chosenCat.name,
      title: _titleController.text.trim(),
      description: _descController.text.trim(),
      photoUrl: uploadedPhotoUrl,
      latitude: _selectedPoint.latitude,
      longitude: _selectedPoint.longitude,
      addressReference: _referenceController.text.trim(),
      scheduledDate: _selectedDate,
    );

    // Notificar únicamente a los prestadores que tienen servicios publicados en esta categoría
    final offersProv = Provider.of<OffersProvider>(context, listen: false);
    final notifProv = Provider.of<NotificationsProvider>(context, listen: false);
    final targetCatLower = chosenCat.name.trim().toLowerCase();
    final matchingProviderIds = offersProv.allOffers
        .where((o) =>
            !o.isModerated &&
            o.providerId.isNotEmpty &&
            o.providerId != user.id &&
            (o.categoryId == chosenCat.id ||
                o.categoryName.trim().toLowerCase() == targetCatLower))
        .map((o) => o.providerId)
        .toSet();

    for (final providerId in matchingProviderIds) {
      notifProv.addNotification(
        targetUserId: providerId,
        title: 'Nueva solicitud de ${chosenCat.name}',
        message:
            '${user.name} necesita "${createdReq.title}" en Riobamba. Abre Solicitudes para enviar tu cotización.',
        type: 'job_request',
        relatedId: createdReq.id,
      );
    }

    if (!mounted) return;
    setState(() => _isSubmitting = false);
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final catProv = Provider.of<CategoriesProvider>(context);
    final activeCats = catProv.activeCategories;
    final effectiveCatId = activeCats.any((c) => c.id == _selectedCategoryId)
        ? _selectedCategoryId
        : (activeCats.isNotEmpty ? activeCats.first.id : null);
    _selectedCategoryId ??= effectiveCatId;

    final isDark = AppColors.isDark(context);

    return Scaffold(
      appBar: const BrandGradientAppBar(
        title: 'Publicar Necesidad',
        subtitle: 'Recibe ofertas de técnicos en el mapa',
        showLogo: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ResponsiveContent(
          maxWidth: 740,
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Banner informativo del modelo de cotización
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: AppColors.secondarySoftOf(context),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.secondaryOf(context).withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.local_offer_outlined,
                        color: AppColors.secondaryOf(context),
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Publica lo que necesitas y tu ubicación exacta. Los prestadores cercanos verán tu solicitud en el mapa y te enviarán su precio para que aceptes o deniegues.',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.35,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimaryOf(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Sección 1: Detalle del servicio requerido
                _buildCard(
                  context,
                  stepTitle: '1. ¿QUÉ SERVICIO NECESITAS?',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: effectiveCatId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Tipo de servicio / Oficio *',
                          prefixIcon: Icon(Icons.handyman_outlined),
                        ),
                        items: activeCats.map((cat) {
                          final style = CategoryVisualStyle.resolve(
                            '${cat.id} ${cat.name}',
                            customIcon: cat.icon,
                          );
                          return DropdownMenuItem<String>(
                            value: cat.id,
                            child: Row(
                              children: [
                                Icon(
                                  style.icon,
                                  size: 18,
                                  color: style.adaptiveAccent(context),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    cat.name,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                        onChanged: (val) => setState(() => _selectedCategoryId = val),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _titleController,
                        textCapitalization: TextCapitalization.sentences,
                        maxLength: 80,
                        decoration: const InputDecoration(
                          labelText: 'Título de tu necesidad *',
                          hintText: 'Ej. Fuga de agua bajo el lavabo de cocina',
                          prefixIcon: Icon(Icons.title_rounded),
                        ),
                        validator: (val) {
                          if (val == null || val.trim().length < 5) {
                            return 'Escribe un título breve (mín. 5 caracteres).';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _descController,
                        maxLines: 3,
                        maxLength: 320,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Describe qué necesitas que haga el técnico *',
                          hintText:
                              'Explica el problema, materiales si ya los tienes y horario disponible...',
                          alignLabelWithHint: true,
                        ),
                        validator: (val) {
                          if (val == null || val.trim().length < 10) {
                            return 'Describe el trabajo con un poco más de detalle (mín. 10 caracteres).';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 10),

                      // Fecha requerida
                      OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _selectedDate,
                            firstDate: DateTime.now(),
                            lastDate: DateTime.now().add(const Duration(days: 60)),
                          );
                          if (picked != null) {
                            setState(() => _selectedDate = picked);
                          }
                        },
                        icon: Icon(
                          Icons.calendar_today_rounded,
                          size: 17,
                          color: AppColors.primaryOf(context),
                        ),
                        label: Text(
                          'Fecha deseada: ${DateFormat('dd/MM/yyyy').format(_selectedDate)}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Sección 2: Ubicación exacta estilo inDrive (Mapa interactivo + GPS)
                _buildCard(
                  context,
                  stepTitle: '2. UBICACIÓN EXACTA EN EL MAPA',
                  trailing: TextButton.icon(
                    onPressed: _locatingGps ? null : _useExactGps,
                    style: TextButton.styleFrom(
                      backgroundColor: AppColors.primarySoftOf(context),
                      foregroundColor: AppColors.primaryOf(context),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      minimumSize: Size.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: _locatingGps
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.my_location_rounded, size: 15),
                    label: Text(
                      _locatingGps ? 'Ubicando...' : 'Usar mi GPS',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Toca en el mapa el punto exacto donde se realizará el trabajo (o pulsa "Usar mi GPS").',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondaryOf(context),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          height: 225,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: AppColors.primaryOf(context).withValues(alpha: 0.45),
                            ),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Stack(
                            children: [
                              FlutterMap(
                                mapController: _mapController,
                                options: MapOptions(
                                  initialCenter: _selectedPoint,
                                  initialZoom: 15.2,
                                  minZoom: AppConstants.minZoom,
                                  maxZoom: AppConstants.maxZoom,
                                  onTap: (_, latLng) {
                                    setState(() {
                                      _selectedPoint = latLng;
                                      _hasCustomLocation = true;
                                    });
                                  },
                                ),
                                children: [
                                  TileLayer(
                                    urlTemplate: AppConstants.osmTileUrl,
                                    userAgentPackageName:
                                        AppConstants.userAgentPackageName,
                                    tileBuilder: isDark
                                        ? (context, tileWidget, tile) {
                                            return ColorFiltered(
                                              colorFilter: const ColorFilter.matrix(
                                                <double>[
                                                  -0.86, 0, 0, 0, 218,
                                                  0, -0.82, 0, 0, 232,
                                                  0, 0, -0.78, 0, 240,
                                                  0, 0, 0, 1, 0,
                                                ],
                                              ),
                                              child: tileWidget,
                                            );
                                          }
                                        : null,
                                  ),
                                  MarkerLayer(
                                    markers: [
                                      Marker(
                                        point: _selectedPoint,
                                        width: 52,
                                        height: 52,
                                        alignment: Alignment.topCenter,
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Container(
                                              width: 36,
                                              height: 36,
                                              decoration: BoxDecoration(
                                                color: AppColors.secondary,
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                  color: Colors.white,
                                                  width: 2.5,
                                                ),
                                                boxShadow: const [
                                                  BoxShadow(
                                                    color: Colors.black38,
                                                    blurRadius: 8,
                                                    offset: Offset(0, 3),
                                                  ),
                                                ],
                                              ),
                                              child: const Icon(
                                                Icons.location_on_rounded,
                                                color: Colors.white,
                                                size: 21,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),

                              // Coordenadas exactas en vivo
                              Positioned(
                                top: 8,
                                left: 8,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceOf(context)
                                        .withValues(alpha: 0.94),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: AppColors.borderOf(context),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        _hasCustomLocation
                                            ? Icons.check_circle_rounded
                                            : Icons.touch_app_rounded,
                                        size: 13,
                                        color: _hasCustomLocation
                                            ? AppColors.successOf(context)
                                            : AppColors.secondaryOf(context),
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        '${_selectedPoint.latitude.toStringAsFixed(5)}, ${_selectedPoint.longitude.toStringAsFixed(5)}',
                                        style: TextStyle(
                                          fontFamily: 'monospace',
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.textPrimaryOf(context),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              // Controles + / -
                              Positioned(
                                bottom: 10,
                                right: 10,
                                child: Column(
                                  children: [
                                    _miniMapBtn(
                                      context,
                                      Icons.add_rounded,
                                      () {
                                        final z = (_mapController.camera.zoom + 1)
                                            .clamp(AppConstants.minZoom, AppConstants.maxZoom);
                                        _mapController.move(_mapController.camera.center, z);
                                      },
                                    ),
                                    const SizedBox(height: 6),
                                    _miniMapBtn(
                                      context,
                                      Icons.remove_rounded,
                                      () {
                                        final z = (_mapController.camera.zoom - 1)
                                            .clamp(AppConstants.minZoom, AppConstants.maxZoom);
                                        _mapController.move(_mapController.camera.center, z);
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _referenceController,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Referencia exacta (calle, número o color de casa) *',
                          hintText:
                              'Ej. Av. Canónigo Ramos y 11 de Noviembre, casa portón café',
                          prefixIcon: Icon(Icons.signpost_outlined),
                        ),
                        validator: (val) {
                          if (val == null || val.trim().length < 4) {
                            return 'Agrega una referencia corta para ayudar al técnico a llegar.';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Sección 3: Foto opcional del problema
                _buildCard(
                  context,
                  stepTitle: '3. FOTO DEL PROBLEMA (OPCIONAL)',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_photoPreviewBytes != null)
                        Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.memory(
                                _photoPreviewBytes!,
                                height: 155,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                            ),
                            Positioned(
                              top: 8,
                              right: 8,
                              child: InkWell(
                                onTap: () => setState(() {
                                  _photoFile = null;
                                  _photoPreviewBytes = null;
                                }),
                                child: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.65),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.close_rounded,
                                    color: Colors.white,
                                    size: 16,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        )
                      else
                        Row(
                          children: [
                            if (!_isDesktop) ...[
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => _pickPhoto(ImageSource.camera),
                                  icon: Icon(
                                    Icons.photo_camera_outlined,
                                    size: 18,
                                    color: AppColors.primaryOf(context),
                                  ),
                                  label: const Text('Tomar Foto'),
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _pickPhoto(ImageSource.gallery),
                                icon: Icon(
                                  Icons.add_photo_alternate_outlined,
                                  size: 18,
                                  color: AppColors.primaryOf(context),
                                ),
                                label: Text(
                                  _isDesktop ? 'Adjuntar Foto' : 'Galería',
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Botón publicar en el mapa
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: AppColors.terracottaGradient,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.secondary.withValues(alpha: 0.28),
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
                      minimumSize: const Size.fromHeight(52),
                    ),
                    icon: _isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.campaign_rounded, color: Colors.white),
                    label: Text(
                      _isSubmitting
                          ? 'Publicando en el mapa...'
                          : 'Publicar Necesidad en el Mapa',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCard(
    BuildContext context, {
    required String stepTitle,
    required Widget child,
    Widget? trailing,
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  stepTitle,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: AppColors.primaryOf(context),
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _miniMapBtn(BuildContext context, IconData icon, VoidCallback onTap) {
    return Material(
      color: AppColors.surfaceOf(context),
      elevation: 2,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.borderOf(context)),
          ),
          child: Icon(icon, size: 18, color: AppColors.textPrimaryOf(context)),
        ),
      ),
    );
  }
}
