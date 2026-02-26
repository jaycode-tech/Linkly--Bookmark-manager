import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';
import 'package:html/parser.dart' as parser;
import 'package:html/dom.dart' as dom;
import 'package:intl/intl.dart';
import '../models/bookmark.dart';
import '../models/folder.dart';
import '../database/database_helper.dart';
import '../widgets/duplicate_dialog.dart';
import '../services/gemini_service.dart';
import '../providers/bookmark_provider.dart';
import 'package:provider/provider.dart';

enum ExportFormat { json, html }

class ImportExportHelper {
  // ──────────────────────────────────────────────────────────────────────
  //  UNIFIED IMPORT — accepts HTML, JSON
  // ──────────────────────────────────────────────────────────────────────

  static Future<void> importBookmarks(BuildContext context) async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['html', 'htm', 'json'],
        withData: true,
      );

      if (result == null || result.files.single.bytes == null) return;

      final fileBytes = result.files.single.bytes!;
      final fileName = (result.files.single.name).toLowerCase();
      final content = utf8.decode(fileBytes);

      List<_PendingBookmark> pending = [];

      if (fileName.endsWith('.json')) {
        pending = _parseJSON(content);
      } else {
        pending = _parseHTML(content);
      }

      if (pending.isEmpty) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No bookmarks found in file.')),
          );
        }
        return;
      }

      if (!context.mounted) return;
      await _insertPending(context, pending);

      // Refresh UI so bookmarks show on home
      if (context.mounted) {
        Provider.of<BookmarkProvider>(context, listen: false).loadData();
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: ${e.toString()}')),
        );
      }
    }
  }

  // ──────────────────────────────────────────────────────────────────────
  //  UNIFIED EXPORT — with format picker (HTML or JSON)
  // ──────────────────────────────────────────────────────────────────────

  static Future<void> exportBookmarks(
    BuildContext context,
    List<Bookmark> bookmarks,
  ) async {
    final format = await _showFormatPicker(context);
    if (format == null) return;

    try {
      // Build folder lookup map
      final folders = await DatabaseHelper.instance.readAllFolders();
      final Map<int, String> folderMap = {};
      for (var f in folders) {
        if (f.id != null) folderMap[f.id!] = f.name;
      }

      String data;
      String ext;

      switch (format) {
        case ExportFormat.json:
          data = _buildJSON(bookmarks, folderMap);
          ext = 'json';
          break;
        case ExportFormat.html:
          data = _buildHTML(bookmarks, folders);
          ext = 'html';
          break;
      }

      final bytes = utf8.encode(data);
      final fileName =
          'linkly_export_${DateFormat('yyyyMMdd').format(DateTime.now())}.$ext';

      String? outputFile = await FilePicker.platform.saveFile(
        dialogTitle: 'Export Bookmarks',
        fileName: fileName,
        bytes: Uint8List.fromList(bytes),
      );

      if (outputFile != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Exported ${bookmarks.length} bookmarks as ${ext.toUpperCase()}',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: ${e.toString()}')),
        );
      }
    }
  }

  // ──────────────────────────────────────────────────────────────────────
  //  FORMAT PICKER
  // ──────────────────────────────────────────────────────────────────────

  static Future<ExportFormat?> _showFormatPicker(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return showDialog<ExportFormat>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.file_upload_outlined, color: cs.primary),
        title: const Text('Export Format'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _formatTile(
              ctx,
              'JSON',
              'Re-importable, includes all metadata',
              Icons.data_object,
              ExportFormat.json,
              cs,
            ),
            const SizedBox(height: 8),
            _formatTile(
              ctx,
              'HTML',
              'Browser bookmark format',
              Icons.language,
              ExportFormat.html,
              cs,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  static Widget _formatTile(
    BuildContext ctx,
    String label,
    String subtitle,
    IconData icon,
    ExportFormat format,
    ColorScheme cs,
  ) {
    return Material(
      color: cs.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.pop(ctx, format),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Icon(icon, color: cs.primary),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: cs.onSurface,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: cs.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────────────────────────
  //  PARSERS
  // ──────────────────────────────────────────────────────────────────────

  static List<_PendingBookmark> _parseHTML(String htmlString) {
    final document = parser.parse(htmlString);
    final List<_PendingBookmark> results = [];
    final rootDL = document.querySelector('dl');
    if (rootDL != null) {
      _collectFromDL(rootDL, null, results);
    } else {
      for (var link in document.querySelectorAll('a')) {
        final href = link.attributes['href'];
        final title = link.text.trim();
        if (href != null && href.isNotEmpty) {
          results.add(
            _PendingBookmark(url: href, title: title.isNotEmpty ? title : href),
          );
        }
      }
    }
    return results;
  }

  static void _collectFromDL(
    dom.Element dl,
    String? folderPath,
    List<_PendingBookmark> results,
  ) {
    for (var dt in dl.children) {
      if (dt.localName != 'dt' && dt.localName != 'p') {
        if (dt.localName == 'dl') _collectFromDL(dt, folderPath, results);
        continue;
      }
      final h3 = dt.querySelector('h3');
      final anchor = dt.querySelector('a');
      if (h3 != null) {
        final childFolder = h3.text.trim();
        if (childFolder.isNotEmpty) {
          // Build nested path: "Parent > Child"
          final newPath = folderPath != null
              ? '$folderPath > $childFolder'
              : childFolder;
          final nestedDL = dt.querySelector('dl');
          if (nestedDL != null) {
            _collectFromDL(nestedDL, newPath, results);
          }
        }
      } else if (anchor != null) {
        final href = anchor.attributes['href'];
        final title = anchor.text.trim();
        final addDateStr = anchor.attributes['add_date'] ?? '';
        final tagsStr = anchor.attributes['tags'] ?? '';
        if (href != null && href.isNotEmpty) {
          String? createdAt;
          if (addDateStr.isNotEmpty) {
            try {
              createdAt = DateTime.fromMillisecondsSinceEpoch(
                int.parse(addDateStr) * 1000,
              ).toIso8601String();
            } catch (_) {}
          }
          // Parse tags from TAGS attribute (comma-separated)
          List<String>? tags;
          if (tagsStr.isNotEmpty) {
            tags = tagsStr
                .split(',')
                .map((t) => t.trim())
                .where((t) => t.isNotEmpty)
                .toList();
          }
          // Look for DD element (description) as next sibling
          String? description;
          final nextSibling = dt.nextElementSibling;
          if (nextSibling != null && nextSibling.localName == 'dd') {
            description = nextSibling.text.trim();
          }
          // Also check for DD inside the DT
          final ddChild = dt.querySelector('dd');
          if (ddChild != null && (description == null || description.isEmpty)) {
            description = ddChild.text.trim();
          }
          results.add(
            _PendingBookmark(
              url: href,
              title: title.isNotEmpty ? title : href,
              folderName: folderPath,
              createdAt: createdAt,
              tags: tags,
              description: description,
            ),
          );
        }
      }
    }
  }

  static List<_PendingBookmark> _parseJSON(String jsonString) {
    final List<_PendingBookmark> results = [];
    final decoded = jsonDecode(jsonString);
    if (decoded is! List) return results;

    for (var item in decoded) {
      if (item is! Map<String, dynamic>) continue;
      final url = item['url']?.toString() ?? '';
      if (url.isEmpty) continue;

      // Parse tags
      List<String> tags = [];
      if (item['tags'] != null) {
        if (item['tags'] is List) {
          tags = List<String>.from(item['tags']);
        } else if (item['tags'] is String &&
            item['tags'].toString().isNotEmpty) {
          try {
            tags = List<String>.from(jsonDecode(item['tags']));
          } catch (_) {
            tags = item['tags']
                .toString()
                .split(',')
                .map((t) => t.trim())
                .where((t) => t.isNotEmpty)
                .toList();
          }
        }
      }

      // folder_name takes priority
      final folderName =
          item['folder_name']?.toString() ?? item['folder']?.toString();

      results.add(
        _PendingBookmark(
          url: url,
          title: item['title']?.toString() ?? url,
          description: item['description']?.toString() ?? '',
          folderName: (folderName != null && folderName.isNotEmpty)
              ? folderName
              : null,
          createdAt: item['created_at']?.toString(),
          tags: tags,
        ),
      );
    }
    return results;
  }

  // ──────────────────────────────────────────────────────────────────────
  //  BUILDERS — include folder names
  // ──────────────────────────────────────────────────────────────────────

  static String _buildJSON(
    List<Bookmark> bookmarks,
    Map<int, String> folderMap,
  ) {
    List<Map<String, dynamic>> data = bookmarks
        .map(
          (b) => {
            'url': b.url,
            'title': b.title,
            'description': b.description,
            'image_url': b.imageUrl,
            'folder_name': b.folderId != null
                ? (folderMap[b.folderId] ?? '')
                : '',
            'created_at': b.createdAt,
            'last_modified': b.lastModified,
            'tags': b.tags,
          },
        )
        .toList();
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  static String _buildHTML(List<Bookmark> bookmarks, List<Folder> folders) {
    final buffer = StringBuffer();
    buffer.writeln('<!DOCTYPE NETSCAPE-Bookmark-file-1>');
    buffer.writeln(
      '<META HTTP-EQUIV="Content-Type" CONTENT="text/html; charset=UTF-8">',
    );
    buffer.writeln('<TITLE>Linkly Bookmarks</TITLE>');
    buffer.writeln('<H1>Linkly Bookmarks</H1>');
    buffer.writeln('<DL><p>');

    // Group bookmarks by folderId
    final Map<int?, List<Bookmark>> bmsByFolder = {};
    for (var b in bookmarks) {
      bmsByFolder.putIfAbsent(b.folderId, () => []).add(b);
    }

    // Write bookmarks with no folder first
    for (var b in (bmsByFolder[null] ?? [])) {
      _writeHTMLBookmark(buffer, b, '    ');
    }

    // Recursively write folder tree
    void writeFolder(int? parentId, String indent) {
      final children = folders.where((f) => f.parentId == parentId).toList()
        ..sort((a, b) => a.name.compareTo(b.name));
      for (var folder in children) {
        buffer.writeln('$indent<DT><H3>${_htmlEsc(folder.name)}</H3>');
        buffer.writeln('$indent<DL><p>');
        // Bookmarks in this folder
        for (var b in (bmsByFolder[folder.id] ?? [])) {
          _writeHTMLBookmark(buffer, b, '$indent    ');
        }
        // Child folders
        writeFolder(folder.id, '$indent    ');
        buffer.writeln('$indent</DL><p>');
      }
    }

    writeFolder(null, '    ');

    buffer.writeln('</DL><p>');
    return buffer.toString();
  }

  static void _writeHTMLBookmark(
    StringBuffer buffer,
    Bookmark b,
    String indent,
  ) {
    final ts =
        (DateTime.tryParse(b.createdAt)?.millisecondsSinceEpoch ??
            DateTime.now().millisecondsSinceEpoch) ~/
        1000;
    final tagsAttr = b.tags.isNotEmpty
        ? ' TAGS="${_htmlEsc(b.tags.join(','))}"'
        : '';
    buffer.writeln(
      '$indent<DT><A HREF="${_htmlEsc(b.url)}" ADD_DATE="$ts"$tagsAttr>${_htmlEsc(b.title)}</A>',
    );
    if (b.description.isNotEmpty) {
      buffer.writeln('$indent<DD>${_htmlEsc(b.description)}');
    }
  }

  static String _htmlEsc(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');

  // ──────────────────────────────────────────────────────────────────────
  //  INSERT + DUPLICATES + AUTO-GEMINI
  // ──────────────────────────────────────────────────────────────────────

  static Future<void> _insertPending(
    BuildContext context,
    List<_PendingBookmark> pending,
  ) async {
    final dbHelper = DatabaseHelper.instance;
    final now = DateTime.now().toIso8601String();

    // Duplicate check
    int duplicateCount = 0;
    final Set<String> existingUrls = {};
    for (var p in pending) {
      final existing = await dbHelper.findBookmarksByUrl(p.url);
      if (existing.isNotEmpty) {
        duplicateCount++;
        existingUrls.add(p.url);
      }
    }

    BulkDuplicateAction bulkAction = BulkDuplicateAction.askEach;
    if (duplicateCount > 0 && context.mounted) {
      final chosen = await DuplicateDialog.showBulk(context, duplicateCount);
      if (chosen == null) return;
      bulkAction = chosen;
    }

    // Create/find nested folders — path like "Tech > AI > Tools" creates hierarchy
    final existingFolders = await dbHelper.readAllFolders();
    // Map: "lowername:parentId" -> folderId  (composite key for uniqueness within parent)
    final Map<String, int?> folderLookup = {};
    for (var f in existingFolders) {
      final key = '${f.name.toLowerCase()}:${f.parentId ?? 0}';
      folderLookup[key] = f.id;
    }

    // Map full path -> leaf folder id (for assigning to bookmarks)
    final Map<String, int?> pathToFolderId = {};

    for (var p in pending) {
      final path = p.folderName;
      if (path == null || path.isEmpty) continue;
      if (pathToFolderId.containsKey(path.toLowerCase())) continue;

      final segments = path
          .split(' > ')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      int? currentParentId;

      for (var segment in segments) {
        final key = '${segment.toLowerCase()}:${currentParentId ?? 0}';
        if (folderLookup.containsKey(key)) {
          currentParentId = folderLookup[key];
        } else {
          final folder = await dbHelper.createFolder(
            Folder(
              name: segment,
              parentId: currentParentId,
              createdAt: now,
              lastModified: now,
            ),
          );
          folderLookup[key] = folder.id;
          currentParentId = folder.id;
        }
      }

      pathToFolderId[path.toLowerCase()] = currentParentId;
    }

    int importedCount = 0, skippedCount = 0, replacedCount = 0;
    List<Bookmark> importedBookmarks = [];

    for (var p in pending) {
      if (existingUrls.contains(p.url)) {
        switch (bulkAction) {
          case BulkDuplicateAction.skipAll:
            skippedCount++;
            continue;
          case BulkDuplicateAction.replaceAll:
            final existing = await dbHelper.findBookmarksByUrl(p.url);
            for (var b in existing) {
              await dbHelper.deleteBookmark(b.id!);
            }
            replacedCount++;
            break;
          case BulkDuplicateAction.keepAll:
          case BulkDuplicateAction.askEach:
            break;
        }
      }

      int? folderId;
      if (p.folderName != null && p.folderName!.isNotEmpty) {
        folderId = pathToFolderId[p.folderName!.toLowerCase()];
      }

      final bm = Bookmark(
        url: p.url,
        title: p.title,
        description: p.description ?? '',
        imageUrl: '',
        folderId: folderId,
        createdAt: p.createdAt ?? now,
        lastModified: now,
        tags: p.tags ?? [],
      );

      final created = await dbHelper.createBookmark(bm);
      importedBookmarks.add(created);
      importedCount++;
    }

    if (context.mounted) {
      String msg = 'Imported $importedCount bookmarks';
      if (replacedCount > 0) msg += ', replaced $replacedCount';
      if (skippedCount > 0) msg += ', skipped $skippedCount duplicates';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

      // Reload data immediately so bookmarks appear on homepage
      Provider.of<BookmarkProvider>(context, listen: false).loadData();
    }

    // Enrich with Gemini batch — only if API key is set
    final apiKey = await GeminiService.getApiKey();
    if (apiKey == null || apiKey.isEmpty) return;

    final toEnrich = importedBookmarks.where((bm) {
      final hasTitle = bm.title.isNotEmpty && bm.title != bm.url;
      final hasDesc = bm.description.isNotEmpty;
      final hasTags = bm.tags.isNotEmpty;
      if (hasTitle && hasDesc && hasTags) return false;
      return true;
    }).toList();

    if (toEnrich.isNotEmpty && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('🤖 Enriching ${toEnrich.length} bookmarks with AI...'),
          duration: const Duration(seconds: 4),
        ),
      );

      try {
        final items = toEnrich
            .map((bm) => (url: bm.url, title: bm.title as String?))
            .toList();
        final results = await GeminiService.batchAnalyze(items);

        int enrichedCount = 0;
        final dbHelper = DatabaseHelper.instance;
        for (int i = 0; i < toEnrich.length; i++) {
          final result = results[i];
          if (result == null) continue;
          final bm = toEnrich[i];
          final enriched = bm.copyWith(
            title: bm.title.isEmpty || bm.title == bm.url
                ? result.title
                : bm.title,
            description: bm.description.isEmpty
                ? result.description
                : bm.description,
            tags: bm.tags.isEmpty
                ? result.tags.map((t) => t.trim().toLowerCase()).toList()
                : bm.tags,
          );
          await dbHelper.updateBookmark(enriched);
          enrichedCount++;
          debugPrint(
            "Enriched #${i + 1}: ${enriched.title} (id: ${enriched.id})",
          );
        }
        debugPrint("Total enriched: $enrichedCount/${toEnrich.length}");

        if (context.mounted && enrichedCount > 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✨ AI enriched $enrichedCount bookmarks'),
              duration: const Duration(seconds: 3),
            ),
          );
          Provider.of<BookmarkProvider>(context, listen: false).loadData();
        }
      } catch (e) {
        debugPrint("Gemini batch enrichment error: $e");
      }
    }
  }
}

class _PendingBookmark {
  final String url;
  final String title;
  final String? description;
  final String? folderName;
  final String? createdAt;
  final List<String>? tags;

  _PendingBookmark({
    required this.url,
    required this.title,
    this.description,
    this.folderName,
    this.createdAt,
    this.tags,
  });
}
