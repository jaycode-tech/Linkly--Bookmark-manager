# Linkly — AI-Powered Bookmark Manager

## Overview

Linkly is a **multiplatform** Flutter application (Android, iOS, Web, macOS, Windows) for managing bookmarks with AI-powered enrichment via Google's Gemini API. It supports nested folder hierarchies, multi-format import/export, and a modern Material Design 3 UI.



## Tech Stack

- **Framework**: Flutter (Android, iOS, Web, macOS, Windows)
- **Language**: Dart (SDK ^3.11.0)
- **Database**: SQLite via `sqflite` (with `sqflite_common_ffi_web` for web)
- **State Management**: `provider` (ChangeNotifier pattern)
- **AI**: Google Gemini API (user-selectable model, default `gemini-2.5-flash-lite`) via direct HTTP calls
- **Styling**: Material Design 3 Expressive with custom dark theme

## Project Structure

```
lib/
├── main.dart                      # App entry point, theme, providers
├── database/
│   ├── database_helper.dart       # SQLite CRUD operations (v4 schema)
│   ├── db_init_web.dart           # Web-specific DB initialization
│   ├── db_init_native.dart        # Native DB initialization
│   └── db_init_stub.dart          # Stub for conditional imports
├── models/
│   ├── bookmark.dart              # Bookmark model (url, title, description, tags, folderId)
│   └── folder.dart                # Folder model (name, parentId for nesting)
├── providers/
│   ├── bookmark_provider.dart     # App state: bookmarks, folders, search, sort, filter
│   └── theme_provider.dart        # Theme mode management
├── screens/
│   ├── home_screen.dart           # Main screen with grid/list view, folder tree grouping
│   ├── add_bookmark_screen.dart   # Add/edit bookmark with Gemini auto-analysis
│   └── settings_screen.dart       # API key, model selection, folders, import/export, re-enrich
├── services/
│   └── gemini_service.dart        # Gemini API: single & batch analysis with retries
├── utils/
│   ├── app_theme.dart             # M3 light/dark theme definitions
│   └── import_export_helper.dart  # HTML/JSON import & export with nested folders
└── widgets/
    ├── bookmark_card.dart         # Grid & list bookmark card variants
    ├── bottom_island_nav.dart     # Floating bottom navigation island
    └── duplicate_dialog.dart      # Bulk duplicate action dialog
```

## Database Schema (v4)

### `folders`
| Column | Type | Notes |
|--------|------|-------|
| id | INTEGER PK | Auto-increment |
| name | TEXT NOT NULL | Folder display name |
| parent_id | INTEGER | FK to folders(id), NULL = root folder |
| created_at | TEXT NOT NULL | ISO 8601 |
| last_modified | TEXT NOT NULL | ISO 8601 |

### `bookmarks`
| Column | Type | Notes |
|--------|------|-------|
| id | INTEGER PK | Auto-increment |
| url | TEXT NOT NULL | Bookmark URL |
| title | TEXT NOT NULL | Page title |
| description | TEXT | AI-generated or manual |
| image_url | TEXT | Favicon/preview URL |
| folder_id | INTEGER | FK to folders(id), NULL = unsorted |
| created_at | TEXT NOT NULL | ISO 8601 |
| last_modified | TEXT NOT NULL | ISO 8601 |
| tags | TEXT | JSON-encoded string array |

## Key Design Patterns

### Gemini AI Integration
- **Model**: User-selectable via Settings (default `gemini-2.5-flash-lite`), fetched from `v1beta` REST API
- **Batch analysis**: All URLs sent in one prompt, returns JSON array
- **Retries**: Up to 2 retries with 2-second delay on API errors
- **Skip logic**: Bookmarks with existing title + description + tags are skipped
- **API key & model**: Stored in `SharedPreferences`, checked before any API call

### Nested Folders
- Folders use `parent_id` for tree hierarchy
- Import splits HTML folder paths on ` > ` separator to create parent→child chains
- Export writes nested `<DL>/<DT>/<H3>` tags recursively
- Home screen renders tree with depth-based indentation (20px per level)
- Delete cascades to all children recursively

### Import/Export
- **HTML**: Netscape bookmark format with TAGS attribute and `<DD>` descriptions
- **JSON**: Full metadata including tags, description, folder path
- Duplicates handled via bulk action dialog (skip/replace/keep all)

### Share Intents
- Implemented using the `receive_sharing_intent` plugin
- iOS requires a Native Swift extraction bypass: App Extensions cannot compile Flutter plugins via CocoaPods. The extension must rely entirely on a native `RSIShareViewController.swift` and `SharedMediaTypes.swift` copied directly into `ios/ShareExtension`. Do NOT try to link the Flutter framework to the Share Extension.
- Duplicate URLs shared from other apps will trigger the interactive `DuplicateDialog` popup in `home_screen.dart` mirroring the manual Add Bookmark experience.

## Development Commands

```bash
# Run on specific platforms
flutter run -d chrome          # Web
flutter run -d macos           # macOS
flutter run -d windows         # Windows
flutter run                    # Connected Android/iOS device

# Build
flutter build web              # Web
flutter build apk              # Android
flutter build ios              # iOS
flutter build macos            # macOS
flutter build windows          # Windows

# Dependencies
flutter pub get
```

## Conventions

- **State updates**: Always call `provider.loadData()` after DB mutations to refresh UI
- **Snackbars**: Keep duration short (3-4 seconds), never persistent
- **Error handling**: Catch, `debugPrint`, and show user-friendly snackbar — never crash
- **Tags**: Stored as `List<String>` in Dart, JSON-encoded string in SQLite
- **Folder assignment**: Bookmarks link to leaf (deepest) folder via `folder_id`
- **Platform DB init**: Use conditional imports (`db_init_web.dart` for web/IndexedDB, `db_init_native.dart` for mobile/desktop SQLite)
- **App Icon**: Managed via `flutter_launcher_icons` and `assets/icon.png` (using `flutter pub run flutter_launcher_icons` to generate for all platforms)
- **Multiplatform**: Test on web first (fastest iteration), then verify on native platforms
