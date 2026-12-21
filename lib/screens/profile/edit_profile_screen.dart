import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/image_helper.dart';
import '../../core/utils/password_validator.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/app_update_service.dart';
import '../../services/content_moderation_service.dart';
import '../../services/storage_service.dart';
import '../../widgets/brand_widgets.dart';
import '../provider/identity_upload_screen.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _bioController;

  XFile? _selectedImage;
  Uint8List? _selectedImageBytes;
  bool _isSaving = false;
  bool _removePhoto = false;

  @override
  void initState() {
    super.initState();
    final user = Provider.of<AuthProvider>(context, listen: false).currentUser;
    _nameController = TextEditingController(text: user?.name ?? '');
    _phoneController = TextEditingController(text: user?.phone ?? '');
    _bioController = TextEditingController(text: user?.bio ?? '');
  }

  void _showChangePasswordDialog() {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    bool obscureCur = true;
    bool obscureNew = true;
    bool isSubmitting = false;

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final eval = PasswordStrengthValidator.evaluate(newCtrl.text);
            return AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22)),
              title: const Text(
                'Cambiar Contraseña Segura',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: currentCtrl,
                      obscureText: obscureCur,
                      decoration: InputDecoration(
                        labelText: 'Contraseña actual',
                        prefixIcon: const Icon(Icons.lock_outline_rounded),
                        suffixIcon: IconButton(
                          icon: Icon(obscureCur
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined),
                          onPressed: () =>
                              setDialogState(() => obscureCur = !obscureCur),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: newCtrl,
                      obscureText: obscureNew,
                      onChanged: (_) => setDialogState(() {}),
                      decoration: InputDecoration(
                        labelText: 'Nueva contraseña segura',
                        prefixIcon: const Icon(Icons.vpn_key_outlined),
                        suffixIcon: IconButton(
                          icon: Icon(obscureNew
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined),
                          onPressed: () =>
                              setDialogState(() => obscureNew = !obscureNew),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    PasswordStrengthIndicator(password: newCtrl.text),
                    const SizedBox(height: 10),
                    TextField(
                      controller: confirmCtrl,
                      obscureText: obscureNew,
                      decoration: const InputDecoration(
                        labelText: 'Confirmar nueva contraseña',
                        prefixIcon: Icon(Icons.lock_reset_rounded),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                      isSubmitting ? null : () => Navigator.pop(dialogCtx),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          if (currentCtrl.text.trim().isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Ingresa tu contraseña actual.'),
                                backgroundColor: AppColors.error,
                              ),
                            );
                            return;
                          }
                          if (!eval.isValid) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(eval.errorMessage ??
                                    'La nueva contraseña no cumple los requisitos de seguridad.'),
                                backgroundColor: AppColors.error,
                              ),
                            );
                            return;
                          }
                          if (newCtrl.text != confirmCtrl.text) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content:
                                    Text('Las nuevas contraseñas no coinciden.'),
                                backgroundColor: AppColors.error,
                              ),
                            );
                            return;
                          }

                          setDialogState(() => isSubmitting = true);
                          final auth =
                              Provider.of<AuthProvider>(context, listen: false);
                          final ok = await auth.changePassword(
                            currentPassword: currentCtrl.text,
                            newPassword: newCtrl.text,
                          );
                          if (!mounted) return;
                          if (dialogCtx.mounted) Navigator.pop(dialogCtx);

                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(ok
                                  ? 'Contraseña actualizada con seguridad.'
                                  : (auth.errorMessage ??
                                      'No se pudo cambiar la contraseña.')),
                              backgroundColor:
                                  ok ? AppColors.success : AppColors.error,
                            ),
                          );
                        },
                  child: isSubmitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Actualizar Clave'),
                ),
              ],
            );
          },
        );
      },
    ).whenComplete(() {
      currentCtrl.dispose();
      newCtrl.dispose();
      confirmCtrl.dispose();
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final image = await StorageService().pickImage(source: source);
      if (image != null) {
        final bytes = await image.readAsBytes();
        if (!mounted) return;
        setState(() {
          _selectedImage = image;
          _selectedImageBytes = bytes;
          _removePhoto = false;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al seleccionar imagen: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  void _showImageSourcePicker() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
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
                'Cambiar Foto de Perfil',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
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
                title: const Text('Tomar foto con la Cámara', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Usa tu cámara para una nueva foto', style: TextStyle(fontSize: 12)),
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
                subtitle: const Text('Selecciona una imagen guardada', style: TextStyle(fontSize: 12)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.gallery);
                },
              ),
              if (_selectedImage != null ||
                  (Provider.of<AuthProvider>(context, listen: false).currentUser?.photoUrl != null))
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.delete_outline_rounded, color: Colors.red.shade700),
                  ),
                  title: Text(
                    'Eliminar foto actual',
                    style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.w700),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() {
                      _selectedImage = null;
                      _selectedImageBytes = null;
                      _removePhoto = true;
                    });
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    final authProv = Provider.of<AuthProvider>(context, listen: false);
    final user = authProv.currentUser;
    if (user == null) return;

    setState(() {
      _isSaving = true;
    });

    try {
      // Revisión automática IA de foto de perfil, nombre y biografía antes de guardar
      final modResult = await ContentModerationService().moderatePublication(
        title: _nameController.text.trim(),
        description: _bioController.text.trim(),
        contextType: 'perfil_usuario',
        imageBytes: _removePhoto ? null : _selectedImageBytes,
      );
      if (!mounted) return;
      if (!modResult.approved) {
        setState(() => _isSaving = false);
        showDialog(
          context: context,
          builder: (alertCtx) => AlertDialog(
            title: const Text(
              'Contenido bloqueado automáticamente',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            content: Text(modResult.reason),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.pop(alertCtx),
                child: const Text('Corregir'),
              ),
            ],
          ),
        );
        return;
      }

      String? finalPhotoUrl = user.photoUrl;

      if (_removePhoto) {
        finalPhotoUrl = '';
      } else if (_selectedImage != null) {
        final uploadedUrl = await StorageService().uploadProfilePicture(
          userId: user.id,
          file: _selectedImage!,
        );
        if (uploadedUrl != null) {
          finalPhotoUrl = uploadedUrl;
        }
      }

      final success = await authProv.updateProfile(
        name: _nameController.text.trim(),
        phone: _phoneController.text.trim(),
        bio: _bioController.text.trim().isEmpty ? null : _bioController.text.trim(),
        photoUrl: finalPhotoUrl,
      );

      if (mounted) {
        setState(() {
          _isSaving = false;
        });

        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Row(
                children: [
                  Icon(Icons.check_circle_rounded, color: Colors.white),
                  SizedBox(width: 8),
                  Text('Perfil actualizado correctamente.'),
                ],
              ),
              backgroundColor: AppColors.success,
              behavior: SnackBarBehavior.floating,
            ),
          );
          Navigator.pop(context);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(authProv.errorMessage ?? 'Error al guardar los cambios.'),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al actualizar el perfil: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Widget _buildAvatar(UserModel? user) {
    ImageProvider? imageProvider;

    if (_selectedImageBytes != null) {
      imageProvider = MemoryImage(_selectedImageBytes!);
    } else if (!_removePhoto && user?.photoUrl != null && user!.photoUrl!.isNotEmpty) {
      imageProvider = resolveImageProvider(user.photoUrl);
    }

    return Center(
      child: Stack(
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: AppColors.primaryDark.withValues(alpha: 0.14),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: CircleAvatar(
              radius: 50,
              backgroundColor: AppColors.primaryDark,
              backgroundImage: imageProvider,
              child: imageProvider == null
                  ? Text(
                      user?.name.isNotEmpty == true ? user!.name[0].toUpperCase() : 'U',
                      style: const TextStyle(
                        fontSize: 38,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    )
                  : null,
            ),
          ),
          Positioned(
            bottom: 2,
            right: 2,
            child: Material(
              color: AppColors.secondary,
              shape: const CircleBorder(
                side: BorderSide(color: Colors.white, width: 2.5),
              ),
              elevation: 3,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _isSaving ? null : _showImageSourcePicker,
                child: const Padding(
                  padding: EdgeInsets.all(9.0),
                  child: Icon(
                    Icons.camera_alt_rounded,
                    size: 19,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProv = Provider.of<AuthProvider>(context);
    final user = authProv.currentUser;

    return Scaffold(
      appBar: const BrandGradientAppBar(
        title: 'Editar Mi Perfil',
        subtitle: 'Datos de contacto y presentación',
        showLogo: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ResponsiveContent(
          maxWidth: 640,
          child: Form(
            key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildAvatar(user),
              const SizedBox(height: 8),
              Center(
                child: TextButton.icon(
                  onPressed: _isSaving ? null : _showImageSourcePicker,
                  icon: const Icon(Icons.photo_camera_back_outlined, size: 17),
                  label: const Text(
                    'Cambiar foto de perfil',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: 16),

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
                    Text(
                      'INFORMACIÓN PERSONAL',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: AppColors.primaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Nombre y Apellido',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Ingresa tu nombre completo.';
                        }
                        if (val.trim().length < 3) {
                          return 'El nombre debe tener al menos 3 caracteres.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'WhatsApp / Celular',
                        hintText: 'Ej: 0991234567',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Ingresa tu número de contacto.';
                        }
                        if (val.trim().length < 9) {
                          return 'Ingresa un número válido (mín. 9 dígitos).';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _bioController,
                      maxLines: 3,
                      maxLength: 250,
                      decoration: InputDecoration(
                        labelText: 'Presentación / Biografía',
                        hintText: user?.role == UserRole.prestador
                            ? 'Describe tus servicios, experiencia y horario en Riobamba...'
                            : 'Cuéntanos un poco sobre ti...',
                        alignLabelWithHint: true,
                        prefixIcon: const Padding(
                          padding: EdgeInsets.only(bottom: 42),
                          child: Icon(Icons.description_outlined),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Read-only account card
              Container(
                decoration: BoxDecoration(
                  color: AppColors.elevatedOf(context),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.borderOf(context)),
                ),
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(Icons.lock_outline_rounded,
                          color: AppColors.primaryInkOf(context), size: 20),
                      title: Text(
                        'Cuenta verificada',
                        style: TextStyle(
                            fontSize: 11, color: AppColors.textSecondaryOf(context)),
                      ),
                      subtitle: Text(
                        user?.email ?? '',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: AppColors.textPrimaryOf(context),
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(
                        user?.isVerified == true ? Icons.verified_user_rounded : Icons.badge_outlined,
                        color: user?.isVerified == true
                            ? AppColors.successOf(context)
                            : AppColors.secondaryOf(context),
                        size: 21,
                      ),
                      title: Text(
                        'Rol: ${user?.role == UserRole.prestador ? "Prestador de Servicios" : user?.role == UserRole.admin ? "Administrador" : "Cliente"}',
                        style: TextStyle(
                            fontSize: 11, color: AppColors.textSecondaryOf(context)),
                      ),
                      subtitle: Text(
                        user?.identityStatus == IdentityStatus.verificado
                            ? 'Cédula Verificada'
                            : user?.identityStatus == IdentityStatus.pendiente
                                ? 'Cédula en revisión administrativa'
                                : 'Toca aquí para certificar tu cédula',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                          color: user?.isVerified == true
                              ? AppColors.successOf(context)
                              : AppColors.textPrimaryOf(context),
                        ),
                      ),
                      trailing: user?.role != UserRole.admin
                          ? Icon(Icons.chevron_right_rounded,
                              color: AppColors.textSecondaryOf(context))
                          : null,
                      onTap: user?.role != UserRole.admin
                          ? () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const IdentityUploadScreen(),
                                ),
                              );
                            }
                          : null,
                    ),
                    Divider(height: 1, color: AppColors.borderOf(context)),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 2),
                      leading: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.primarySoftOf(context),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(Icons.lock_reset_rounded,
                            size: 19, color: AppColors.primaryOf(context)),
                      ),
                      title: Text(
                        'Seguridad de Cuenta',
                        style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textMutedOf(context)),
                      ),
                      subtitle: Text(
                        'Cambiar a una contraseña segura',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                          color: AppColors.textPrimaryOf(context),
                        ),
                      ),
                      trailing: Icon(Icons.chevron_right_rounded,
                          color: AppColors.textSecondaryOf(context)),
                      onTap: _showChangePasswordDialog,
                    ),
                    Divider(height: 1, color: AppColors.borderOf(context)),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 2),
                      leading: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.secondarySoftOf(context),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(Icons.system_update_rounded,
                            size: 19, color: AppColors.secondaryOf(context)),
                      ),
                      title: Text(
                        'FleaMarket v${AppUpdateService.currentVersion} (Build #${AppUpdateService.currentBuildNumber})',
                        style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textMutedOf(context)),
                      ),
                      subtitle: Text(
                        'Buscar actualizaciones de la app',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                          color: AppColors.textPrimaryOf(context),
                        ),
                      ),
                      trailing: Icon(Icons.chevron_right_rounded,
                          color: AppColors.textSecondaryOf(context)),
                      onTap: () => AppUpdateService()
                          .checkAndPromptUpdate(context, manual: true),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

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
                  onPressed: _isSaving ? null : _handleSave,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    minimumSize: const Size.fromHeight(50),
                  ),
                  icon: _isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.2),
                        )
                      : const Icon(Icons.check_rounded, color: Colors.white),
                  label: Text(
                    _isSaving ? 'Guardando cambios...' : 'Guardar Cambios',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
        ),
      ),
    );
  }
}
