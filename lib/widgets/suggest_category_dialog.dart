import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../providers/categories_provider.dart';
import '../providers/notifications_provider.dart';
import '../services/content_moderation_service.dart';

/// Diálogo reutilizable para que un prestador sugiera la creación de un nuevo
/// oficio/categoría que el administrador revisará y podrá aprobar con un clic.
Future<void> showSuggestCategoryDialog(BuildContext context) async {
  final formKey = GlobalKey<FormState>();
  final nameCtrl = TextEditingController();
  final descCtrl = TextEditingController();
  final tasksCtrl = TextEditingController();
  String? inlineError;

  await showDialog<void>(
    context: context,
    builder: (dialogCtx) {
      return StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.primarySoftOf(ctx),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.lightbulb_outline_rounded,
                    color: AppColors.primaryOf(ctx),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Sugerir Nuevo Oficio',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '¿Tu especialidad todavía no está en el catálogo? Envía una sugerencia para que el administrador la revise y habilite el nuevo oficio.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondaryOf(ctx),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: nameCtrl,
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (_) {
                        if (inlineError != null) {
                          setDialogState(() => inlineError = null);
                        }
                      },
                      decoration: const InputDecoration(
                        labelText: 'Nombre del oficio *',
                        hintText: 'Ej. Jardinería y Paisajismo',
                        prefixIcon: Icon(Icons.work_outline_rounded, size: 19),
                      ),
                      validator: (v) {
                        final catProv = Provider.of<CategoriesProvider>(
                          context,
                          listen: false,
                        );
                        return catProv.validateSuggestionName(v ?? '');
                      },
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: descCtrl,
                      maxLines: 2,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Descripción breve *',
                        hintText:
                            'Explica qué servicios abarca este nuevo oficio.',
                        prefixIcon: Icon(Icons.description_outlined, size: 19),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().length < 8) {
                          return 'Agrega una descripción breve (mín. 8 caracteres).';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: tasksCtrl,
                      maxLines: 2,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Tareas de ejemplo (separadas por coma) *',
                        hintText: 'Ej. Poda de césped, Diseño de jardines, Riego',
                        prefixIcon: Icon(Icons.checklist_rounded, size: 19),
                      ),
                      validator: (v) {
                        final items = (v ?? '')
                            .split(',')
                            .map((e) => e.trim())
                            .where((e) => e.isNotEmpty)
                            .toList();
                        if (items.isEmpty) {
                          return 'Ingresa al menos una tarea de ejemplo.';
                        }
                        return null;
                      },
                    ),
                    if (inlineError != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.errorSoftOf(ctx),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          inlineError!,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.errorOf(ctx),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('Cancelar'),
              ),
              ElevatedButton.icon(
                onPressed: () {
                  if (!formKey.currentState!.validate()) return;

                  final name = nameCtrl.text.trim();
                  final desc = descCtrl.text.trim();
                  final tasks = tasksCtrl.text
                      .split(',')
                      .map((e) => e.trim())
                      .where((e) => e.isNotEmpty)
                      .toList();

                  // Moderación de texto para evitar sugerencias ofensivas o prohibidas
                  final mod = ContentModerationService().evaluateLocally(
                    title: name,
                    description: '$desc ${tasks.join(", ")}',
                  );
                  if (!mod.approved) {
                    setDialogState(() {
                      inlineError = mod.reason.isNotEmpty
                          ? mod.reason
                          : 'La sugerencia contiene términos no permitidos.';
                    });
                    return;
                  }

                  final auth = Provider.of<AuthProvider>(context, listen: false);
                  final catProv =
                      Provider.of<CategoriesProvider>(context, listen: false);
                  final notifProv =
                      Provider.of<NotificationsProvider>(context, listen: false);
                  final user = auth.currentUser;
                  if (user == null) return;

                  final created = catProv.submitSuggestion(
                    name: name,
                    description: desc,
                    sampleTasks: tasks,
                    providerId: user.id,
                    providerName: user.name,
                    providerEmail: user.email,
                  );

                  if (created == null) {
                    setDialogState(() {
                      inlineError = catProv.validateSuggestionName(name) ??
                          'No se pudo enviar la sugerencia.';
                    });
                    return;
                  }

                  // Notificar a todos los administradores registrados
                  final admins = auth.allUsers
                      .where((u) => u.role == UserRole.admin)
                      .toList();
                  if (admins.isNotEmpty) {
                    for (final adminUser in admins) {
                      notifProv.addNotification(
                        targetUserId: adminUser.id,
                        title: 'Nueva sugerencia de oficio',
                        message:
                            '${user.name} sugirió crear el oficio "$name". Revísalo en la pestaña Oficios.',
                        type: 'category_suggestion',
                        relatedId: created.id,
                      );
                    }
                  } else {
                    notifProv.addNotification(
                      targetUserId: 'admin',
                      title: 'Nueva sugerencia de oficio',
                      message:
                          '${user.name} sugirió crear el oficio "$name". Revísalo en la pestaña Oficios.',
                      type: 'category_suggestion',
                      relatedId: created.id,
                    );
                  }

                  Navigator.pop(dialogCtx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Sugerencia "$name" enviada al administrador para revisión.',
                      ),
                      backgroundColor: AppColors.success,
                    ),
                  );
                },
                icon: const Icon(Icons.send_rounded, size: 16),
                label: const Text('Enviar Sugerencia'),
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
}
