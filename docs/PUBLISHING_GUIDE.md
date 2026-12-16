# Guía Completa de Publicación: App Store, Google Play y Fire TV

Este documento detalla todo lo necesario a nivel **técnico, legal, de cuentas y de proceso** para que **goroIPTV** sea aprobada y publicada en **Apple App Store (iPhone/iPad/Apple TV)**, **Google Play Store (Android / Google TV)** y **Amazon Appstore (Fire TV)**.

---

## 1. Requisitos previos en el código iOS / iPadOS (antes de enviar a App Store)

Actualmente `goroIPTV` compila e instala en desarrollo vía `xtool` con certificado gratuito (*Free Provisioning*). Para pasar la revisión oficial de Apple y poder subir el `.ipa` a App Store Connect, faltan estos elementos obligatorios en el código/paquete:

1. **Ícono de la app (`AppIcon`) y `LaunchScreen`**
   - Ícono `1024×1024 px` en formato PNG sin canal alfa (sin transparencia), más los tamaños generados en `Assets.xcassets/AppIcon.appiconset`.
   - Pantalla de carga (`UILaunchScreen` en `Info.plist` o `LaunchScreen.storyboard`), obligatoria para que iOS/iPadOS muestre la app en resolución nativa completa en todos los tamaños de pantalla de iPhone y iPad.
2. **Archivo `PrivacyInfo.xcprivacy` (Apple Privacy Manifest)**
   - Obligatorio desde 2024 para apps que acceden a APIs de razón requerida (por ejemplo `NSPrivacyAccessedAPICategoryUserDefaults` o timestamps de archivos) y cuando se enlaza un SDK binario de terceros como `MobileVLCKit`.
   - Debe declarar `NSPrivacyTracking = false`, `NSPrivacyCollectedDataTypes = []` y las categorías de APIs usadas.
3. **`ITSAppUsesNonExemptEncryption = false` en `Info.plist`**
   - Evita tener que completar manualmente el cuestionario de cumplimiento de exportación criptográfica en cada compilación subida a TestFlight / App Store Connect (si solo usas HTTPS estándar de iOS y hashing SHA-256 para caché de imágenes en `ImageCache.swift`).
4. **Aviso legal visible dentro de la app + enlaces clicables**
   - En `OnboardingView` y `SettingsView`, mostrar un aviso explícito: *"goroIPTV es un reproductor multimedia neutral. No incluye ni provee canales, películas, series ni listas. El usuario debe conectar su propio contenido autorizado."*
   - En `SettingsView`, agregar botones que abran las URLs públicas HTTPS de **Política de Privacidad** y **Términos y Descargo Legal**.
5. **Cuenta Demo Segura y Capturas Limpias (CRÍTICO)**
   - **Nunca** uses tu servidor Xtream personal ni canales de TV comercial/deportes/películas con derechos de autor en capturas de pantalla ni en credenciales de revisión.
   - Usa únicamente streams de dominio público / código abierto (por ejemplo películas abiertas de Blender Foundation como *Big Buck Bunny*, *Sintel*, *Tears of Steel* en MP4/HLS, o canales públicos de prueba sin derechos restringidos).

---

## 2. Publicación en Apple App Store (iPhone, iPad y Apple TV)

### Cuenta y firma
- **Membresía requerida:** **Apple Developer Program** (**\$99 USD/año**). La cuenta gratuita (*Free Provisioning*) no permite subir a App Store Connect, ni usar TestFlight, iCloud/CloudKit o Push Notifications.
- **Compilación de distribución:** Apple exige que el archivo `.ipa` sea compilado y firmado con un certificado **Apple Distribution** y perfil de **App Store** usando Xcode / `xcodebuild` (desde un Mac o mediante **GitHub Actions** con runner `macos-15` y llave de API de App Store Connect para compilar y subir automáticamente sin necesitar Mac físico).

### Reglas clave de Apple para reproductores IPTV
1. **Directriz 5.2.2 (Propiedad Intelectual / Servicios de Terceros) — Principal causa de rechazo:**
   - Apple revisa los reproductores Xtream/IPTV con lupa. La app debe presentarse como un **reproductor multimedia genérico / cliente de red** (similar a VLC), sin listas precargadas, sin recomendaciones de proveedores y sin marcas comerciales o logos de televisoras en las capturas.
   - Usa los textos seguros incluidos en [STORE_LISTING_AND_REVIEW_NOTES.md](STORE_LISTING_AND_REVIEW_NOTES.md).
2. **Directriz 2.1 (Integridad / Cuenta Demo):**
   - Si tu app exige credenciales Xtream para mostrar contenido, el revisor humano pedirá una cuenta de prueba funcional en *App Review Information*. Proporciona un servidor/lista de prueba pública 100% legal (streams abiertos/propios), **nunca** un servidor comercial.
3. **Justificación de permisos en `Info.plist` (en *Review Notes*):**
   - `NSAllowsArbitraryLoads = true`: necesario porque los servidores multimedia privados y NAS/Xtream configurados por el usuario suelen usar direcciones IP locales o puertos HTTP personalizados (`:8080`, `:2095`).
   - `UIBackgroundModes = ["audio"]`: necesario para Picture-in-Picture (PiP), controles en pantalla bloqueada (`MPNowPlayingInfoCenter`) y reproducción continua de audio.
4. **Control Parental integrado:**
   - Menciona en las notas de revisión que la app incluye filtro de contenido adulto +18 activo por defecto con bloqueo opcional por PIN de 4 dígitos (muy valorado positivamente en revisión).

### Pasos en App Store Connect
1. Activar Apple Developer Program (\$99/año) y crear el App ID `com.edman.goroIPTV`.
2. Crear la app en **App Store Connect** (Idiomas: Español + English).
3. Configurar **App Privacy** como *Data Not Collected* (si la app sigue siendo local) y completar **Age Rating**.
4. Subir metadata, capturas limpias y URLs HTTPS de Privacidad y Soporte (ver sección 5).
5. Subir build `.ipa` a **TestFlight**, probar en iPhone e iPad, adjuntar las *Review Notes* y enviar a revisión (*Submit for Review*).

---

## 3. Publicación en Google Play Store (Android, Tablet y Google TV)

### Cuenta y política obligatoria "12 × 14" (Cuentas Personales)
- **Cuenta requerida:** **Google Play Console** (**\$25 USD pago único**).
- **Verificación de identidad:** Documento oficial de identidad + número D-U-N-S (si es cuenta de organización) o verificación personal.
- **Regla de Prueba Cerrada (12 testers × 14 días) para cuentas personales creadas después del 13 nov 2023:**
  - Antes de poder habilitar **Producción**, Google exige realizar una **Prueba Cerrada** con un mínimo de **12 testers reales** registrados y activos durante **14 días consecutivos sin interrupción**.
  - Recomendación práctica: consigue **15 a 20 testers con dispositivos Android reales** (no emuladores) para tener margen si alguno desinstala la app antes del día 14.
  - Al terminar los 14 días, debes responder el cuestionario de acceso a producción explicando qué probaste y qué mejoras aplicaste.

### Requisitos técnicos de Android / Google TV
- **Formato de subida a Play Store:** **Android App Bundle (`.aab`)** firmado con llave de subida (*Play App Signing*). (El `.apk` sirve para pruebas directas y Amazon Fire TV, pero Play Store exige `.aab`).
- **SDK objetivo (`targetSdk`):** Debe cumplir el nivel mínimo vigente exigido por Google Play (API 35 / Android 15+ en 2025–2026).
- **Arquitecturas y memoria:** Binarios nativos de **64 bits (`arm64-v8a`)** obligatorios y compatibilidad con **páginas de memoria de 16 KB** (*16 KB page size alignment* en Android 15+), punto importante al empaquetar `libvlc-all`.
- **Google TV / Android TV:** Requiere banner de TV (`320×180` / `1280×720`), soporte completo de control remoto (D-Pad / foco), declaración `android.software.leanback` (`required="false"` si compartes paquete con móvil), `uses-feature android.hardware.touchscreen` con `required="false"`, y capturas específicas de TV (16:9).
- **Política de Propiedad Intelectual y Data Safety:** Mismas reglas de reproductor neutral sin contenido precargado y formulario **Data Safety** declarando que no se recopilan ni comparten datos del usuario.

---

## 4. Publicación en Amazon Appstore (Fire TV / Fire TV Stick)

- **Cuenta:** Gratuita en **Amazon Developer Console**.
- **Sin regla de 12 testers:** Permite publicar directamente enviando el archivo **`.apk`** (o `.aab`) firmado sin periodo previo de 14 días.
- **Requisitos Fire TV:**
  - Navegación 100% utilizable con mando D-Pad (sin depender de toques en pantalla).
  - Manejo correcto del botón **Atrás**, **Play/Pause**, **Rewind/Fast-Forward** del control de Fire TV.
  - Íconos y fondos de Fire TV + texto claro de reproductor neutral.
- Consulta [ANDROID_APK_ARCHITECTURE.md](ANDROID_APK_ARCHITECTURE.md) para la arquitectura unificada que genera tanto `.apk` (Android / Fire TV) como `.aab` (Google Play / Google TV).

---

## 5. Cómo publicar gratis tu Política de Privacidad y Términos en HTTPS (GitHub Pages)

Tanto Apple como Google Play exigen una **URL pública HTTPS** para la Política de Privacidad (y Apple suele pedir URL de Soporte / Términos). Puedes alojar los archivos de este mismo repositorio gratis:

1. Entra a tu repositorio `https://github.com/edmangomez/goroIPTV_App` → **Settings** → **Pages**.
2. En **Source**, elige **Deploy from a branch**, rama **`main`** y carpeta **`/docs`** (o mueve una versión HTML/Markdown a `/docs` con un `index.md`), y guarda.
3. GitHub Pages generará URLs HTTPS públicas como:
   - `https://edmangomez.github.io/goroIPTV_App/PRIVACY_POLICY`
   - `https://edmangomez.github.io/goroIPTV_App/TERMS_AND_DISCLAIMER`
4. Antes de activar Pages, reemplaza `[TU_CORREO_DE_SOPORTE@ejemplo.com]` y `[FECHA]` en [PRIVACY_POLICY.md](PRIVACY_POLICY.md) y [TERMS_AND_DISCLAIMER.md](TERMS_AND_DISCLAIMER.md) por tu correo real de soporte.
