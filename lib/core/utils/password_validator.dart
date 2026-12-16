import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

class PasswordValidationResult {
  final bool hasMinLength;
  final bool hasUppercase;
  final bool hasLowercase;
  final bool hasDigit;
  final bool hasSpecialChar;
  final bool hasNoSpaces;

  const PasswordValidationResult({
    required this.hasMinLength,
    required this.hasUppercase,
    required this.hasLowercase,
    required this.hasDigit,
    required this.hasSpecialChar,
    required this.hasNoSpaces,
  });

  int get score {
    int s = 0;
    if (hasMinLength) s++;
    if (hasUppercase) s++;
    if (hasLowercase) s++;
    if (hasDigit) s++;
    if (hasSpecialChar) s++;
    return s;
  }

  bool get isValid =>
      hasMinLength &&
      hasUppercase &&
      hasLowercase &&
      hasDigit &&
      hasSpecialChar &&
      hasNoSpaces;

  String get strengthLabel {
    if (score <= 2) return 'Débil';
    if (score <= 4) return 'Media';
    return 'Fuerte y segura';
  }

  String? get errorMessage {
    if (!hasNoSpaces) return 'La contraseña no debe contener espacios.';
    if (!hasMinLength) return 'Debe tener al menos 8 caracteres.';
    if (!hasUppercase) return 'Incluye al menos una letra mayúscula (A-Z).';
    if (!hasLowercase) return 'Incluye al menos una letra minúscula (a-z).';
    if (!hasDigit) return 'Incluye al menos un número (0-9).';
    if (!hasSpecialChar) {
      return 'Incluye al menos un símbolo especial (ej. !@#\$%&*).';
    }
    return null;
  }
}

/// Validador estricto de contraseñas seguras para FleaMarket Riobamba.
/// Impide contraseñas débiles como solo números ("123456").
class PasswordStrengthValidator {
  static final RegExp _upperRegex = RegExp(r'[A-ZÁÉÍÓÚÑ]');
  static final RegExp _lowerRegex = RegExp(r'[a-záéíóúñ]');
  static final RegExp _digitRegex = RegExp(r'[0-9]');
  static final RegExp _specialRegex =
      RegExp(r'''[!@#\$%\^&\*\(\)_\+\-=\[\]\{\};:'",.<>\/\?\\|`~]''');

  static PasswordValidationResult evaluate(String password) {
    return PasswordValidationResult(
      hasMinLength: password.length >= 8,
      hasUppercase: _upperRegex.hasMatch(password),
      hasLowercase: _lowerRegex.hasMatch(password),
      hasDigit: _digitRegex.hasMatch(password),
      hasSpecialChar: _specialRegex.hasMatch(password),
      hasNoSpaces: !password.contains(' '),
    );
  }
}

/// Indicador visual en tiempo real de fortaleza y requisitos de contraseña.
class PasswordStrengthIndicator extends StatelessWidget {
  final String password;

  const PasswordStrengthIndicator({
    super.key,
    required this.password,
  });

  @override
  Widget build(BuildContext context) {
    final res = PasswordStrengthValidator.evaluate(password);
    final progress = password.isEmpty ? 0.0 : (res.score / 5.0);
    final Color barColor = res.score <= 2
        ? AppColors.error
        : (res.score <= 4 ? AppColors.secondary : AppColors.success);

    Widget rulePill(bool ok, String label) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: ok
              ? AppColors.success.withValues(alpha: 0.13)
              : AppColors.elevatedOf(context),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: ok
                ? AppColors.success.withValues(alpha: 0.4)
                : AppColors.borderOf(context),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              ok ? Icons.check_circle_rounded : Icons.circle_outlined,
              size: 12.5,
              color: ok
                  ? AppColors.successOf(context)
                  : AppColors.textMutedOf(context),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: ok
                    ? AppColors.successOf(context)
                    : AppColors.textSecondaryOf(context),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: AppColors.sandOf(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderOf(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Seguridad de contraseña',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondaryOf(context),
                ),
              ),
              Text(
                password.isEmpty ? 'Requerida' : res.strengthLabel,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: password.isEmpty
                      ? AppColors.textMutedOf(context)
                      : barColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: AppColors.borderOf(context),
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              rulePill(res.hasMinLength, '8+ caracteres'),
              rulePill(res.hasUppercase, 'Mayúscula'),
              rulePill(res.hasLowercase, 'Minúscula'),
              rulePill(res.hasDigit, 'Número'),
              rulePill(res.hasSpecialChar, 'Símbolo (!@#)'),
            ],
          ),
        ],
      ),
    );
  }
}
