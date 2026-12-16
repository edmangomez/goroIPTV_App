# Arquitectura Android APK / AAB (Móvil, Tablet, Google TV y Fire TV)

Esta guía define el diseño técnico para construir la versión **Android** de **goroIPTV** con paridad completa respecto a la app iOS/iPadOS actual, generando tanto **`.apk`** (para instalación directa y Amazon Fire TV) como **`.aab`** (para Google Play Store y Google TV).

---

## 1. Stack Técnico Recomendado

| Capa | Tecnología recomendada | Equivalente en iOS (`goroIPTV`) |
| :--- | :--- | :--- |
| **Lenguaje** | Kotlin 2.x + Coroutines / Flow | Swift 6 + `async/await` |
| **UI Móvil / Tablet** | Jetpack Compose + Material 3 (`WindowSizeClass`) | SwiftUI (`horizontalSizeClass`) |
| **UI Google TV / Fire TV** | Jetpack Compose for TV (`androidx.tv:tv-material`) con manejo de foco D-Pad | Layout adaptable futuro tvOS |
| **Motor de Video 1 (Nativo/PiP)** | **AndroidX Media3 (`ExoPlayer`)** con HLS, MP4, PiP nativo y `MediaSession` | `AVPlayerEngine` + `NowPlayingController` |
| **Motor de Video 2 (Universal)** | **LibVLC Android (`org.videolan.android:libvlc-all`)** para MKV, TS, AVI, AC3, DTS | `VLCPlayerEngine` (`MobileVLCKit`) |
| **Red / API Xtream** | Ktor Client o OkHttp + `kotlinx.serialization` (decodificadores flexibles `Int`/`String`) | `XtreamAPIClient` + `FlexibleInt` / `FlexibleString` |
| **Persistencia local** | Room (catálogo grande de canales/películas/series + caché rápida) + EncryptedSharedPreferences / DataStore (perfiles, servidores, PIN parental) | `PersistenceStore` (`state.json` + `catalog_<id>.json`) |
| **Caché de imágenes** | **Coil 3** (downsampling automático + memoria/disco sin parpadeos) | `ImageCacheManager` + `ImageIO` |

---

## 2. Paridad de Funcionalidades y Adaptación por Pantalla

1. **Un solo proyecto Gradle con módulos compartidos:**
   - `:core-model` / `:core-network` / `:core-data`: Cliente Xtream (`player_api.php`, `get_live_streams`, `get_vod_streams`, `get_series`, `get_series_info`, `get_vod_info`, `get_short_epg`), filtro `ParentalControlFilter`, deduplicación por ID y orden determinista.
   - `:core-player`: Interfaz común `PlaybackEngine` con implementación **Media3 ExoPlayer** (soporte PiP en Android 8+, MediaSession para controles en pantalla bloqueada/Android TV) y **LibVLC** (respaldo automático o selección manual en Ajustes).
   - `:app-mobile`: Interfaz adaptativa **Teléfono** (barra inferior de 5 pestañas) + **Tablet** (barra lateral ocultable con botón flotante `Menú`).
   - `:app-tv` (o flavor/actividad `LeanbackLauncher`): Interfaz optimizada para **10 pies de distancia** (Google TV y Fire TV) con menú lateral expandible en D-Pad, tarjetas con borde de foco ámbar (`#E8A81A`), cambio de canal con botones **CH+ / CH- / Arriba / Abajo** del control remoto y diálogo de PIN numérico con control remoto.

---

## 3. Requisitos Clave del `AndroidManifest.xml`

```xml
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />
<uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
<uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK" />

<!-- TV opcional para compartir APK/AAB entre teléfono, tablet y TV -->
<uses-feature android:name="android.software.leanback" android:required="false" />
<uses-feature android:name="android.hardware.touchscreen" android:required="false" />
```

- `android:usesCleartextTraffic="true"` (o `network_security_config.xml` permitiendo tráfico HTTP a servidores Xtream configurados por el usuario, equivalente a `NSAllowsArbitraryLoads`).
- `android:supportsPictureInPicture="true"` en la `PlayerActivity` para PiP fluido en Android móvil/tablet.
- `<category android:name="android.intent.category.LEANBACK_LAUNCHER" />` y `android:banner="@drawable/tv_banner"` (`320×180` dp / `1280×720` px) para aparecer en la pantalla de inicio de Google TV y Fire TV.

---

## 4. Cómo generar `.apk` (Directo / Fire TV) y `.aab` (Google Play)

1. **Crear keystore de firma (una sola vez, NUNCA subirlo a GitHub):**
   ```bash
   keytool -genkeypair -v -keystore goro-release.jks -alias goroiptv \
     -keyalg RSA -keysize 2048 -validity 10000
   ```
2. **Compilar APK firmada (para instalar en teléfonos Android y Amazon Fire TV):**
   ```bash
   ./gradlew assembleRelease
   # Salida: app/build/outputs/apk/release/app-release.apk
   ```
3. **Compilar AAB firmado (obligatorio para Google Play Store):**
   ```bash
   ./gradlew bundleRelease
   # Salida: app/build/outputs/bundle/release/app-release.aab
   ```
4. **Verificaciones obligatorias antes de subir:**
   - `targetSdk >= 35` y `minSdk >= 24` (Android 7.0+).
   - Splits / ABIs incluyendo `arm64-v8a` (64 bits obligatorio en Google Play) y `armeabi-v7a` (para Fire TV Stick Lite/HD de 32 bits).
   - Validar alineación de páginas de **16 KB** en los `.so` de `libvlc-all` usando la verificación de `bundletool` / Android Studio APK Analyzer antes de enviar a Play Store.

---

## 5. Preparación para sincronización en la nube a futuro

Cuando decidas conectar todas tus apps (**iPhone, iPad, Apple TV, Google TV y Fire TV**) a una misma cuenta:
- Usa un backend REST neutral (como **Supabase** o un microservicio propio con Auth + PostgreSQL + cifrado para las credenciales Xtream).
- Tanto Swift (`Codable`) como Kotlin (`kotlinx.serialization`) consumirán exactamente el mismo JSON de **perfiles, servidores Xtream, historial de películas/series, favoritos y ajuste de Control Parental**, sin depender de iCloud (que no funciona en Android ni Fire TV).
