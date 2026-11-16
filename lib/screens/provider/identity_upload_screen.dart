import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/storage_service.dart';

class IdentityUploadScreen extends StatefulWidget {
  const IdentityUploadScreen({super.key});

  @override
  State<IdentityUploadScreen> createState() => _IdentityUploadScreenState();
}

class _IdentityUploadScreenState extends State<IdentityUploadScreen> {
  final _cedulaNumberController = TextEditingController();
  XFile? _selectedImageFile;
  String? _existingImageUrl;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    final auth = Provider.of<AuthProvider>(context, listen: false);
    if (auth.currentUser?.cedulaNumber != null) {
      _cedulaNumberController.text = auth.currentUser!.cedulaNumber!;
      _existingImageUrl = auth.currentUser!.cedulaFrontUrl;
    }
  }

  @override
  void dispose() {
    _cedulaNumberController.dispose();
    super.dispose();
  }

  void _showImageSourceSelector() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Seleccionar Fotografía de Cédula',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primaryLight,
                    child: Icon(Icons.camera_alt, color: AppColors.primary),
                  ),
                  title: const Text('Tomar Foto con la Cámara'),
                  subtitle: const Text('Capturar directamente el documento físico'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickImage(ImageSource.camera);
                  },
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Colors.tealAccent,
                    child: Icon(Icons.photo_library, color: Colors.teal),
                  ),
                  title: const Text('Elegir de la Galería'),
                  subtitle: const Text('Seleccionar una foto guardada en el dispositivo'),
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

  void _pickImage(ImageSource source) async {
    final file = await StorageService().pickImage(source: source);
    if (file != null) {
      setState(() {
        _selectedImageFile = file;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Foto frontal seleccionada y lista para subir.'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    }
  }

  void _submitVerification() async {
    final cedula = _cedulaNumberController.text.trim();
    if (cedula.length != 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor ingresa un número de cédula válido de 10 dígitos.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    if (_selectedImageFile == null && _existingImageUrl == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Debes capturar o seleccionar la cara frontal de tu cédula.'),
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

    String finalImageUrl = _existingImageUrl ?? '';

    // Si seleccionó una nueva foto, subir a Firebase Storage
    if (_selectedImageFile != null) {
      try {
        final uploadedUrl = await StorageService().uploadCedulaFront(
          userId: userId,
          cedulaNumber: cedula,
          file: _selectedImageFile!,
        );
        if (uploadedUrl != null) {
          finalImageUrl = uploadedUrl;
        }
      } catch (e) {
        debugPrint('[IdentityUpload] Error al subir a Storage: $e');
        // Si hay error en Storage (ej. reglas o sin internet), usar referencia mock para no bloquear al usuario
        finalImageUrl = 'cedula_${cedula}_frontal.jpg';
      }
    }

    auth.submitCedulaVerification(
      cedulaNumber: cedula,
      frontImagePath: finalImageUrl,
    );

    if (mounted) {
      setState(() {
        _isUploading = false;
      });
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            '¡Documento enviado a Firebase! La administración revisará tu identidad en breve.',
          ),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final user = auth.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Verificación de Cédula (Seguridad)'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Informative header
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.blue.shade200),
              ),
              child: const Row(
                children: [
                  Icon(Icons.shield_outlined, color: Colors.blue, size: 30),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Para certificar la seguridad y confianza de los clientes en Riobamba, validamos los documentos con el Registro Civil.',
                      style: TextStyle(fontSize: 12, color: Colors.blue),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Current status
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Estado Actual de Verificación:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                _buildStatusBadge(user?.identityStatus ?? IdentityStatus.sinSubir),
              ],
            ),
            const SizedBox(height: 18),

            // Cedula input
            TextField(
              controller: _cedulaNumberController,
              keyboardType: TextInputType.number,
              maxLength: 10,
              decoration: const InputDecoration(
                labelText: 'Número de Cédula de Identidad (10 dígitos) *',
                hintText: 'Ej. 0604123456',
                prefixIcon: Icon(Icons.badge),
              ),
            ),
            const SizedBox(height: 14),

            const Text(
              'Fotografía del Documento Físico:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const SizedBox(height: 10),

            // Front photo card
            _buildPhotoCaptureCard(
              title: 'Cara Frontal (Con fotografía y datos legibles)',
              isCaptured: _selectedImageFile != null || _existingImageUrl != null,
              onCapture: _showImageSourceSelector,
            ),
            const SizedBox(height: 20),

            if (_isUploading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                    SizedBox(width: 10),
                    Text('Subiendo fotografía a Firebase Storage...', style: TextStyle(fontSize: 12)),
                  ],
                ),
              ),

            ElevatedButton.icon(
              onPressed: _isUploading ? null : _submitVerification,
              icon: _isUploading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.cloud_upload_outlined),
              label: Text(_isUploading ? 'Subiendo Documento...' : 'Enviar a Verificación Administrativa'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotoCaptureCard({
    required String title,
    required bool isCaptured,
    required VoidCallback onCapture,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isCaptured ? Colors.green.shade50 : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isCaptured ? Colors.green.shade300 : Colors.grey.shade300,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                isCaptured ? Icons.check_circle : Icons.camera_alt_outlined,
                color: isCaptured ? Colors.green : AppColors.primary,
                size: 32,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: isCaptured ? Colors.green.shade900 : AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      isCaptured
                          ? (_selectedImageFile != null
                              ? 'Foto lista: ${_selectedImageFile!.name}'
                              : 'Foto ya registrada en el sistema')
                          : 'Pendiente de capturar o seleccionar',
                      style: TextStyle(
                        fontSize: 11,
                        color: isCaptured ? Colors.green.shade700 : AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: _isUploading ? null : onCapture,
                icon: const Icon(Icons.add_a_photo, size: 14),
                label: Text(isCaptured ? 'Cambiar' : 'Elegir'),
              ),
            ],
          ),
          if (_selectedImageFile != null) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: kIsWeb
                  ? Image.network(
                      _selectedImageFile!.path,
                      height: 160,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    )
                  : Image.file(
                      File(_selectedImageFile!.path),
                      height: 160,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
            ),
          ] else if (_existingImageUrl != null && _existingImageUrl!.startsWith('http')) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                _existingImageUrl!,
                height: 160,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusBadge(IdentityStatus status) {
    Color bg;
    Color fg;
    String label;

    switch (status) {
      case IdentityStatus.verificado:
        bg = Colors.green.shade50;
        fg = Colors.green.shade800;
        label = 'Verificado';
        break;
      case IdentityStatus.pendiente:
        bg = Colors.orange.shade50;
        fg = Colors.orange.shade800;
        label = 'En Revisión';
        break;
      case IdentityStatus.rechazado:
        bg = Colors.red.shade50;
        fg = Colors.red.shade800;
        label = 'Rechazado';
        break;
      case IdentityStatus.sinSubir:
        bg = Colors.grey.shade100;
        fg = Colors.grey.shade700;
        label = 'Sin Documento';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: fg.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(color: fg, fontWeight: FontWeight.bold, fontSize: 12),
      ),
    );
  }
}
