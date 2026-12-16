# goroIPTV

Universal iOS and iPadOS Xtream Codes IPTV player built with SwiftUI, MobileVLCKit, and AVKit using `xtool`.

## Features

- **Xtream Codes Integration**: Live TV (Grid/List + EPG guide), Movies (VOD), and Series (seasons/episodes) synced locally per server and user profile.
- **Dual Video Engine**: Automatic selection and manual switching between **AVPlayer** (with native Picture-in-Picture & AirPlay) and **MobileVLCKit** (MKV/TS/AC3/DTS support), with lock-screen Now Playing controls and background audio/foreground recovery.
- **Live TV Zapping**: In-player Previous/Next channel switching and quick category channel picker sheet.
- **Watch History & Resume**: Automatic progress resume for Movies and Series plus an activity log (Live TV excluded).
- **Parental Control**: Automatically hides +18/adult channels, movies, and series by default across the app with an optional 4-digit PIN lock.
- **Bilingual UI & Universal Layout**: Full Spanish (`es`) and English (`en`) localization, adaptive iPhone bottom tabs and iPad `NavigationSplitView` sidebar.

## Build & Run

```bash
xtool dev build
xtool dev run
```

## Documentation & Store Publishing

- [Publishing Guide (App Store, Google Play & Fire TV)](docs/PUBLISHING_GUIDE.md)
- [Privacy Policy (ES / EN)](docs/PRIVACY_POLICY.md)
- [Terms of Use & Legal Disclaimer (ES / EN)](docs/TERMS_AND_DISCLAIMER.md)
- [Store Listing Metadata & App Review Notes](docs/STORE_LISTING_AND_REVIEW_NOTES.md)
- [Android APK / AAB Architecture (Mobile, Tablet, Google TV & Fire TV)](docs/ANDROID_APK_ARCHITECTURE.md)
