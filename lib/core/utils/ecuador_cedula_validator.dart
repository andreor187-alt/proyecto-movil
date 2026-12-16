/// Resultado de validar un número de cédula de ciudadanía ecuatoriana.
class CedulaValidationResult {
  final bool isValid;
  final String message;
  final String? provinceName;

  const CedulaValidationResult({
    required this.isValid,
    required this.message,
    this.provinceName,
  });
}

/// Validador oficial de cédula ecuatoriana (algoritmo Módulo 10 del Registro Civil).
class EcuadorCedulaValidator {
  static const Map<int, String> _provinces = {
    1: 'Azuay',
    2: 'Bolívar',
    3: 'Cañar',
    4: 'Carchi',
    5: 'Cotopaxi',
    6: 'Chimborazo',
    7: 'El Oro',
    8: 'Esmeraldas',
    9: 'Guayas',
    10: 'Imbabura',
    11: 'Loja',
    12: 'Los Ríos',
    13: 'Manabí',
    14: 'Morona Santiago',
    15: 'Napo',
    16: 'Pastaza',
    17: 'Pichincha',
    18: 'Tungurahua',
    19: 'Zamora Chinchipe',
    20: 'Galápagos',
    21: 'Sucumbíos',
    22: 'Orellana',
    23: 'Santo Domingo',
    24: 'Santa Elena',
    30: 'Ecuatorianos en el Exterior',
  };

  static CedulaValidationResult validate(String rawInput) {
    final cedula = rawInput.trim();
    if (cedula.isEmpty) {
      return const CedulaValidationResult(
        isValid: false,
        message: 'Ingresa tu número de cédula de 10 dígitos.',
      );
    }

    if (!RegExp(r'^\d{10}$').hasMatch(cedula)) {
      return const CedulaValidationResult(
        isValid: false,
        message: 'La cédula debe tener exactamente 10 dígitos numéricos.',
      );
    }

    final provinceCode = int.parse(cedula.substring(0, 2));
    final provinceName = _provinces[provinceCode];
    if (provinceName == null) {
      return const CedulaValidationResult(
        isValid: false,
        message: 'Código de provincia inválido (debe ser 01–24 o 30).',
      );
    }

    final thirdDigit = int.parse(cedula[2]);
    if (thirdDigit >= 6) {
      return const CedulaValidationResult(
        isValid: false,
        message: 'El tercer dígito no corresponde a una cédula personal.',
      );
    }

    // Algoritmo Módulo 10 oficial
    const coefficients = [2, 1, 2, 1, 2, 1, 2, 1, 2];
    int sum = 0;
    for (int i = 0; i < 9; i++) {
      int product = int.parse(cedula[i]) * coefficients[i];
      if (product >= 10) product -= 9;
      sum += product;
    }

    final expectedVerifier = (10 - (sum % 10)) % 10;
    final actualVerifier = int.parse(cedula[9]);

    if (expectedVerifier != actualVerifier) {
      return const CedulaValidationResult(
        isValid: false,
        message: 'Dígito verificador inválido. Revisa los 10 números de tu cédula.',
      );
    }

    return CedulaValidationResult(
      isValid: true,
      provinceName: provinceName,
      message: 'Cédula ecuatoriana válida ($provinceName)',
    );
  }
}
