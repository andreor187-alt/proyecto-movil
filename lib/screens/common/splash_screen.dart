import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../widgets/brand_widgets.dart';

/// Pantalla de carga animada (Opción 3: Radar Riobamba) 100% nativa en Flutter.
/// Adaptada para Android, Web y Escritorio con ondas concéntricas, pines de oficios,
/// escudo oficial completo y barra de progreso con porcentaje.
class SplashScreen extends StatefulWidget {
  final VoidCallback onFinished;
  final Duration duration;

  const SplashScreen({
    super.key,
    required this.onFinished,
    this.duration = const Duration(milliseconds: 2300),
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _radarController;
  late final AnimationController _progressController;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoOpacity;

  bool _completed = false;

  @override
  void initState() {
    super.initState();

    _radarController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();

    _progressController = AnimationController(
      vsync: this,
      duration: widget.duration,
    );

    _logoScale = Tween<double>(begin: 0.72, end: 1.0).animate(
      CurvedAnimation(
        parent: _progressController,
        curve: const Interval(0.0, 0.38, curve: Curves.easeOutBack),
      ),
    );

    _logoOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _progressController,
        curve: const Interval(0.0, 0.28, curve: Curves.easeOut),
      ),
    );

    _progressController.addStatusListener((status) {
      if (status == AnimationStatus.completed && !_completed && mounted) {
        _completed = true;
        widget.onFinished();
      }
    });

    _progressController.forward();
  }

  @override
  void dispose() {
    _radarController.dispose();
    _progressController.dispose();
    super.dispose();
  }

  String _statusMessage(double progress) {
    if (progress < 0.35) return 'Iniciando FleaMarket...';
    if (progress < 0.70) return 'Verificando sesión segura...';
    if (progress < 0.95) return 'Preparando catálogo de oficios...';
    return '¡Bienvenido!';
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isWide = width >= 640;
    final radarBoxSize = isWide ? 276.0 : 236.0;
    final logoSize = isWide ? 172.0 : 148.0;
    final barWidth = isWide ? 300.0 : 246.0;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.15),
            radius: 1.15,
            colors: [
              Color(0xFF115E63),
              Color(0xFF0A3845),
              Color(0xFF062129),
            ],
            stops: [0.0, 0.56, 1.0],
          ),
        ),
        child: Stack(
          children: [
            // Sutil cuadrícula de fondo
            const Positioned.fill(
              child: CustomPaint(
                painter: _SubtleGridPainter(),
              ),
            ),

            SafeArea(
              child: SizedBox(
                width: double.infinity,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 28,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Cápsula superior institucional
                      FadeTransition(
                        opacity: _logoOpacity,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.34),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: AppColors.primaryLight.withValues(alpha: 0.48),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.circle,
                                size: 8,
                                color: Color(0xFFF7B27A),
                              ),
                              SizedBox(width: 7),
                              Text(
                                'FleaMarket Riobamba • Red de Oficios',
                                style: TextStyle(
                                  color: Color(0xFFE4F3F2),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Centro: Radar concéntrico + 4 pines de oficios + Escudo oficial
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: radarBoxSize,
                            height: radarBoxSize,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                // 3 Ondas de radar concéntricas
                                AnimatedBuilder(
                                  animation: _radarController,
                                  builder: (context, _) {
                                    return Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        _buildRadarRing(
                                          progress: _radarController.value,
                                          maxDiameter: radarBoxSize,
                                          color: AppColors.primaryLight,
                                        ),
                                        _buildRadarRing(
                                          progress: (_radarController.value + 0.33) % 1.0,
                                          maxDiameter: radarBoxSize,
                                          color: const Color(0xFFF7B27A),
                                        ),
                                        _buildRadarRing(
                                          progress: (_radarController.value + 0.66) % 1.0,
                                          maxDiameter: radarBoxSize,
                                          color: Colors.white,
                                        ),
                                      ],
                                    );
                                  },
                                ),

                                // 4 Pines flotantes de oficios
                                Positioned(
                                  top: 10,
                                  left: 16,
                                  child: _buildAnimatedTradePin(
                                    start: 0.16,
                                    end: 0.44,
                                    icon: Icons.bolt_rounded,
                                    bg: AppColors.primary,
                                    borderColor: Colors.white,
                                  ),
                                ),
                                Positioned(
                                  top: 20,
                                  right: 12,
                                  child: _buildAnimatedTradePin(
                                    start: 0.28,
                                    end: 0.56,
                                    icon: Icons.plumbing_rounded,
                                    bg: AppColors.secondary,
                                    borderColor: Colors.white,
                                  ),
                                ),
                                Positioned(
                                  bottom: 18,
                                  left: 20,
                                  child: _buildAnimatedTradePin(
                                    start: 0.40,
                                    end: 0.68,
                                    icon: Icons.laptop_mac_rounded,
                                    bg: AppColors.primaryDark,
                                    borderColor: const Color(0xFFF7B27A),
                                  ),
                                ),
                                Positioned(
                                  bottom: 10,
                                  right: 22,
                                  child: _buildAnimatedTradePin(
                                    start: 0.52,
                                    end: 0.80,
                                    icon: Icons.verified_rounded,
                                    bg: AppColors.success,
                                    borderColor: Colors.white,
                                  ),
                                ),

                                // Escudo oficial estandarizado con entrada elástica
                                FadeTransition(
                                  opacity: _logoOpacity,
                                  child: ScaleTransition(
                                    scale: _logoScale,
                                    child: BrandLogo.hero(size: logoSize),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),

                          // Barra de progreso + porcentaje animado
                          SizedBox(
                            width: barWidth,
                            child: AnimatedBuilder(
                              animation: _progressController,
                              builder: (context, _) {
                                final value = Curves.easeInOutCubic
                                    .transform(_progressController.value);
                                final pct = (value * 100).round();

                                return Column(
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Flexible(
                                          child: Text(
                                            _statusMessage(value),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: Colors.white
                                                  .withValues(alpha: 0.90),
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          '$pct%',
                                          style: const TextStyle(
                                            color: Color(0xFFF7B27A),
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w900,
                                            fontFeatures: [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: Container(
                                        height: 7,
                                        width: double.infinity,
                                        color:
                                            Colors.white.withValues(alpha: 0.16),
                                        alignment: Alignment.centerLeft,
                                        child: FractionallySizedBox(
                                          widthFactor: value.clamp(0.06, 1.0),
                                          child: Container(
                                            decoration: const BoxDecoration(
                                              gradient: LinearGradient(
                                                colors: [
                                                  AppColors.primary,
                                                  Color(0xFFF7B27A),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ],
                      ),

                      // Pie discreto sin referencias al mapa
                      FadeTransition(
                        opacity: _logoOpacity,
                        child: Text(
                          'Cédula Validada  •  Conformidad QR',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.65),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRadarRing({
    required double progress,
    required double maxDiameter,
    required Color color,
  }) {
    final scale = 0.48 + (progress * 0.56);
    final opacity = (1.0 - progress).clamp(0.0, 1.0) * 0.62;
    return Transform.scale(
      scale: scale,
      child: Opacity(
        opacity: opacity,
        child: Container(
          width: maxDiameter,
          height: maxDiameter,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: color,
              width: 2.0,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAnimatedTradePin({
    required double start,
    required double end,
    required IconData icon,
    required Color bg,
    required Color borderColor,
  }) {
    final anim = CurvedAnimation(
      parent: _progressController,
      curve: Interval(start, end, curve: Curves.easeOutBack),
    );
    return ScaleTransition(
      scale: anim,
      child: FadeTransition(
        opacity: CurvedAnimation(
          parent: _progressController,
          curve: Interval(start, (start + 0.14).clamp(0.0, 1.0)),
        ),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: borderColor, width: 2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.28),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Icon(icon, color: Colors.white, size: 18),
        ),
      ),
    );
  }
}

class _SubtleGridPainter extends CustomPainter {
  const _SubtleGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.055)
      ..strokeWidth = 1.0;

    const step = 34.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
