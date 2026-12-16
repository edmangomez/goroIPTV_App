import Foundation

enum AppLanguage: String, Codable, CaseIterable, Sendable {
    case es
    case en

    var displayName: String {
        switch self {
        case .es: "Español"
        case .en: "English"
        }
    }
}

enum L10nKey: Sendable {
    // Tabs
    case tabHome, tabMovies, tabSeries, tabLiveTV, tabMe, menuButton

    // Onboarding
    case welcomeSubtitle
    case createLocalProfile
    case profileName
    case profileNamePlaceholder
    case avatarColor
    case continueAction
    case connectXtreamTitle
    case connectXtreamSubtitle
    case serverName
    case serverNamePlaceholder
    case serverURL
    case serverURLPlaceholder
    case username
    case usernamePlaceholder
    case password
    case passwordPlaceholder
    case testAndConnect
    case skipForNow
    case localOnlyNote
    case connecting

    // Home
    case continueWatching
    case favouriteChannels
    case recentChannels
    case recentlyAddedMovies
    case recentlyAddedSeries
    case noServerTitle
    case noServerMessage
    case addXtreamServer
    case syncCatalog
    case syncing

    // Movies & Series
    case searchMovies
    case searchSeries
    case allMovies
    case allSeries
    case recentlyWatched
    case favourites
    case filterCategories
    case sortNewest
    case sortRating
    case sortAZ
    case play
    case resume
    case favourite
    case favourited
    case markWatched
    case watched
    case versions
    case synopsis
    case cast
    case director
    case genre
    case releaseDate
    case duration
    case seasons
    case seasonLabel
    case episodeLabel
    case noResults
    case noSynopsis

    // Live TV & EPG
    case searchChannels
    case allChannels
    case catchUpOnly
    case checkStreams
    case checkingStreams
    case hideBroken
    case showBroken
    case epgTitle
    case noEPGAvailable
    case liveBadge
    case addToFavourites
    case removeFromFavourites
    case hideChannel
    case viewEPG
    case gridView
    case listView

    // Global Search
    case globalSearchTitle
    case searchAllPlaceholder
    case allFilter
    case liveFilter
    case moviesFilter
    case seriesFilter

    // Player
    case audioTrack
    case subtitles
    case autoOption
    case offOption
    case lockControls
    case unlockControls
    case playbackSpeed
    case fitMode
    case fillMode
    case pipButton
    case pipUnavailableHint
    case previousChannel
    case nextChannel
    case channelsInCategory
    case retry
    case close
    case playbackErrorTitle
    case unsupportedFormatHint
    case playerEngine
    case playerEngineDesc
    case playerEngineAuto
    case playerEngineVLC
    case playerEngineAVPlayer
    case playerEngineAutoFull
    case playerEngineVLCFull
    case playerEngineAVPlayerFull
    case watchHistoryLog
    case viewAll
    case emptyWatchHistory
    case movieBadge
    case seriesBadge
    case clearLog
    case noTracksAvailable
    case switchToVLC
    case switchToAVPlayer
    case diagnosticsTitle
    case diagnosticsPublicTests
    case diagnosticsPublicDesc
    case diagnosticsServerTest
    case diagnosticsServerDesc
    case runServerTest

    // Me / Settings
    case meTitle
    case settingsTitle
    case configureExperience
    case profilesSection
    case newProfile
    case activeBadge
    case fullUnlockedTitle
    case fullUnlockedSubtitle
    case languageSection
    case sourcesSection
    case serversAndPlaylists
    case manageServersSubtitle
    case xtreamLoginSection
    case serverAddressAndLogin
    case statusActive
    case statusInactive
    case expiresLabel
    case connectionsLabel
    case disconnectServer
    case switchServer
    case addServer
    case editServer
    case testConnection
    case saveServer
    case deleteServer
    case playerSection
    case skipDuration
    case hardwareAcceleration
    case hardwareAccelerationDesc
    case showClock
    case showClockDesc
    case timeFormat
    case timeAuto
    case time12h
    case time24h
    case subtitlesSection
    case preferredLanguage
    case preferredLanguageDesc
    case parentalControlSection
    case blockAdultContent
    case blockAdultContentDesc
    case hiddenAdultCountLabel
    case parentalPinSet
    case parentalPinChange
    case parentalPinActive
    case parentalPinOptional
    case enterParentalPin
    case createParentalPin
    case removeParentalPin
    case wrongPinError
    case categoriesSection
    case manageLiveCategories
    case manageMovieCategories
    case manageSeriesCategories
    case hiddenChannels
    case restoreHiddenChannels
    case hiddenCategoriesSubtitle
    case showAll
    case hideAll
    case invertSelection
    case epgSection
    case updateInterval
    case everyHours
    case privacySection
    case showRecentChannels
    case showRecentChannelsDesc
    case clearMovieHistory
    case clearSeriesHistory
    case clearRecentChannels
    case clearAllHistory
    case confirmClearTitle
    case cancel
    case confirm
    case done
    case delete
    case errorTitle
    case invalidURL
    case missingFields
    case authFailed
}

enum L10n {
    static func string(_ key: L10nKey, lang: AppLanguage) -> String {
        switch lang {
        case .es: spanish(key)
        case .en: english(key)
        }
    }

    private static func spanish(_ key: L10nKey) -> String {
        switch key {
        case .tabHome: "Inicio"
        case .tabMovies: "Películas"
        case .tabSeries: "Series"
        case .tabLiveTV: "TV en Vivo"
        case .tabMe: "Yo"
        case .menuButton: "Menú"
        case .welcomeSubtitle: "Tu reproductor IPTV privado para iPhone y iPad"
        case .createLocalProfile: "Crea tu perfil local"
        case .profileName: "NOMBRE DEL PERFIL"
        case .profileNamePlaceholder: "Ej. Principal"
        case .avatarColor: "COLOR DE AVATAR"
        case .continueAction: "Continuar"
        case .connectXtreamTitle: "Conectar Xtream Codes"
        case .connectXtreamSubtitle: "Agrega tu servidor IPTV para cargar canales, películas y series."
        case .serverName: "NOMBRE DEL SERVIDOR"
        case .serverNamePlaceholder: "Mi Servidor IPTV"
        case .serverURL: "DIRECCIÓN DEL SERVIDOR"
        case .serverURLPlaceholder: "http://servidor.com:8080"
        case .username: "USUARIO"
        case .usernamePlaceholder: "Tu usuario"
        case .password: "CONTRASEÑA"
        case .passwordPlaceholder: "Tu contraseña"
        case .testAndConnect: "Probar y Conectar"
        case .skipForNow: "Configurar después"
        case .localOnlyNote: "Todo se guarda localmente en tu dispositivo. Sin cuentas en la nube ni funciones bloqueadas."
        case .connecting: "Conectando..."
        case .continueWatching: "Seguir viendo"
        case .favouriteChannels: "Canales favoritos"
        case .recentChannels: "Canales recientes"
        case .recentlyAddedMovies: "Películas recientes"
        case .recentlyAddedSeries: "Series recientes"
        case .noServerTitle: "Sin servidor Xtream"
        case .noServerMessage: "Agrega un servidor Xtream Codes para explorar canales en vivo, películas y series."
        case .addXtreamServer: "Agregar servidor Xtream"
        case .syncCatalog: "Sincronizar catálogo"
        case .syncing: "Sincronizando..."
        case .searchMovies: "Buscar películas..."
        case .searchSeries: "Buscar series..."
        case .allMovies: "Todas las películas"
        case .allSeries: "Todas las series"
        case .recentlyWatched: "Visto recientemente"
        case .favourites: "Favoritos"
        case .filterCategories: "Filtrar categorías..."
        case .sortNewest: "Recientes"
        case .sortRating: "Calificación"
        case .sortAZ: "A–Z"
        case .play: "Reproducir"
        case .resume: "Reanudar"
        case .favourite: "Favorito"
        case .favourited: "En favoritos"
        case .markWatched: "Marcar visto"
        case .watched: "Visto"
        case .versions: "Versiones"
        case .synopsis: "Sinopsis"
        case .cast: "Reparto"
        case .director: "Director"
        case .genre: "Género"
        case .releaseDate: "Estreno"
        case .duration: "Duración"
        case .seasons: "Temporadas"
        case .seasonLabel: "Temporada"
        case .episodeLabel: "Episodio"
        case .noResults: "Sin resultados"
        case .noSynopsis: "Sin sinopsis disponible."
        case .searchChannels: "Buscar canales..."
        case .allChannels: "Todos los canales"
        case .catchUpOnly: "Solo con Catch-up"
        case .checkStreams: "Verificar streams"
        case .checkingStreams: "Verificando..."
        case .hideBroken: "Ocultar caídos"
        case .showBroken: "Mostrar todos"
        case .epgTitle: "Guía EPG"
        case .noEPGAvailable: "No hay programación disponible para este canal."
        case .liveBadge: "EN VIVO"
        case .addToFavourites: "Agregar a favoritos"
        case .removeFromFavourites: "Quitar de favoritos"
        case .hideChannel: "Ocultar canal"
        case .viewEPG: "Ver guía EPG"
        case .gridView: "Cuadrícula"
        case .listView: "Lista"
        case .globalSearchTitle: "Buscar"
        case .searchAllPlaceholder: "Buscar canales, películas o series..."
        case .allFilter: "Todo"
        case .liveFilter: "En Vivo"
        case .moviesFilter: "Películas"
        case .seriesFilter: "Series"
        case .audioTrack: "Pista de audio"
        case .subtitles: "Subtítulos"
        case .autoOption: "Automático"
        case .offOption: "Desactivados"
        case .lockControls: "Bloquear controles"
        case .unlockControls: "Desbloquear"
        case .playbackSpeed: "Velocidad"
        case .fitMode: "Ajustar"
        case .fillMode: "Rellenar"
        case .pipButton: "PiP"
        case .pipUnavailableHint: "PiP no disponible en VLC para MKV/AVI (iOS solo permite PiP en MP4/HLS con AVPlayer)"
        case .previousChannel: "Canal anterior"
        case .nextChannel: "Canal siguiente"
        case .channelsInCategory: "Canales"
        case .retry: "Reintentar"
        case .close: "Cerrar"
        case .playbackErrorTitle: "No se pudo reproducir"
        case .unsupportedFormatHint: "El stream no responde o usa un códec/contenedor incompatible o protegido."
        case .playerEngine: "Motor de video"
        case .playerEngineDesc: "VLC en películas/series • AV en TV"
        case .playerEngineAuto: "Automático"
        case .playerEngineVLC: "VLCKit"
        case .playerEngineAVPlayer: "AVPlayer"
        case .playerEngineAutoFull: "Automático (VLC + AVPlayer)"
        case .playerEngineVLCFull: "VLCKit (MKV/TS/MP4)"
        case .playerEngineAVPlayerFull: "AVPlayer nativo"
        case .watchHistoryLog: "Historial de actividad"
        case .viewAll: "Ver todo"
        case .emptyWatchHistory: "Aún no has reproducido películas o series."
        case .movieBadge: "PELÍCULA"
        case .seriesBadge: "SERIE"
        case .clearLog: "Limpiar log"
        case .noTracksAvailable: "No hay pistas disponibles en este stream."
        case .switchToVLC: "Probar con VLC"
        case .switchToAVPlayer: "Probar con AVPlayer"
        case .diagnosticsTitle: "Diagnóstico y Pruebas"
        case .diagnosticsPublicTests: "Streams de prueba (VLC / AVPlayer)"
        case .diagnosticsPublicDesc: "Comprueba que los motores de video funcionan con enlaces públicos HLS, MP4 y MKV."
        case .diagnosticsServerTest: "Autotest del servidor Xtream"
        case .diagnosticsServerDesc: "Verifica límites de conexión, redirecciones y respuesta HTTP de Live, Películas y Series."
        case .runServerTest: "Ejecutar prueba del servidor"
        case .meTitle: "Yo"
        case .settingsTitle: "Ajustes"
        case .configureExperience: "Configura tu experiencia de reproducción."
        case .profilesSection: "Perfiles"
        case .newProfile: "Nuevo perfil"
        case .activeBadge: "ACTIVO"
        case .fullUnlockedTitle: "Edición Completa Local"
        case .fullUnlockedSubtitle: "Todos los perfiles, servidores Xtream, historial y categorías desbloqueados."
        case .languageSection: "IDIOMA"
        case .sourcesSection: "FUENTES"
        case .serversAndPlaylists: "Servidores Xtream"
        case .manageServersSubtitle: "Administra tus conexiones Xtream Codes"
        case .xtreamLoginSection: "Conexión Xtream Codes"
        case .serverAddressAndLogin: "Dirección del servidor"
        case .statusActive: "ACTIVO"
        case .statusInactive: "INACTIVO"
        case .expiresLabel: "Vence"
        case .connectionsLabel: "Conexiones"
        case .disconnectServer: "Desconectar servidor"
        case .switchServer: "Usar este servidor"
        case .addServer: "Agregar servidor"
        case .editServer: "Editar servidor"
        case .testConnection: "Probar conexión"
        case .saveServer: "Guardar y conectar"
        case .deleteServer: "Eliminar servidor"
        case .playerSection: "Reproductor"
        case .skipDuration: "Salto rápido"
        case .hardwareAcceleration: "Aceleración por hardware"
        case .hardwareAccelerationDesc: "Usa la GPU para una reproducción fluida"
        case .showClock: "Mostrar reloj"
        case .showClockDesc: "Reloj discreto en la esquina superior derecha"
        case .timeFormat: "Formato de hora"
        case .timeAuto: "Automático"
        case .time12h: "12 horas"
        case .time24h: "24 horas"
        case .subtitlesSection: "Subtítulos"
        case .preferredLanguage: "Idioma preferido"
        case .preferredLanguageDesc: "Selecciona subtítulos automáticamente"
        case .parentalControlSection: "Control Parental"
        case .blockAdultContent: "Bloquear contenido +18 / XXX"
        case .blockAdultContentDesc: "Oculta canales, películas y series para adultos en toda la app"
        case .hiddenAdultCountLabel: "bloqueados"
        case .parentalPinSet: "Configurar PIN parental"
        case .parentalPinChange: "Cambiar o quitar PIN"
        case .parentalPinActive: "PIN activo (4 dígitos)"
        case .parentalPinOptional: "Opcional: protege este ajuste con un PIN de 4 dígitos"
        case .enterParentalPin: "Ingresa el PIN parental"
        case .createParentalPin: "Nuevo PIN de 4 dígitos"
        case .removeParentalPin: "Quitar PIN"
        case .wrongPinError: "PIN incorrecto"
        case .categoriesSection: "Categorías y Canales"
        case .manageLiveCategories: "Categorías de TV en Vivo"
        case .manageMovieCategories: "Categorías de Películas"
        case .manageSeriesCategories: "Categorías de Series"
        case .hiddenChannels: "Canales ocultos"
        case .restoreHiddenChannels: "Restaurar canales ocultos"
        case .hiddenCategoriesSubtitle: "Activa o desactiva categorías visibles"
        case .showAll: "Mostrar todas"
        case .hideAll: "Ocultar todas"
        case .invertSelection: "Invertir"
        case .epgSection: "EPG (Guía)"
        case .updateInterval: "Intervalo de actualización"
        case .everyHours: "horas"
        case .privacySection: "Privacidad e Historial"
        case .showRecentChannels: "Mostrar canales recientes"
        case .showRecentChannelsDesc: "Canales vistos recientemente en Inicio y TV"
        case .clearMovieHistory: "Borrar historial de películas"
        case .clearSeriesHistory: "Borrar historial de series"
        case .clearRecentChannels: "Borrar canales recientes"
        case .clearAllHistory: "Borrar todo el historial"
        case .confirmClearTitle: "¿Confirmar limpieza?"
        case .cancel: "Cancelar"
        case .confirm: "Confirmar"
        case .done: "Listo"
        case .delete: "Eliminar"
        case .errorTitle: "Error"
        case .invalidURL: "La dirección del servidor no es válida. Usa http:// o https://"
        case .missingFields: "Completa servidor, usuario y contraseña."
        case .authFailed: "No se pudo autenticar con el servidor Xtream."
        }
    }

    private static func english(_ key: L10nKey) -> String {
        switch key {
        case .tabHome: "Home"
        case .tabMovies: "Movies"
        case .tabSeries: "TV Shows"
        case .tabLiveTV: "Live TV"
        case .tabMe: "Me"
        case .menuButton: "Menu"
        case .welcomeSubtitle: "Your private IPTV player for iPhone & iPad"
        case .createLocalProfile: "Create local profile"
        case .profileName: "PROFILE NAME"
        case .profileNamePlaceholder: "e.g. Main"
        case .avatarColor: "AVATAR COLOR"
        case .continueAction: "Continue"
        case .connectXtreamTitle: "Connect Xtream Codes"
        case .connectXtreamSubtitle: "Add your IPTV server to load live channels, movies, and series."
        case .serverName: "SERVER NAME"
        case .serverNamePlaceholder: "My IPTV Server"
        case .serverURL: "SERVER ADDRESS"
        case .serverURLPlaceholder: "http://server.com:8080"
        case .username: "USERNAME"
        case .usernamePlaceholder: "Your username"
        case .password: "PASSWORD"
        case .passwordPlaceholder: "Your password"
        case .testAndConnect: "Test & Connect"
        case .skipForNow: "Skip for now"
        case .localOnlyNote: "Everything is stored locally on your device. No cloud login or locked features."
        case .connecting: "Connecting..."
        case .continueWatching: "Continue Watching"
        case .favouriteChannels: "Favourite Channels"
        case .recentChannels: "Recent Channels"
        case .recentlyAddedMovies: "Recent Movies"
        case .recentlyAddedSeries: "Recent Series"
        case .noServerTitle: "No Xtream server"
        case .noServerMessage: "Add an Xtream Codes server to browse live channels, movies, and TV shows."
        case .addXtreamServer: "Add Xtream Server"
        case .syncCatalog: "Sync Catalog"
        case .syncing: "Syncing..."
        case .searchMovies: "Search movies..."
        case .searchSeries: "Search TV shows..."
        case .allMovies: "All Movies"
        case .allSeries: "All Series"
        case .recentlyWatched: "Recently Watched"
        case .favourites: "Favourites"
        case .filterCategories: "Filter categories..."
        case .sortNewest: "Newest"
        case .sortRating: "Rating"
        case .sortAZ: "A–Z"
        case .play: "Play"
        case .resume: "Resume"
        case .favourite: "Favourite"
        case .favourited: "Favourited"
        case .markWatched: "Mark"
        case .watched: "Watched"
        case .versions: "Versions"
        case .synopsis: "Synopsis"
        case .cast: "Cast"
        case .director: "Director"
        case .genre: "Genre"
        case .releaseDate: "Released"
        case .duration: "Duration"
        case .seasons: "Seasons"
        case .seasonLabel: "Season"
        case .episodeLabel: "Episode"
        case .noResults: "No results"
        case .noSynopsis: "No synopsis available."
        case .searchChannels: "Search channels..."
        case .allChannels: "All Channels"
        case .catchUpOnly: "Catch-up channels only"
        case .checkStreams: "Check streams"
        case .checkingStreams: "Checking..."
        case .hideBroken: "Hide broken"
        case .showBroken: "Show all"
        case .epgTitle: "EPG Guide"
        case .noEPGAvailable: "No schedule available for this channel."
        case .liveBadge: "LIVE"
        case .addToFavourites: "Add to favourites"
        case .removeFromFavourites: "Remove from favourites"
        case .hideChannel: "Hide channel"
        case .viewEPG: "View EPG"
        case .gridView: "Grid"
        case .listView: "List"
        case .globalSearchTitle: "Search"
        case .searchAllPlaceholder: "Search channels, movies, or TV shows..."
        case .allFilter: "All"
        case .liveFilter: "Live TV"
        case .moviesFilter: "Movies"
        case .seriesFilter: "TV Shows"
        case .audioTrack: "Audio Track"
        case .subtitles: "Subtitles"
        case .autoOption: "Auto"
        case .offOption: "Off"
        case .lockControls: "Lock controls"
        case .unlockControls: "Unlock"
        case .playbackSpeed: "Speed"
        case .fitMode: "Fit"
        case .fillMode: "Fill"
        case .pipButton: "PiP"
        case .pipUnavailableHint: "PiP unavailable in VLC for MKV/AVI (iOS only supports PiP on MP4/HLS with AVPlayer)"
        case .previousChannel: "Previous channel"
        case .nextChannel: "Next channel"
        case .channelsInCategory: "Channels"
        case .retry: "Retry"
        case .close: "Close"
        case .playbackErrorTitle: "Playback failed"
        case .unsupportedFormatHint: "Stream unreachable or uses an unsupported codec/container."
        case .playerEngine: "Video engine"
        case .playerEngineDesc: "VLC for VOD/Series • AV for Live"
        case .playerEngineAuto: "Auto"
        case .playerEngineVLC: "VLCKit"
        case .playerEngineAVPlayer: "AVPlayer"
        case .playerEngineAutoFull: "Auto (VLC + AVPlayer)"
        case .playerEngineVLCFull: "VLCKit (MKV/TS/MP4)"
        case .playerEngineAVPlayerFull: "Native AVPlayer"
        case .watchHistoryLog: "Watch History Log"
        case .viewAll: "View all"
        case .emptyWatchHistory: "Nothing watched yet. Play a movie or series to log it here."
        case .movieBadge: "MOVIE"
        case .seriesBadge: "SERIES"
        case .clearLog: "Clear log"
        case .noTracksAvailable: "No tracks available in this stream."
        case .switchToVLC: "Try with VLC"
        case .switchToAVPlayer: "Try with AVPlayer"
        case .diagnosticsTitle: "Diagnostics & Tests"
        case .diagnosticsPublicTests: "Test Streams (VLC / AVPlayer)"
        case .diagnosticsPublicDesc: "Verify both video engines using public HLS, MP4, and MKV test streams."
        case .diagnosticsServerTest: "Xtream Server Self-Test"
        case .diagnosticsServerDesc: "Check connection limits, redirects, and HTTP status for Live, Movies, and Series."
        case .runServerTest: "Run Server Test"
        case .meTitle: "Me"
        case .settingsTitle: "Settings"
        case .configureExperience: "Configure your viewing experience."
        case .profilesSection: "Profiles"
        case .newProfile: "New Profile"
        case .activeBadge: "ACTIVE"
        case .fullUnlockedTitle: "Full Local Edition"
        case .fullUnlockedSubtitle: "All profiles, Xtream servers, watch history, and category tools unlocked."
        case .languageSection: "LANGUAGE"
        case .sourcesSection: "SOURCES"
        case .serversAndPlaylists: "Xtream Servers"
        case .manageServersSubtitle: "Manage your Xtream Codes connections"
        case .xtreamLoginSection: "Xtream Codes Login"
        case .serverAddressAndLogin: "Server address and login"
        case .statusActive: "ACTIVE"
        case .statusInactive: "INACTIVE"
        case .expiresLabel: "Expires"
        case .connectionsLabel: "Connections"
        case .disconnectServer: "Disconnect Server"
        case .switchServer: "Use this server"
        case .addServer: "Add Server"
        case .editServer: "Edit Server"
        case .testConnection: "Test Connection"
        case .saveServer: "Save & Connect"
        case .deleteServer: "Delete Server"
        case .playerSection: "Player"
        case .skipDuration: "Skip duration"
        case .hardwareAcceleration: "Hardware Acceleration"
        case .hardwareAccelerationDesc: "Use GPU for smoother playback"
        case .showClock: "Show clock"
        case .showClockDesc: "A small clock in the top-right"
        case .timeFormat: "Time format"
        case .timeAuto: "Automatic"
        case .time12h: "12-hour"
        case .time24h: "24-hour"
        case .subtitlesSection: "Subtitles"
        case .preferredLanguage: "Preferred Language"
        case .preferredLanguageDesc: "Automatically select subtitles"
        case .parentalControlSection: "Parental Control"
        case .blockAdultContent: "Block +18 / Adult content"
        case .blockAdultContentDesc: "Hide adult channels, movies, and series across the app"
        case .hiddenAdultCountLabel: "blocked"
        case .parentalPinSet: "Set Parental PIN"
        case .parentalPinChange: "Change or Remove PIN"
        case .parentalPinActive: "PIN active (4 digits)"
        case .parentalPinOptional: "Optional: lock this setting with a 4-digit PIN"
        case .enterParentalPin: "Enter Parental PIN"
        case .createParentalPin: "New 4-digit PIN"
        case .removeParentalPin: "Remove PIN"
        case .wrongPinError: "Incorrect PIN"
        case .categoriesSection: "Categories & Channels"
        case .manageLiveCategories: "Manage Live TV categories"
        case .manageMovieCategories: "Manage Movie categories"
        case .manageSeriesCategories: "Manage Series categories"
        case .hiddenChannels: "Hidden channels"
        case .restoreHiddenChannels: "Restore hidden channels"
        case .hiddenCategoriesSubtitle: "Toggle visible categories"
        case .showAll: "Show all"
        case .hideAll: "Hide all"
        case .invertSelection: "Invert"
        case .epgSection: "EPG (Guide)"
        case .updateInterval: "Update Interval"
        case .everyHours: "hours"
        case .privacySection: "Privacy & History"
        case .showRecentChannels: "Show Recent Channels"
        case .showRecentChannelsDesc: "Recently watched channels in Live TV and Home"
        case .clearMovieHistory: "Clear Movie History"
        case .clearSeriesHistory: "Clear Series History"
        case .clearRecentChannels: "Clear Recent Channels"
        case .clearAllHistory: "Clear All History"
        case .confirmClearTitle: "Confirm clear?"
        case .cancel: "Cancel"
        case .confirm: "Confirm"
        case .done: "Done"
        case .delete: "Delete"
        case .errorTitle: "Error"
        case .invalidURL: "Invalid server URL. Use http:// or https://"
        case .missingFields: "Please enter server URL, username, and password."
        case .authFailed: "Could not authenticate with the Xtream server."
        }
    }
}
