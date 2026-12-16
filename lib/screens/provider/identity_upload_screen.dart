import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/ecuador_cedula_validator.dart';
import '../../core/utils/image_helper.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/storage_service.dart';
import '../../widgets/brand_widgets.dart';

class IdentityUploadScreen extends StatefulWidget {
  const IdentityUploadScreen({super.key});

  @override
  State<IdentityUploadScreen> createState() => _IdentityUploadScreenState();
}

class _IdentityUploadScreenState extends State<IdentityUploadScreen> {
  final _cedulaNumberController = TextEditingController();
  XFile? _selectedImageFile;
  Uint8List? _selectedImageBytes;
  String? _existingImageUrl;
  bool _isUploading = false;

  bool get _isDesktop {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.linux;
  }

  bool get _hasValidExistingImage =>
      _existingImageUrl != null &&
      _existingImageUrl!.trim().isNotEmpty &&
      (_existingImageUrl!.startsWith('http') ||
          _existingImageUrl!.startsWith('data:image'));

  @override
  void initState() {
    super.initState();
    
    final user = Provider.of<AuthProvider>(context, listen: false).currentUser;
    if (user != null) {
      if (user.cedulaNumber != null && user.cedulaNumber!.isNotEmpty) {
        _cedulaNumberController.text = user.cedulaNumber!;
      }
      if (user.cedulaFrontUrl != null && user.cedulaFrontUrl!.trim().isNotEmpty) {
        _existingImageUrl = user.cedulaFrontUrl!.trim();
      }
    }
  }

  @override
  void dispose() {
    _cedulaNumberController.dispose();
    super.dispose();
  }

  void _showImageSourceSelector() {
    if (_isDesktop) {
      _pickImage(ImageSource.gallery);
      return;
    }

    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const Text(
                  'Capturar Cédula de Identidad',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.camera_alt_rounded, color: AppColors.primary),
                  ),
                  title: const Text('Tomar Foto con la Cámara', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Capturar directamente el documento físico', style: TextStyle(fontSize: 12)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickImage(ImageSource.camera);
                  },
                ),
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.secondarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.photo_library_rounded, color: AppColors.secondary),
                  ),
                  title: const Text('Elegir de la Galería', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Seleccionar una imagen guardada', style: TextStyle(fontSize: 12)),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickImage(ImageSource.gallery);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final file = await StorageService().pickImage(source: source);
      if (file == null) return;

      final bytes = await file.readAsBytes();
      if (!mounted) return;

      setState(() {
        _selectedImageFile = file;
        _selectedImageBytes = bytes;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Foto frontal seleccionada y lista para enviar.'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo cargar la imagen ($e).'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _submitVerification() async {
    final cedula = _cedulaNumberController.text.trim();
    final validation = EcuadorCedulaValidator.validate(cedula);
    if (!validation.isValid) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(validation.message),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    if (_selectedImageFile == null && !_hasValidExistingImage) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Debes capturar o seleccionar la foto frontal de tu cédula.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final userId = auth.currentUser?.id ?? 'user_${DateTime.now().millisecondsSinceEpoch}';

    setState(() {
      _isUploading = true;
    });

    try {
      String finalImageUrl = _existingImageUrl ?? '';

      if (_selectedImageFile != null) {
        finalImageUrl = await StorageService().uploadCedulaFront(
          userId: userId,
          cedulaNumber: cedula,
          file: _selectedImageFile!,
        );
      }

      final saved = await auth.submitCedulaVerification(
        cedulaNumber: cedula,
        frontImagePath: finalImageUrl,
        imageSha256: StorageService().lastUploadedCedulaSha256,
      );

      if (!mounted) return;
      setState(() {
        _isUploading = false;
      });

      if (saved) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('¡Documento enviado! La administración revisará tu identidad en breve.'),
            backgroundColor: AppColors.success,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(auth.errorMessage ?? 'No se pudo registrar la verificación.'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isUploading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al subir la cédula: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final user = auth.currentUser;
    final status = user?.identityStatus ?? IdentityStatus.sinSubir;
    final isCaptured = _selectedImageFile != null || _hasValidExistingImage;

    return Scaffold(
      appBar: const BrandGradientAppBar(
        title: 'Certificación de Identidad',
        subtitle: 'Seguridad Comunitaria Riobamba',
        showLogo: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ResponsiveContent(
          maxWidth: 680,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 3-Step Guided Stepper
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                color: AppColors.surfaceOf(context),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.borderOf(context)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildStepLabel(
                    '① Subir C.I.',
                    active: true,
                    color: AppColors.primary,
                  ),
                  const Expanded(child: Divider(indent: 8, endIndent: 8)),
                  _buildStepLabel(
                    '② Revisión',
                    active: status == IdentityStatus.pendiente || status == IdentityStatus.verificado,
                    color: AppColors.secondary,
                  ),
                  const Expanded(child: Divider(indent: 8, endIndent: 8)),
                  _buildStepLabel(
                    '③ Insignia',
                    active: status == IdentityStatus.verificado,
                    color: AppColors.success,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            if (status == IdentityStatus.rechazado)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: AppColors.errorSoftOf(context),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: AppColors.errorOf(context).withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline_rounded, color: AppColors.errorOf(context)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Tu documento anterior fue rechazado. Sube una fotografía nítida y legible.',
                        style: TextStyle(fontSize: 12, color: AppColors.errorOf(context)),
                      ),
                    ),
                  ],
                ),
              ),

            // Form & Ecuadorian ID Frame Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surfaceOf(context),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.borderOf(context)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'NÚMERO DE CÉDULA ECUATORIANA',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      _buildStatusBadge(status),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _cedulaNumberController,
                    keyboardType: TextInputType.number,
                    maxLength: 10,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      letterSpacing: 1.4,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Cédula (10 dígitos) *',
                      hintText: '0604123456',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                  ),
                  if (_cedulaNumberController.text.trim().length == 10) ...[
                    Builder(
                      builder: (context) {
                        final res = EcuadorCedulaValidator.validate(
                          _cedulaNumberController.text.trim(),
                        );
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: res.isValid
                                ? AppColors.successSoftOf(context)
                                : AppColors.errorSoftOf(context),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: res.isValid
                                  ? AppColors.successOf(context).withValues(alpha: 0.35)
                                  : AppColors.errorOf(context).withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                res.isValid
                                    ? Icons.check_circle_rounded
                                    : Icons.error_outline_rounded,
                                size: 16,
                                color: res.isValid
                                    ? AppColors.successOf(context)
                                    : AppColors.errorOf(context),
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  res.message,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: res.isValid
                                        ? AppColors.successOf(context)
                                        : AppColors.errorOf(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                  const SizedBox(height: 12),

                  const Text(
                    'CARA FRONTAL LEGIBLE',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),

                  InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: _isUploading ? null : _showImageSourceSelector,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isCaptured
                            ? AppColors.primarySoftOf(context)
                            : AppColors.elevatedOf(context),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isCaptured
                              ? AppColors.primaryOf(context)
                              : AppColors.borderOf(context),
                          width: isCaptured ? 1.8 : 1.2,
                        ),
                      ),
                      child: Column(
                        children: [
                          if (_selectedImageBytes != null)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.memory(
                                _selectedImageBytes!,
                                height: 165,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                            )
                          else if (_hasValidExistingImage)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: buildSmartImage(
                                _existingImageUrl,
                                height: 165,
                                width: double.infinity,
                              ),
                            )
                          else
                            Container(
                              height: 120,
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: AppColors.surfaceOf(context),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppColors.borderOf(context)),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.badge_outlined,
                                      size: 36, color: AppColors.primaryOf(context)),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Sin imagen seleccionada',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textSecondaryOf(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.camera_alt_rounded,
                                  size: 16, color: AppColors.primaryInkOf(context)),
                              const SizedBox(width: 6),
                              Text(
                                isCaptured
                                    ? 'Tocar para cambiar fotografía'
                                    : 'Tocar para capturar con cámara o galería',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primaryInkOf(context),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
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
                onPressed: _isUploading ? null : _submitVerification,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  minimumSize: const Size.fromHeight(50),
                ),
                icon: _isUploading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                      )
                    : const Icon(Icons.cloud_upload_outlined, color: Colors.white),
                label: Text(
                  _isUploading ? 'Enviando Documento...' : 'Enviar Documento a Validación',
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
          ),
        ),
      ),
    );
  }

  Widget _buildStepLabel(String text, {required bool active, required Color color}) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w800,
        color: active ? color : AppColors.textMuted,
      ),
    );
  }

  Widget _buildStatusBadge(IdentityStatus status) {
    Color bg;
    Color fg;
    String label;

    switch (status) {
      case IdentityStatus.verificado:
        bg = AppColors.successSoftOf(context);
        fg = AppColors.successOf(context);
        label = '✓ Verificado';
        break;
      case IdentityStatus.pendiente:
        bg = AppColors.secondarySoftOf(context);
        fg = AppColors.secondaryOf(context);
        label = 'En Revisión';
        break;
      case IdentityStatus.rechazado:
        bg = AppColors.errorSoftOf(context);
        fg = AppColors.errorOf(context);
        label = 'Rechazado';
        break;
      case IdentityStatus.sinSubir:
        bg = AppColors.elevatedOf(context);
        fg = AppColors.textSecondaryOf(context);
        label = 'Pendiente';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        label,
        style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 10.5),
      ),
    );
  }
}
