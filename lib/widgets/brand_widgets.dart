import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../models/notification_model.dart';
import '../providers/notifications_provider.dart';

/// Logotipo oficial estandarizado de FleaMarket Riobamba.
/// Garantiza proporciones, margen de seguridad y contraste uniforme en toda la app.
class BrandLogo extends StatelessWidget {
  static const String officialAssetPath =
      'assets/images/logo_escudo_sin_fondo.png';

  final double size;
  final bool withBackdrop;
  final bool withShadow;
  final EdgeInsetsGeometry padding;

  const BrandLogo({
    super.key,
    required this.size,
    this.withBackdrop = false,
    this.withShadow = false,
    this.padding = const EdgeInsets.all(2),
  });

  /// Variante compacta (36–46 px) para AppBar, encabezados y diálogos.
  const BrandLogo.compact({
    super.key,
    this.size = 40,
    this.withBackdrop = true,
  })  : withShadow = false,
        padding = const EdgeInsets.all(3);

  /// Variante hero (130–172 px) para Splash, Login y pantallas destacadas.
  const BrandLogo.hero({
    super.key,
    this.size = 152,
  })  : withBackdrop = false,
        withShadow = true,
        padding = const EdgeInsets.all(4);

  /// Variante insignia mediana (48–60 px) para tarjetas institucionales.
  const BrandLogo.badge({
    super.key,
    this.size = 52,
  })  : withBackdrop = true,
        withShadow = false,
        padding = const EdgeInsets.all(4);

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    return Container(
      width: size,
      height: size,
      padding: padding,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: withBackdrop
            ? (isDark
                ? Colors.white.withValues(alpha: 0.10)
                : Colors.white.withValues(alpha: 0.16))
            : null,
        boxShadow: withShadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.30),
                  blurRadius: 24,
                  offset: const Offset(0, 9),
                ),
              ]
            : null,
      ),
      child: Image.asset(
        officialAssetPath,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, _, _) => Icon(
          Icons.handyman_rounded,
          color: Colors.white,
          size: size * 0.52,
        ),
      ),
    );
  }
}

/// Cabecera institucional con degradado Petróleo Andino -> Esmeralda Chimborazo
/// e isotipo oficial transparente de FleaMarket Riobamba.
class BrandGradientAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final String? subtitle;
  final List<Widget>? actions;
  final bool showLogo;
  final Widget? leading;

  const BrandGradientAppBar({
    super.key,
    this.title = 'FLEAMARKET RIOBAMBA',
    this.subtitle,
    this.actions,
    this.showLogo = true,
    this.leading,
  });

  @override
  Size get preferredSize => const Size.fromHeight(62);

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();

    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.brandGradientOf(context),
        boxShadow: const [
          BoxShadow(
            color: Color(0x28041218),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 62,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                if (leading != null) ...[
                  leading!,
                  const SizedBox(width: 10),
                ] else if (canPop && !showLogo) ...[
                  IconButton(
                    icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: 0.14),
                    ),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 10),
                ],
                if (showLogo) ...[
                  const BrandLogo.compact(size: 40),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (title == 'FLEAMARKET RIOBAMBA')
                        const RichTextBrandTitle()
                      else
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.2,
                          ),
                        ),
                      if (subtitle != null && subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 1),
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.82),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                ...?actions,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class RichTextBrandTitle extends StatelessWidget {
  final double fontSize;
  const RichTextBrandTitle({super.key, this.fontSize = 15});

  @override
  Widget build(BuildContext context) {
    return RichText(
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.6,
        ),
        children: const [
          TextSpan(
            text: 'FLEAMARKET ',
            style: TextStyle(color: Colors.white),
          ),
          TextSpan(
            text: 'RIOBAMBA',
            style: TextStyle(color: Color(0xFFF7B27A)),
          ),
        ],
      ),
    );
  }
}

/// Silueta vectorial sutil de las cumbres del Chimborazo para cabeceras Hero.
class ChimborazoSilhouettePainter extends CustomPainter {
  final Color color;

  const ChimborazoSilhouettePainter({
    this.color = const Color(0x24FFFFFF),
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final path = Path()
      ..moveTo(0, size.height)
      ..lineTo(size.width * 0.22, size.height * 0.36)
      ..lineTo(size.width * 0.38, size.height * 0.68)
      ..lineTo(size.width * 0.58, size.height * 0.14)
      ..lineTo(size.width * 0.78, size.height * 0.58)
      ..lineTo(size.width, size.height * 0.34)
      ..lineTo(size.width, size.height)
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant ChimborazoSilhouettePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

/// Contenedor responsive multiplataforma que centra el contenido con ancho
/// máximo en Web/Desktop y ocupa el ancho natural en móviles.
class ResponsiveContent extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;
  final AlignmentGeometry alignment;

  const ResponsiveContent({
    super.key,
    required this.child,
    this.maxWidth = 1040,
    this.padding,
    this.alignment = Alignment.topCenter,
  });

  @override
  Widget build(BuildContext context) {
    Widget content = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    );
    if (padding != null) {
      content = Padding(padding: padding!, child: content);
    }
    return Align(
      alignment: alignment,
      child: content,
    );
  }
}

/// Opción de ícono para el selector de oficios del administrador.
class TradeIconOption {
  final IconData icon;
  final String label;

  const TradeIconOption(this.icon, this.label);
}

/// Resuelve iconos vectoriales redondeados Material 3 y colores duotono por oficio.
class CategoryVisualStyle {
  final IconData icon;
  final Color accent;
  final Color softBg;

  const CategoryVisualStyle({
    required this.icon,
    required this.accent,
    required this.softBg,
  });

  /// Color de acento con alto contraste también en modo oscuro Petróleo Nocturno.
  Color adaptiveAccent(BuildContext context) {
    if (!AppColors.isDark(context)) return accent;
    if (accent == AppColors.primaryDark || accent == AppColors.textSecondary) {
      return AppColors.darkPrimary;
    }
    if (accent == AppColors.primary) return AppColors.darkPrimary;
    if (accent == AppColors.secondary) return AppColors.darkSecondary;
    if (accent == AppColors.success) return AppColors.darkSuccess;
    if (accent == AppColors.error) return AppColors.darkError;
    if (accent == const Color(0xFF8C6D46)) return const Color(0xFFD9B27C);
    if (accent == AppColors.info) return const Color(0xFF38BDF8);
    return accent;
  }

  /// Fondo translúcido del badge en modo oscuro para eliminar pasteles claros.
  Color adaptiveSoftBg(BuildContext context) {
    if (!AppColors.isDark(context)) return softBg;
    return adaptiveAccent(context).withValues(alpha: 0.16);
  }

  /// Catálogo amplio de 26 íconos de oficios y servicios para categorías
  /// existentes y futuros trabajos que puedan crearse en FleaMarket Riobamba.
  static const List<TradeIconOption> tradeIconCatalog = [
    TradeIconOption(Icons.bolt_rounded, 'Electricidad'),
    TradeIconOption(Icons.plumbing_rounded, 'Plomería'),
    TradeIconOption(Icons.cleaning_services_rounded, 'Limpieza'),
    TradeIconOption(Icons.format_paint_rounded, 'Pintura'),
    TradeIconOption(Icons.construction_rounded, 'Albañilería'),
    TradeIconOption(Icons.vpn_key_rounded, 'Cerrajería'),
    TradeIconOption(Icons.precision_manufacturing_rounded, 'Soldadura'),
    TradeIconOption(Icons.carpenter_rounded, 'Carpintería'),
    TradeIconOption(Icons.chair_rounded, 'Muebles / Tapicería'),
    TradeIconOption(Icons.yard_rounded, 'Jardinería'),
    TradeIconOption(Icons.car_repair_rounded, 'Mecánica Auto'),
    TradeIconOption(Icons.two_wheeler_rounded, 'Motos / Bicis'),
    TradeIconOption(Icons.ac_unit_rounded, 'Refrigeración / A/C'),
    TradeIconOption(Icons.kitchen_rounded, 'Línea Blanca'),
    TradeIconOption(Icons.laptop_mac_rounded, 'Soporte PC'),
    TradeIconOption(Icons.phone_android_rounded, 'Celulares'),
    TradeIconOption(Icons.videocam_rounded, 'Cámaras / Seguridad'),
    TradeIconOption(Icons.local_shipping_rounded, 'Fletes / Mudanza'),
    TradeIconOption(Icons.window_rounded, 'Vidriería / Aluminio'),
    TradeIconOption(Icons.checkroom_rounded, 'Costura / Sastrería'),
    TradeIconOption(Icons.content_cut_rounded, 'Barbería / Belleza'),
    TradeIconOption(Icons.school_rounded, 'Clases / Tutorías'),
    TradeIconOption(Icons.pets_rounded, 'Mascotas'),
    TradeIconOption(Icons.celebration_rounded, 'Eventos / Foto'),
    TradeIconOption(Icons.medical_services_rounded, 'Salud / Cuidado'),
    TradeIconOption(Icons.handyman_rounded, 'Mantenimiento'),
  ];

  static bool _isDefaultLegacyIcon(IconData icon) {
    return icon == Icons.electric_bolt ||
        icon == Icons.plumbing ||
        icon == Icons.cleaning_services ||
        icon == Icons.format_paint ||
        icon == Icons.lock_open ||
        icon == Icons.lock ||
        icon == Icons.laptop_chromebook ||
        icon == Icons.computer ||
        icon == Icons.local_shipping ||
        icon == Icons.work_outline ||
        icon == Icons.build;
  }

  static CategoryVisualStyle resolve(
    String idOrName, {
    IconData? customIcon,
  }) {
    final key = idOrName.toLowerCase();
    final hasCustomIcon = customIcon != null && !_isDefaultLegacyIcon(customIcon);

    CategoryVisualStyle buildStyle(
      IconData defaultIcon,
      Color accent,
      Color softBg,
    ) {
      return CategoryVisualStyle(
        icon: hasCustomIcon ? customIcon : defaultIcon,
        accent: accent,
        softBg: softBg,
      );
    }

    if (key.contains('elec') || key.contains('ilumin') || key.contains('tablero')) {
      return buildStyle(Icons.bolt_rounded, AppColors.primary, AppColors.primarySoft);
    }
    if (key.contains('plom') || key.contains('tuber') || key.contains('gasfit') || key.contains('calef')) {
      return buildStyle(Icons.plumbing_rounded, AppColors.secondary, AppColors.secondarySoft);
    }
    if (key.contains('limp') || key.contains('aseo') || key.contains('lavand') || key.contains('desinfec')) {
      return buildStyle(Icons.cleaning_services_rounded, AppColors.primary, AppColors.primarySoft);
    }
    if (key.contains('pint') || key.contains('empast')) {
      return buildStyle(Icons.format_paint_rounded, AppColors.textSecondary, const Color(0xFFEDF1F4));
    }
    if (key.contains('alba') || key.contains('construc') || key.contains('obra') || key.contains('remodel')) {
      return buildStyle(Icons.construction_rounded, const Color(0xFF8C6D46), AppColors.sand);
    }
    if (key.contains('cerraj') || key.contains('llave') || key.contains('chapa')) {
      return buildStyle(Icons.vpn_key_rounded, AppColors.secondary, AppColors.secondarySoft);
    }
    if (key.contains('sold') || key.contains('herrer') || key.contains('metal') || key.contains('cerrajer')) {
      return buildStyle(Icons.precision_manufacturing_rounded, AppColors.primaryDark, const Color(0xFFE8EEF2));
    }
    if (key.contains('carpint') || key.contains('mader') || key.contains('ebanist')) {
      return buildStyle(Icons.carpenter_rounded, const Color(0xFF8C6D46), AppColors.sand);
    }
    if (key.contains('muebl') || key.contains('tapic')) {
      return buildStyle(Icons.chair_rounded, AppColors.secondary, AppColors.secondarySoft);
    }
    if (key.contains('jard') || key.contains('poda') || key.contains('cesped') || key.contains('paisaj')) {
      return buildStyle(Icons.yard_rounded, AppColors.success, const Color(0xFFE6F4EE));
    }
    if (key.contains('mecan') || key.contains('auto') || key.contains('vehic') || key.contains('vulcan')) {
      return buildStyle(Icons.car_repair_rounded, AppColors.primaryDark, const Color(0xFFE8EEF2));
    }
    if (key.contains('moto') || key.contains('bici')) {
      return buildStyle(Icons.two_wheeler_rounded, AppColors.secondary, AppColors.secondarySoft);
    }
    if (key.contains('refri') || key.contains('aire') || key.contains('clima') || key.contains('frio')) {
      return buildStyle(Icons.ac_unit_rounded, AppColors.info, const Color(0xFFE6F3FA));
    }
    if (key.contains('electrodom') || key.contains('lavadora') || key.contains('nevera') || key.contains('cocina') || key.contains('blanca')) {
      return buildStyle(Icons.kitchen_rounded, AppColors.primary, AppColors.primarySoft);
    }
    if (key.contains('camar') || key.contains('segurid') || key.contains('alarm') || key.contains('cctv')) {
      return buildStyle(Icons.videocam_rounded, AppColors.primaryDark, const Color(0xFFE8EEF2));
    }
    if (key.contains('celular') || key.contains('movil') || key.contains('telef')) {
      return buildStyle(Icons.phone_android_rounded, AppColors.primaryDark, const Color(0xFFE8EEF2));
    }
    if (key.contains('tecno') || key.contains('soporte') || key.contains('pc') || key.contains('comput') || key.contains('red') || key.contains('wifi')) {
      return buildStyle(Icons.laptop_mac_rounded, AppColors.primaryDark, const Color(0xFFE8EEF2));
    }
    if (key.contains('flet') || key.contains('mudan') || key.contains('transp') || key.contains('envio') || key.contains('mensaj') || key.contains('deliver')) {
      return buildStyle(Icons.local_shipping_rounded, const Color(0xFF8C6D46), AppColors.sand);
    }
    if (key.contains('vidri') || key.contains('alumin') || key.contains('ventan')) {
      return buildStyle(Icons.window_rounded, AppColors.info, const Color(0xFFE6F3FA));
    }
    if (key.contains('costur') || key.contains('sastr') || key.contains('modist') || key.contains('ropa')) {
      return buildStyle(Icons.checkroom_rounded, AppColors.secondary, AppColors.secondarySoft);
    }
    if (key.contains('barber') || key.contains('peluq') || key.contains('bellez') || key.contains('estet') || key.contains('cabell')) {
      return buildStyle(Icons.content_cut_rounded, AppColors.secondary, AppColors.secondarySoft);
    }
    if (key.contains('clase') || key.contains('tutor') || key.contains('profesor') || key.contains('idiom') || key.contains('academ')) {
      return buildStyle(Icons.school_rounded, AppColors.primary, AppColors.primarySoft);
    }
    if (key.contains('mascot') || key.contains('veterin') || key.contains('perro') || key.contains('gato') || key.contains('groom')) {
      return buildStyle(Icons.pets_rounded, AppColors.success, const Color(0xFFE6F4EE));
    }
    if (key.contains('event') || key.contains('foto') || key.contains('video') || key.contains('sonid') || key.contains('cater') || key.contains('fiest')) {
      return buildStyle(Icons.celebration_rounded, AppColors.secondary, AppColors.secondarySoft);
    }
    if (key.contains('salud') || key.contains('enferm') || key.contains('cuidad') || key.contains('fisio') || key.contains('medic')) {
      return buildStyle(Icons.medical_services_rounded, AppColors.error, const Color(0xFFFDECEC));
    }
    if (key.contains('dise') || key.contains('impres') || key.contains('grafic') || key.contains('market')) {
      return buildStyle(Icons.palette_rounded, AppColors.primary, AppColors.primarySoft);
    }

    return buildStyle(Icons.handyman_rounded, AppColors.primary, AppColors.primarySoft);
  }
}


/// Botón circular de campana con contador para cabeceras.
class NotificationBellButton extends StatelessWidget {
  final int unreadCount;
  final VoidCallback onPressed;

  const NotificationBellButton({
    super.key,
    required this.unreadCount,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          onPressed: onPressed,
          tooltip: 'Centro de Notificaciones',
          style: IconButton.styleFrom(
            backgroundColor: Colors.white.withValues(alpha: 0.15),
            minimumSize: const Size(38, 38),
            padding: EdgeInsets.zero,
          ),
          icon: const Icon(
            Icons.notifications_none_rounded,
            color: Colors.white,
            size: 21,
          ),
        ),
        if (unreadCount > 0)
          Positioned(
            right: 2,
            top: 2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
              decoration: BoxDecoration(
                color: AppColors.secondary,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white, width: 1.4),
              ),
              child: Text(
                unreadCount > 9 ? '9+' : '$unreadCount',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// BottomSheet moderno y unificado para notificaciones en todos los roles.
class UnifiedNotificationsSheet {
  static void show(
    BuildContext context,
    String userId, {
    void Function(NotificationModel notification)? onNotificationTap,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return Consumer<NotificationsProvider>(
          builder: (ctx, notifProv, _) {
            final userNotifs = notifProv.getNotificationsForUser(userId);
            return SafeArea(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.72,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.borderOf(ctx),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.notifications_active_rounded,
                                  color: AppColors.primaryOf(ctx), size: 22),
                              const SizedBox(width: 8),
                              Text(
                                'Centro de Notificaciones',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimaryOf(ctx),
                                ),
                              ),
                            ],
                          ),
                          if (userNotifs.isNotEmpty)
                            TextButton(
                              onPressed: () => notifProv.markAllAsRead(userId),
                              child: Text(
                                'Marcar leídas',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryOf(ctx),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (userNotifs.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 32),
                          child: Column(
                            children: [
                              Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: AppColors.primarySoftOf(ctx),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Icon(
                                  Icons.notifications_off_outlined,
                                  color: AppColors.primaryOf(ctx),
                                  size: 28,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'No tienes notificaciones nuevas',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimaryOf(ctx),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Aquí aparecerán avisos de solicitudes, cédulas y códigos QR.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondaryOf(ctx),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        Flexible(
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: userNotifs.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (_, idx) {
                              final n = userNotifs[idx];
                              final type = n.type.toLowerCase();
                              final lowerTitle = n.title.toLowerCase();
                              final isVerification = type == 'verification' ||
                                  lowerTitle.contains('cédula') ||
                                  lowerTitle.contains('identidad');
                              final isChat = type == 'chat' ||
                                  lowerTitle.contains('nuevo mensaje');
                              final isBid = type == 'bid' ||
                                  type == 'job_request' ||
                                  lowerTitle.contains('cotización') ||
                                  lowerTitle.contains('cotizacion');
                              final isDanger = type == 'suspension' ||
                                  type == 'report' ||
                                  lowerTitle.contains('cancel') ||
                                  lowerTitle.contains('rechaz') ||
                                  lowerTitle.contains('no fue elegida');
                              final isOrder = !isVerification &&
                                  !isChat &&
                                  !isBid &&
                                  (type == 'order' ||
                                      type == 'cancellation' ||
                                      lowerTitle.contains('solicitud') ||
                                      lowerTitle.contains('pedido'));
                              final accent = isDanger
                                  ? AppColors.error
                                  : isVerification
                                      ? AppColors.success
                                      : isChat
                                          ? AppColors.primary
                                          : (isBid || isOrder)
                                              ? AppColors.secondary
                                              : AppColors.primaryDark;
                              final iconData = isDanger
                                  ? Icons.gpp_maybe_rounded
                                  : isVerification
                                      ? Icons.verified_user_rounded
                                      : isChat
                                          ? Icons.forum_rounded
                                          : isBid
                                              ? Icons.local_offer_rounded
                                              : isOrder
                                                  ? Icons.assignment_rounded
                                                  : Icons.campaign_rounded;
                              final bg = n.isRead
                                  ? AppColors.elevatedOf(ctx)
                                  : AppColors.primarySoftOf(ctx);

                              return InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () {
                                  notifProv.markAsRead(n.id);
                                  Navigator.pop(sheetCtx);
                                  onNotificationTap?.call(n);
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: bg,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: n.isRead
                                          ? AppColors.borderOf(ctx)
                                          : AppColors.primaryOf(ctx).withValues(alpha: 0.42),
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 36,
                                        height: 36,
                                        decoration: BoxDecoration(
                                          color: accent,
                                          borderRadius: BorderRadius.circular(11),
                                        ),
                                        child: Icon(
                                          iconData,
                                          color: Colors.white,
                                          size: 19,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    n.title,
                                                    style: TextStyle(
                                                      fontSize: 13,
                                                      fontWeight: FontWeight.w800,
                                                      color: AppColors.textPrimaryOf(ctx),
                                                    ),
                                                  ),
                                                ),
                                                Text(
                                                  DateFormat('dd/MM HH:mm').format(n.createdAt),
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    color: AppColors.textMutedOf(ctx),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              n.message,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: AppColors.textSecondaryOf(ctx),
                                                height: 1.3,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (onNotificationTap != null)
                                        Padding(
                                          padding: const EdgeInsets.only(left: 4, top: 8),
                                          child: Icon(
                                            Icons.chevron_right_rounded,
                                            size: 18,
                                            color: AppColors.textMutedOf(ctx),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// Elemento de navegación compartido entre NavigationBar (móvil) y NavigationRail (web/desktop).
class AdaptiveNavItem {
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final int badgeCount;
  final Color badgeColor;

  const AdaptiveNavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    this.badgeCount = 0,
    this.badgeColor = AppColors.secondary,
  });
}

/// Scaffold unificado multiplataforma con barra inferior Material 3 (`NavigationBar`)
/// tanto en móvil como en Web y Escritorio.
class AdaptiveRoleScaffold extends StatelessWidget {
  final PreferredSizeWidget appBar;
  final Widget body;
  final int currentIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<AdaptiveNavItem> items;
  final Widget? floatingActionButton;

  const AdaptiveRoleScaffold({
    super.key,
    required this.appBar,
    required this.body,
    required this.currentIndex,
    required this.onDestinationSelected,
    required this.items,
    this.floatingActionButton,
  });

  Widget _withBadge(Widget icon, AdaptiveNavItem item) {
    if (item.badgeCount <= 0) return icon;
    return Badge(
      label: Text('${item.badgeCount}'),
      backgroundColor: item.badgeColor,
      child: icon,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar,
      body: body,
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: NavigationBar(
        selectedIndex: currentIndex,
        onDestinationSelected: onDestinationSelected,
        destinations: items.map((item) {
          return NavigationDestination(
            icon: _withBadge(Icon(item.icon), item),
            selectedIcon: _withBadge(Icon(item.selectedIcon), item),
            label: item.label,
          );
        }).toList(),
      ),
    );
  }
}
