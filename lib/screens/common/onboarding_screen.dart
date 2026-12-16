import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../widgets/brand_widgets.dart';

class _OnboardingSlide {
  final String badge;
  final String title;
  final String description;
  final IconData icon;
  final Color accent;
  final Color softBg;
  final List<String> highlights;

  const _OnboardingSlide({
    required this.badge,
    required this.title,
    required this.description,
    required this.icon,
    required this.accent,
    required this.softBg,
    required this.highlights,
  });
}

/// Guía de bienvenida interactiva de 3 pasos para nuevos usuarios de FleaMarket Riobamba.
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onComplete;

  const OnboardingScreen({super.key, required this.onComplete});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  static const List<_OnboardingSlide> _slides = [
    _OnboardingSlide(
      badge: 'PASO 1 DE 3',
      title: 'Encuentra oficios calificados en Riobamba',
      description:
          'Explora electricistas, plomeros, técnicos y más de 25 especialidades cerca de tu sector, filtrando por precio y distancia real.',
      icon: Icons.explore_rounded,
      accent: AppColors.primary,
      softBg: AppColors.primarySoft,
      highlights: [
        'Búsqueda por sector y cercanía GPS',
        'Guarda tus técnicos favoritos',
      ],
    ),
    _OnboardingSlide(
      badge: 'PASO 2 DE 3',
      title: 'Identidad verificada con cédula ecuatoriana',
      description:
          'Los prestadores validan su identidad ante la administración con verificación oficial de cédula y muestran galería de trabajos reales.',
      icon: Icons.verified_user_rounded,
      accent: AppColors.primaryDark,
      softBg: Color(0xFFE6EEF2),
      highlights: [
        'Insignia oficial ✓ C.I. verificada',
        'Chat interno respaldado por orden',
      ],
    ),
    _OnboardingSlide(
      badge: 'PASO 3 DE 3',
      title: 'Conformidad QR y comprobante oficial PDF',
      description:
          'Al finalizar el trabajo, escanea la credencial QR del técnico para confirmar tu satisfacción, calificarlo y descargar tu comprobante PDF.',
      icon: Icons.qr_code_scanner_rounded,
      accent: AppColors.secondary,
      softBg: AppColors.secondarySoft,
      highlights: [
        'Reseñas 100% reales verificadas por QR',
        'Comprobante PDF descargable al instante',
      ],
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _nextPage() {
    if (_currentPage < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    } else {
      widget.onComplete();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isLast = _currentPage == _slides.length - 1;

    return Scaffold(
      body: SafeArea(
        child: ResponsiveContent(
          maxWidth: 520,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
          child: Column(
            children: [
              // Cabecera con escudo y botón Saltar
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const BrandLogo.compact(size: 38, withBackdrop: false),
                      const SizedBox(width: 8),
                      const Text(
                        'FleaMarket Riobamba',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                  TextButton(
                    onPressed: widget.onComplete,
                    child: const Text(
                      'Saltar',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),

              // Carrusel de 3 pantallas
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _slides.length,
                  onPageChanged: (idx) => setState(() => _currentPage = idx),
                  itemBuilder: (context, index) {
                    final slide = _slides[index];
                    return Center(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 126,
                              height: 126,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? slide.accent.withValues(alpha: 0.20)
                                    : slide.softBg,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: slide.accent.withValues(alpha: 0.35),
                                  width: 2,
                                ),
                              ),
                              child: Icon(
                                slide.icon,
                                size: 58,
                                color: isDark ? const Color(0xFFF7B27A) : slide.accent,
                              ),
                            ),
                            const SizedBox(height: 22),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? slide.accent.withValues(alpha: 0.22)
                                    : slide.softBg,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                slide.badge,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.9,
                                  color: isDark ? Colors.white : slide.accent,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              slide.title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              slide.description,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.45,
                                color: isDark
                                    ? const Color(0xFFB5CDD4)
                                    : AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 20),
                            ...slide.highlights.map(
                              (h) => Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF0E2A35)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isDark
                                        ? const Color(0xFF1F4B5C)
                                        : AppColors.border,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.check_circle_rounded,
                                      size: 18,
                                      color: slide.accent,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        h,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 12),

              // Indicadores de página
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_slides.length, (i) {
                  final active = i == _currentPage;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    height: 8,
                    width: active ? 28 : 8,
                    decoration: BoxDecoration(
                      color: active ? AppColors.secondary : AppColors.border,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 18),

              // Botón CTA principal
              SizedBox(
                width: double.infinity,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: AppColors.terracottaGradient,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: ElevatedButton.icon(
                    onPressed: _nextPage,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      minimumSize: const Size.fromHeight(52),
                    ),
                    icon: Icon(
                      isLast
                          ? Icons.rocket_launch_rounded
                          : Icons.arrow_forward_rounded,
                      size: 19,
                      color: Colors.white,
                    ),
                    label: Text(
                      isLast ? 'Comenzar en Riobamba' : 'Siguiente',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
            ],
          ),
        ),
      ),
    );
  }
}
