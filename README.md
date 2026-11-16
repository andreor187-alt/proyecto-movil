# FleaMarket Riobamba - Aplicación Móvil
**Carrera:** Tecnologías de la Información  
**Facultad:** Facultad de Informática y Electrónica (FIE)  
**Institución:** Escuela Superior Politécnica de Chimborazo (ESPOCH)  
**Materia:** Computación Móvil / Interoperabilidad de Plataformas  
**Grupo:** 4  
**Integrantes:** Bulla Mateo, Ochoa André, Párraga Johanna, Yucta Adrian  

---

## 📌 Descripción General
**FleaMarket** es una aplicación móvil desarrollada en **Flutter (Dart - Material 3)** enfocada en la búsqueda y publicación de empleos y servicios ocasionales (plomería, electricidad, limpieza, albañilería, cerrajería, soporte técnico, fletes) en la ciudad de **Riobamba, Chimborazo - Ecuador**.

El proyecto resuelve la informalidad y la desconfianza mediante:
1. **Mapa Interactivo Local en Riobamba** con OpenStreetMap (`flutter_map` + `latlong2`).
2. **Contacto Directo Inmediato** hacia WhatsApp con mensaje estructurado y llamadas celulares (`url_launcher`).
3. **Mecanismo de Conformidad por Código QR Único**: El trabajador genera un QR único (`qr_flutter`) y el cliente lo escanea con la cámara (`mobile_scanner`) al finalizar el trabajo.
4. **Sistema de Calificaciones y Reseñas**: Desbloqueado exclusivamente tras validar la conformidad con el código QR.
5. **Verificación de Identidad con Cédula**: Validación administrativa y asignación de insignias de seguridad.
6. **Panel Administrativo Completo**: Verificación de cédulas, moderación de reportes comunitarios, gestión de categorías/subcategorías, registro de auditoría (logs) y exportación de reportes (PDF/CSV).
7. **Arquitectura Modular Desacoplada**: Cumpliendo con el requerimiento del proyecto, la capa de datos actual opera con un repositorio reactivo en memoria (`Provider`), permitiendo conectar Firebase Firestore y Firebase Authentication en la última etapa (Sprint 4) sin tener que reescribir la interfaz.

---

## 📂 Estructura del Proyecto

```text
lib/
├── core/
│   ├── constants/
│   │   ├── app_colors.dart         # Paleta de colores Material 3
│   │   ├── app_constants.dart      # Coordenadas de Riobamba y configuración de mapa
│   │   └── riobamba_locations.dart # Sectores clave (ESPOCH, Centro, UNACH, Bellavista, etc.)
│   ├── theme/
│   │   └── app_theme.dart          # Configuración de tema visual
│   └── utils/
│       └── direct_launcher.dart    # Enlace directo a WhatsApp y llamada telefónica
├── models/
│   ├── user_model.dart             # Modelos de Cliente, Prestador y Administrador
│   ├── category_model.dart         # Categorías y subcategorías ocupacionales
│   ├── service_offer_model.dart    # Ofertas con ubicación GPS y precios referenciales
│   ├── service_order_model.dart    # Órdenes de trabajo y tokens QR únicos
│   ├── review_model.dart           # Reseñas post-validación QR
│   ├── report_model.dart           # Denuncias ciudadanas y moderación
│   ├── audit_log_model.dart        # Trazabilidad inmutable de acciones de administradores
│   └── notification_model.dart     # Notificaciones del sistema
├── providers/
│   ├── auth_provider.dart          # Sesiones, verificación de cédula y cambio rápido de rol
│   ├── categories_provider.dart    # Gestión y estado de categorías de oficios
│   ├── offers_provider.dart        # Filtros por categoría, sector y CRUD de ofertas
│   ├── orders_provider.dart        # Solicitudes, generación de QR y validación óptica
│   ├── admin_provider.dart         # Aprobación de cédulas, reportes, métricas y exportación
│   └── notifications_provider.dart # Alertas push en segundo plano
├── screens/
│   ├── auth/                       # Login y Registro con accesos rápidos de demo
│   ├── common/                     # Selector modal de roles (Cliente, Prestador, Admin)
│   ├── client/                     # Pantallas del rol Cliente (Mapa, filtros, contacto, pedidos)
│   ├── provider/                   # Pantallas del rol Prestador (Publicar, mostrar QR, perfil)
│   ├── admin/                      # Pantallas del rol Admin (Métricas Riobamba, cédulas, auditoría)
│   └── qr/                         # Escáner de código QR con cámara nativa y fallback
├── widgets/                        # Componentes reutilizables (Map, Card, Rating, etc.)
└── main.dart                       # Entrada principal con MultiProvider
```

---

## 🚀 Cómo Ejecutar en Visual Studio Code

### 1. Abrir la carpeta en Visual Studio Code
Abre la carpeta `proyceto movil` en Visual Studio Code (`File -> Open Folder...`).

### 2. Verificar extensiones recomendadas
- **Flutter** (Dart Code)
- **Dart**

### 3. Obtener paquetes (si no se han descargado)
Abre la terminal en Visual Studio Code (`Ctrl + ~`) y ejecuta:
```bash
flutter pub get
```

### 4. Ejecutar la Aplicación
Presiona `F5` en Visual Studio Code o ejecuta en la terminal:
```bash
flutter run
```
Puedes seleccionar tu dispositivo o emulador:
- **Dispositivo Android físico / Emulador Android**
- **Navegador Web (Chrome)**: `flutter run -d chrome`
- **Windows Desktop**: `flutter run -d windows`

---

## 🎭 Roles Preconfigurados para Demostración

Para facilitar la evaluación y defensa de la práctica, puedes alternar entre roles en cualquier momento usando el botón de cambio rápido (icono de intercambio `⇄` en la barra superior) o en la pantalla de inicio de sesión:

1. **Rol Cliente (Johanna Párraga)**:
   - Explora el mapa de Riobamba con OpenStreetMap y marcadores interactivos.
   - Filtra ofertas por categorías y sectores (ESPOCH, Centro, UNACH, San Alfonso, etc.).
   - Contacta al trabajador vía WhatsApp o Llamada telefónica directa.
   - Solicita un trabajo ocasional.
   - Escanea el código QR de conformidad y califica con 1 a 5 estrellas.

2. **Rol Prestador de Servicios (Mateo Yucta - Verificado)**:
   - Publica nuevas ofertas con sector de Riobamba, horario y precio referencial.
   - Consulta solicitudes de clientes y presiona **"Mostrar Código QR para el Cliente"** para renderizar el código QR que certifica el trabajo.
   - Revisa sus calificaciones y comentarios acumulados.
   - Sube fotos de cédula para certificar seguridad.

3. **Rol Administrador (Ing. Carlos Guamán)**:
   - Visualiza métricas de disponibilidad y uso en Riobamba.
   - Revisa la cola de cédulas subidas para **Aprobar o Rechazar**.
   - Gestiona reportes comunitarios y suspende cuentas sospechosas.
   - Añade o modifica categorías y subcategorías de empleo.
   - Revisa el registro de auditoría (logs) y presiona **"Exportar Reporte"** para generar el consolidado oficial en formato descargable (PDF/CSV).
