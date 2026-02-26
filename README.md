# Linkly

AI-powered multiplatform bookmark manager built with Flutter. Automatically enriches bookmarks with titles, descriptions, and tags via Google's Gemini API. Supports nested folder hierarchies and multi-format import/export.

## Key Features

- 🤖 **AI-Powered Enrichment** — Gemini auto-generates titles, descriptions, tags, and categories for saved bookmarks
- 📂 **Nested Folders** — Organize bookmarks in a hierarchical folder tree with drag-free simplicity
- 🔄 **Import/Export** — Full support for HTML (Netscape format) and JSON, with nested folder preservation
- 🔍 **Search & Sort** — Filter by folder, search across titles/URLs/tags, sort by date or name
- 🎨 **Material Design 3** — Dark/light/system themes with a modern M3 Expressive UI
- 🌍 **Multiplatform** — Android, iOS, Web, macOS, Windows from a single codebase
- 📋 **Duplicate Detection** — Bulk duplicate handling on import (skip/replace/keep)
- 🔗 **Share Intents** — Receive shared URLs and text directly from other apps (Safari, Chrome, etc.) using native iOS Share Extensions and Android Intents.

## Tech Stack

| Layer | Technology |
|---|---|
| **Framework** | Flutter 3.x (Android, iOS, Web, macOS, Windows) |
| **Language** | Dart (SDK ^3.11.0) |
| **Database** | SQLite via `sqflite` / `sqflite_common_ffi_web` |
| **State Management** | `provider` (ChangeNotifier pattern) |
| **AI** | Google Gemini API (`gemini-2.5-flash-lite`) via REST |
| **Styling** | Material Design 3 Expressive with custom dark theme |

## Prerequisites

- Flutter SDK (3.x+ with Dart ^3.11.0)
- A Google Gemini API key (optional — for AI enrichment features)
- Platform-specific tooling:
  - **Android**: Android SDK
  - **iOS/macOS**: Xcode
  - **Web**: Chrome browser
  - **Windows**: Visual Studio with C++ desktop workload

## Getting Started

### 1. Clone the Repository

```bash
git clone <your-repo-url>
cd linkly
```

### 2. Install Dependencies

```bash
flutter pub get
```

### 3. Run the App

```bash
# Web (fastest for iteration)
flutter run -d chrome

# macOS
flutter run -d macos

# Android/iOS (connect device first)
flutter run

# Windows
flutter run -d windows
```

### 4. Set Up Gemini API Key (Optional)

1. Open the app → **Settings** → **Gemini API Key**
2. Enter your API key from [Google AI Studio](https://aistudio.google.com/apikey)
3. Bookmarks will now be automatically enriched with AI-generated metadata

## Architecture

### Directory Structure

```
lib/
├── main.dart                      # App entry, providers, theme
├── database/
│   ├── database_helper.dart       # SQLite CRUD (v3 schema)
│   ├── db_init_web.dart           # Web-specific DB init
│   ├── db_init_native.dart        # Native DB init
│   └── db_init_stub.dart          # Stub for conditional imports
├── models/
│   ├── bookmark.dart              # Bookmark model
│   └── folder.dart                # Folder model (nested via parentId)
├── providers/
│   ├── bookmark_provider.dart     # App state: bookmarks, folders, search, sort
│   └── theme_provider.dart        # Theme mode persistence
├── screens/
│   ├── home_screen.dart           # Main screen: grid/list view, folder tree
│   ├── add_bookmark_screen.dart   # Add/edit with Gemini auto-analysis
│   └── settings_screen.dart       # API key, folders, import/export
├── services/
│   └── gemini_service.dart        # Gemini REST API: single & batch analysis
├── utils/
│   ├── app_theme.dart             # M3 light/dark theme definitions
│   └── import_export_helper.dart  # HTML/JSON import & export
└── widgets/
    ├── bookmark_card.dart         # Grid & list card variants
    ├── bottom_island_nav.dart     # Floating bottom nav island
    └── duplicate_dialog.dart      # Bulk duplicate action dialog
```

### Database Schema (v3)

**folders**

| Column | Type | Notes |
|--------|------|-------|
| id | INTEGER PK | Auto-increment |
| name | TEXT NOT NULL | Folder display name |
| parent_id | INTEGER | FK → folders(id), NULL = root |
| created_at | TEXT NOT NULL | ISO 8601 |
| last_modified | TEXT NOT NULL | ISO 8601 |

**bookmarks**

| Column | Type | Notes |
|--------|------|-------|
| id | INTEGER PK | Auto-increment |
| url | TEXT NOT NULL | Bookmark URL |
| title | TEXT NOT NULL | Page title |
| description | TEXT | AI-generated or manual |
| image_url | TEXT | Favicon/preview URL |
| folder_id | INTEGER | FK → folders(id), NULL = unsorted |
| created_at | TEXT NOT NULL | ISO 8601 |
| last_modified | TEXT NOT NULL | ISO 8601 |
| tags | TEXT | JSON-encoded string array |

### Data Flow

```
User Action → Provider (ChangeNotifier) → DatabaseHelper (SQLite) → notifyListeners() → UI Rebuild
                                        ↕
                                  GeminiService (REST API)
```

### Key Design Patterns

- **State**: `BookmarkProvider` holds all bookmarks/folders in memory with filter/sort applied locally
- **AI enrichment**: Fire-and-forget after bookmark creation; batch analysis on import
- **Platform DB init**: Conditional imports select `sqflite_common_ffi_web` for web or native `sqflite`
- **Folder nesting**: `parent_id` self-referential FK; import parses `>` separated paths into hierarchy
- **Export**: Recursive DL/DT/H3 HTML structure preserves nested folders

## Available Scripts

| Command | Description |
|---|---|
| `flutter run -d chrome` | Run on web |
| `flutter run -d macos` | Run on macOS |
| `flutter run -d windows` | Run on Windows |
| `flutter run` | Run on connected mobile device |
| `flutter test` | Run widget tests |
| `flutter analyze` | Run static analysis |
| `flutter build web` | Build for web |
| `flutter build apk` | Build Android APK |
| `flutter build ios` | Build for iOS |
| `flutter build macos` | Build for macOS |
| `flutter build windows` | Build for Windows |

## Testing

```bash
# Run all tests
flutter test

# Run with verbose output
flutter test --reporter expanded
```

## Environment Variables

The app stores its configuration in `SharedPreferences`:

| Key | Description | Required |
|---|---|---|
| `gemini_api_key` | Google Gemini API key for AI enrichment | No (AI features disabled without it) |
| `themeMode` | User's theme preference (`system`/`light`/`dark`) | No (defaults to `system`) |

## Import/Export

### Supported Formats

| Format | Import | Export | Notes |
|---|---|---|---|
| **HTML** | ✅ | ✅ | Netscape bookmark format with TAGS attribute and DD descriptions |
| **JSON** | ✅ | ✅ | Full metadata including tags, description, folder path |

### Import Behavior

- Nested folder paths (e.g., `Tech > AI > Tools`) create parent→child folder chains
- Duplicate URLs trigger a bulk action dialog: skip all, replace all, or keep all
- After import, bookmarks without metadata are automatically batch-enriched via Gemini

## Conventions

- **State updates**: Call `provider.loadData()` after DB mutations to refresh UI
- **Error handling**: Catch, log with `debugPrint()`, show user-friendly snackbar
- **Tags**: `List<String>` in Dart, JSON-encoded string in SQLite
- **Folder assignment**: Bookmarks link to leaf folder via `folder_id`
- **Platform testing**: Test on web first (fastest iteration), then verify on native

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
