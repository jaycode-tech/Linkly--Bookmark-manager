import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:html/parser.dart' as parser;
import '../database/database_helper.dart';
import '../models/bookmark.dart';
import '../models/folder.dart';

enum SortOption { dateAdded, lastModified, alphabetical }

class BookmarkProvider with ChangeNotifier {
  List<Bookmark> _bookmarks = [];
  List<Folder> _folders = [];
  List<Bookmark> _filteredBookmarks = [];

  bool _isLoading = true;
  int? _selectedFolderId;
  String _searchQuery = '';
  SortOption _sortOption = SortOption.lastModified;

  List<Bookmark> get bookmarks => _filteredBookmarks;
  List<Folder> get folders => _folders;
  bool get isLoading => _isLoading;
  int? get selectedFolderId => _selectedFolderId;

  BookmarkProvider() {
    loadData();
  }

  Future<void> loadData() async {
    _isLoading = true;
    notifyListeners();

    try {
      _folders = await DatabaseHelper.instance.readAllFolders();
      _bookmarks = await DatabaseHelper.instance.readAllBookmarks();
    } catch (e) {
      debugPrint("Error loading data from database: \$e");
      // Fallback to empty lists on error
      _folders = [];
      _bookmarks = [];
    } finally {
      _applyFiltersAndSort();
      _isLoading = false;
      notifyListeners();
    }
  }

  void setFolderFilter(int? folderId) {
    _selectedFolderId = folderId;
    _applyFiltersAndSort();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    _applyFiltersAndSort();
  }

  void setSortOption(SortOption option) {
    _sortOption = option;
    _applyFiltersAndSort();
  }

  void _applyFiltersAndSort() {
    List<Bookmark> tempBookmarks = List.from(_bookmarks);

    // Apply Folder Filter
    if (_selectedFolderId != null) {
      tempBookmarks = tempBookmarks
          .where((b) => b.folderId == _selectedFolderId)
          .toList();
    }

    // Apply Search Filter
    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      tempBookmarks = tempBookmarks.where((b) {
        return b.title.toLowerCase().contains(query) ||
            b.url.toLowerCase().contains(query) ||
            b.description.toLowerCase().contains(query) ||
            b.tags.any((t) => t.toLowerCase().contains(query));
      }).toList();
    }

    // Apply Sort
    switch (_sortOption) {
      case SortOption.dateAdded:
        tempBookmarks.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        break;
      case SortOption.lastModified:
        tempBookmarks.sort((a, b) => b.lastModified.compareTo(a.lastModified));
        break;
      case SortOption.alphabetical:
        tempBookmarks.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
        break;
    }

    _filteredBookmarks = tempBookmarks;
    notifyListeners();
  }

  // --- Bookmark Methods ---

  Future<void> addBookmark({
    required String url,
    String? title,
    String? description,
    String? imageUrl,
    int? folderId,
    List<String> tags = const [],
  }) async {
    final now = DateTime.now().toIso8601String();

    // Attempt metadata fetch ONLY if title wasn't provided (e.g., standard quick add)
    Map<String, String> metadata = {};
    if (title == null || title.isEmpty) {
      metadata = await _fetchMetadata(url);
    }

    Bookmark newBookmark = Bookmark(
      url: url,
      title: title?.isNotEmpty == true ? title! : (metadata['title'] ?? url),
      description: description?.isNotEmpty == true
          ? description!
          : (metadata['description'] ?? ''),
      imageUrl: imageUrl?.isNotEmpty == true
          ? imageUrl!
          : (metadata['image_url'] ?? ''),
      folderId: folderId,
      createdAt: now,
      lastModified: now,
      tags: tags,
    );

    newBookmark = await DatabaseHelper.instance.createBookmark(newBookmark);
    _bookmarks.insert(0, newBookmark); // Add to local list
    _applyFiltersAndSort();
  }

  Future<void> updateBookmark(Bookmark bookmark) async {
    final updatedBookmark = bookmark.copyWith(
      lastModified: DateTime.now().toIso8601String(),
    );
    await DatabaseHelper.instance.updateBookmark(updatedBookmark);

    final index = _bookmarks.indexWhere((b) => b.id == updatedBookmark.id);
    if (index != -1) {
      _bookmarks[index] = updatedBookmark;
      _applyFiltersAndSort();
    }
  }

  Future<void> deleteBookmark(int id) async {
    await DatabaseHelper.instance.deleteBookmark(id);
    _bookmarks.removeWhere((b) => b.id == id);
    _applyFiltersAndSort();
  }

  // --- Folder Methods ---

  Future<void> addFolder(String name, {int? parentId}) async {
    final now = DateTime.now().toIso8601String();
    Folder newFolder = Folder(
      name: name,
      parentId: parentId,
      createdAt: now,
      lastModified: now,
    );
    newFolder = await DatabaseHelper.instance.createFolder(newFolder);
    _folders.add(newFolder);
    notifyListeners();
  }

  Future<void> updateFolder(Folder folder) async {
    final updatedFolder = folder.copyWith(
      lastModified: DateTime.now().toIso8601String(),
    );
    await DatabaseHelper.instance.updateFolder(updatedFolder);

    final index = _folders.indexWhere((f) => f.id == updatedFolder.id);
    if (index != -1) {
      _folders[index] = updatedFolder;
      notifyListeners();
    }
  }

  Future<void> deleteFolder(int id) async {
    await DatabaseHelper.instance.deleteFolder(id);
    _folders.removeWhere((f) => f.id == id);

    if (_selectedFolderId == id) {
      _selectedFolderId = null;
    }

    // Reload bookmarks as some might have been moved to Uncategorized
    _bookmarks = await DatabaseHelper.instance.readAllBookmarks();
    _applyFiltersAndSort();
  }

  // --- Utility ---

  Future<Map<String, String>> _fetchMetadata(String url) async {
    Map<String, String> metadata = {};
    try {
      // Basic URL formatting
      if (!url.startsWith('http://') && !url.startsWith('https://')) {
        url = 'https://$url';
      }

      final response = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        var document = parser.parse(response.body);

        // Title
        var titleElement = document.querySelector('title');
        if (titleElement != null) {
          metadata['title'] = titleElement.text.trim();
        }

        // Description (Meta tags)
        var descriptionElement =
            document.querySelector('meta[name="description"]') ??
            document.querySelector('meta[property="og:description"]');
        if (descriptionElement != null) {
          metadata['description'] =
              descriptionElement.attributes['content']?.trim() ?? '';
        }

        // Image URL (OG Image)
        var imageElement = document.querySelector('meta[property="og:image"]');
        if (imageElement != null) {
          String? content = imageElement.attributes['content'];
          if (content != null) {
            // handle relative URLs for images if necessary, though OG images are usually absolute
            if (content.startsWith('/')) {
              Uri uri = Uri.parse(url);
              metadata['image_url'] = '${uri.scheme}://${uri.host}$content';
            } else {
              metadata['image_url'] = content;
            }
          }
        }
      }
    } catch (e) {
      debugPrint("Error fetching metadata for $url: $e");
    }
    return metadata;
  }
}
