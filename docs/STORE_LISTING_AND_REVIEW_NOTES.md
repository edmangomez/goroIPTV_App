# Metadata de Tiendas, Privacidad y Notas de Revisión (App Store & Google Play)

Este archivo contiene los textos listos para copiar y pegar en **App Store Connect** y **Google Play Console**, optimizados para evitar rechazos por propiedad intelectual (**Guideline 5.2.2**) o datos de privacidad.

---

## 1. Nombre, Subtítulo y Categorías recomendadas

- **Nombre en App Store / Play Store:** `goroPlayer - Stream Client` o `goroIPTV - Media Player`
  - *Consejo para App Store:* Apple suele revisar con mayor rigor las apps que llevan las siglas `"IPTV"` directamente en el título principal si no representan a un operador con licencia. Si quieres maximizar la probabilidad de aprobación en el primer intento, usa **`goroPlayer - Xtream Media Client`** (o **`goro Media Player`**) y menciona `"Xtream Codes"` en la descripción y palabras clave. En Google Play puedes usar **`goroIPTV - Media Player`**.
- **Subtítulo (App Store, máx. 30 caracteres):**
  - Español: `Reproductor Xtream y Multimedia` (30) / `Cliente de Video Personal` (27)
  - English: `Xtream & Personal Media Client` (30)
- **Categoría recomendada:**
  - App Store: **Utilidades** (*Utilities*) o **Foto y video** (*Photo & Video*).
  - Google Play: **Reproductores y editores de video** (*Video Players & Editors*).

---

## 2. Descripción Corta y Completa (Copia y pega)

### Español
**Descripción corta (Google Play, máx. 80 caracteres):**
`Reproductor multimedia rápido para tus servidores Xtream Codes, sin contenido.` (77)

**Descripción completa (App Store & Google Play):**
```text
goroIPTV es un reproductor multimedia moderno, rápido y privado diseñado para reproducir y organizar tu propio contenido multimedia autorizado mediante credenciales API de Xtream Codes en iPhone, iPad y dispositivos compatibles.

CARACTERÍSTICAS PRINCIPALES:
• Conexión Xtream Codes: Administra múltiples servidores y perfiles locales directamente en tu dispositivo.
• Doble motor de reproducción: Cambia al instante entre el reproductor nativo (AVPlayer con AirPlay y Picture-in-Picture) y VLCKit para máxima compatibilidad con MKV, TS, MP4 y HLS.
• Historial y Reanudación: Continúa viendo tus películas y episodios exactamente donde los dejaste.
• Guía EPG y Categorías: Explora tu catálogo con búsqueda rápida, favoritos, filtros por categoría y cambio ágil de transmisiones.
• Control Parental con PIN: Filtro integrado para ocultar categorías y contenido +18 con PIN opcional de 4 dígitos.
• Bilingüe y Adaptable: Interfaz en Español e Inglés diseñada para pantalla vertical/horizontal en iPhone y menú lateral ocultable en iPad.

AVISO IMPORTANTE:
Esta aplicación es únicamente una herramienta de reproducción. No incluye, ofrece, vende ni aloja canales de televisión, películas, listas de reproducción ni ningún contenido multimedia. El usuario debe proporcionar sus propias fuentes o servidores autorizados.
```

### English
**Short Description (Google Play, max 80 chars):**
`Fast, private media player for your own Xtream Codes servers. No built-in media.` (80)

**Full Description (App Store & Google Play):**
```text
goroIPTV is a fast, private, and modern media player built to organize and play your own authorized media libraries using Xtream Codes API credentials.

KEY FEATURES:
• Multi-Server & Local Profiles: Connect your own Xtream servers and keep separate local profiles on-device.
• Dual Playback Engine: Seamless support for native AVPlayer (with AirPlay & Picture-in-Picture) and VLCKit for MKV, TS, MP4, and HLS playback.
• Resume & History: Pick up movies and episodes right where you left off.
• Fast Search & EPG Guide: Browse categories cleanly, manage favorites, view EPG schedules, and switch live feeds quickly.
• Built-in Parental Control: Hides +18/adult content by default with an optional 4-digit PIN lock.
• Bilingual & Adaptive UI: Full English and Spanish interface optimized for iPhone and collapsible sidebar layout on iPad.

IMPORTANT DISCLAIMER:
This application is strictly a media playback tool. It does not host, include, sell, or provide any TV channels, movies, playlists, or media streams. Users must supply their own authorized content sources.
```

---

## 3. Palabras clave (App Store, máx. 100 caracteres)

- Español: `reproductor,multimedia,xtream,video,hls,mkv,epg,streaming,player,pip`
- English: `media player,xtream,video player,hls,mkv,epg,streaming client,pip`

*(Evita palabras como `TV gratis`, `Netflix`, `HBO`, `ESPN`, `cable gratis` o marcas registradas — provocan rechazo inmediato bajo Guideline 5.2.2).*

---

## 4. Cuestionarios de Privacidad y Seguridad de Datos

### Apple App Store Connect → **App Privacy**
- ¿Recopila datos esta app? → **No, we do not collect data from this app** (*Data Not Collected*).
- ¿Usa rastreo / IDFA? → **No**.

### Google Play Console → **Data Safety (Seguridad de los datos)**
- ¿Tu app recopila o comparte alguno de los tipos de datos de usuario requeridos? → **No**.
- ¿Todos los datos recopilados se cifran en tránsito? → Si en algún momento habilitas almacenamiento local solamente, indica **No data collected / No data shared**. *(Nota: si el usuario ingresa una URL `http://`, la conexión la inicia el usuario hacia su propio servidor local/externo).*

### Clasificación de Edad (*Age Rating*)
- Responder **No** a contenido sexual/violencia propia de la app, indicando que la app no contiene contenido propio (*user-supplied URLs*). Apple suele asignar **12+** o **17+** por acceso irrestricto a red / flujos de usuario; menciona en las notas el **Control Parental con PIN** incluido.

---

## 5. Requisitos de Capturas de Pantalla (Screenshots)

**Regla de oro:** Todas las capturas deben mostrar contenido de prueba **100% libre de derechos** (p. ej. *Big Buck Bunny*, *Sintel*, *Elephant's Dream*, o canales ficticios de prueba), **nunca** logos de televisoras ni carteles de estrenos comerciales si quieres evitar bloqueos en revisión.

- **Apple App Store:**
  - **iPhone 6.9"** (`1320×2868` o `1290×2796` px): mínimo 3, recomendado 5–6 capturas.
  - **iPad 13"** (`2064×2752` o `2048×2732` px): mínimo 3, obligatorio porque la app es universal (`UIDeviceFamily = [1, 2]`).
- **Google Play Store:**
  - **Teléfono (16:9 / 9:16):** mínimo 2–4 capturas (`1080×1920` min).
  - **Tablet 7" y 10":** recomendado 2–4 capturas horizontales (`1920×1080` o `2560×1600`).
  - **Android TV / Google TV:** mínimo 1 captura `1920×1080` + TV Banner `1280×720` PNG.
  - **Gráfico de función (*Feature Graphic*):** obligatorio `1024×500` px PNG/JPEG.

---

## 6. Notas para el Revisor de Apple (*App Review Information → Notes*)

Copia y pega este texto en inglés en **App Store Connect → App Review Information → Notes** (y complétalo con tu servidor demo limpio de pruebas públicas cuando lo configures):

```text
Thank you for reviewing this submission.

1. Neutral Player Disclosure (Guideline 5.2.2):
This application is a general-purpose, neutral media player client for user-configured Xtream Codes endpoints (similar to VLC). It does NOT bundle, host, promote, or provide any TV channels, movies, series, playlists, or copyrighted streams. Upon first launch, users either configure their own authorized local/remote server or skip onboarding into an empty library.

2. Demo Account for Review (Guideline 2.1):
To test the interface, navigation, playback, Picture-in-Picture, EPG layout, and Parental Control without needing your own Xtream server, you may use the following public-domain / open-source demo server containing strictly Creative Commons test clips (Big Buck Bunny, Sintel, Tears of Steel):
- Server URL: [INSERT_YOUR_PUBLIC_DOMAIN_DEMO_XTREAM_OR_TEST_SERVER_URL]
- Username: [DEMO_USER]
- Password: [DEMO_PASSWORD]
(Note: This test server contains ONLY open-source Blender Foundation test videos and synthetic public feeds.)

3. Info.plist Justifications:
- NSAllowsArbitraryLoads = true: Users connect to self-hosted media servers, local NAS boxes, or private LAN endpoints using custom ports and HTTP addresses.
- UIBackgroundModes = audio: Used exclusively for Picture-in-Picture (PiP), Lock Screen Now Playing metadata/controls, and audio continuity during playback.

4. Parental Control:
Includes a built-in "+18 / Adult Content" filter enabled by default in Settings ("Me" / "Yo") with an optional 4-digit PIN lock.
```
