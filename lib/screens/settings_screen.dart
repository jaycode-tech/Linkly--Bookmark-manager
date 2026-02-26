import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/theme_provider.dart';
import '../providers/bookmark_provider.dart';
import '../models/folder.dart';
import '../database/database_helper.dart';
import '../utils/import_export_helper.dart';
import '../services/gemini_service.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final bookmarkProvider = Provider.of<BookmarkProvider>(
      context,
      listen: false,
    );
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          // Appearance
          _sectionHeader(context, 'Appearance'),
          Card(
            child: Column(
              children: [
                _buildThemeOption(
                  context,
                  themeProvider,
                  'System Default',
                  ThemeMode.system,
                  Icons.brightness_auto_outlined,
                  isTop: true,
                ),
                _buildThemeOption(
                  context,
                  themeProvider,
                  'Light',
                  ThemeMode.light,
                  Icons.light_mode_outlined,
                ),
                _buildThemeOption(
                  context,
                  themeProvider,
                  'Dark',
                  ThemeMode.dark,
                  Icons.dark_mode_outlined,
                  isBottom: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // AI Integration
          _sectionHeader(context, 'AI Integration'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.smart_toy_outlined, color: cs.tertiary),
                  title: const Text('Gemini API Key'),
                  subtitle: Text(
                    'Required for auto-analyzing bookmarks',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: cs.onSurfaceVariant,
                  ),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(20),
                    ),
                  ),
                  onTap: () => _showApiKeyDialog(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.model_training, color: cs.tertiary),
                  title: const Text('Model'),
                  subtitle: FutureBuilder<String>(
                    future: GeminiService.getModel(),
                    builder: (context, snapshot) {
                      return Text(
                        snapshot.data ?? 'gemini-2.5-flash-lite',
                        style: TextStyle(
                          color: cs.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      );
                    },
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: cs.onSurfaceVariant,
                  ),
                  onTap: () => _showModelPicker(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.auto_fix_high, color: cs.tertiary),
                  title: const Text('Re-enrich with AI'),
                  subtitle: Builder(
                    builder: (context) {
                      final unenriched = bookmarkProvider.bookmarks
                          .where((b) => b.description.isEmpty || b.tags.isEmpty)
                          .length;
                      return Text(
                        unenriched > 0
                            ? '$unenriched bookmarks need enrichment'
                            : 'All bookmarks are enriched',
                        style: TextStyle(
                          color: cs.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      );
                    },
                  ),
                  trailing: Icon(Icons.play_arrow_rounded, color: cs.tertiary),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(20),
                    ),
                  ),
                  onTap: () => _reEnrichBookmarks(context, bookmarkProvider),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Data Management
          _sectionHeader(context, 'Data Management'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    Icons.file_download_outlined,
                    color: cs.primary,
                  ),
                  title: const Text('Import Bookmarks'),
                  subtitle: Text(
                    'HTML or JSON',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: cs.onSurfaceVariant,
                  ),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(20),
                    ),
                  ),
                  onTap: () async {
                    await ImportExportHelper.importBookmarks(context);
                    if (context.mounted) {
                      Provider.of<BookmarkProvider>(
                        context,
                        listen: false,
                      ).loadData();
                    }
                  },
                ),
                Divider(height: 1, indent: 56, color: cs.outlineVariant),
                ListTile(
                  leading: Icon(Icons.file_upload_outlined, color: cs.primary),
                  title: const Text('Export Bookmarks'),
                  subtitle: Text(
                    'HTML or JSON',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: cs.onSurfaceVariant,
                  ),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(20),
                    ),
                  ),
                  onTap: () async {
                    if (context.mounted) {
                      final bookmarks = Provider.of<BookmarkProvider>(
                        context,
                        listen: false,
                      ).bookmarks;
                      await ImportExportHelper.exportBookmarks(
                        context,
                        bookmarks,
                      );
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Folders
          _sectionHeader(context, 'Folders'),
          Card(
            child: ListTile(
              leading: Icon(Icons.folder_outlined, color: cs.secondary),
              title: const Text('Manage Folders'),
              subtitle: Text(
                'Add, edit, or remove folders',
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
              ),
              trailing: Icon(Icons.chevron_right, color: cs.onSurfaceVariant),
              onTap: () => _showFolderManager(context, bookmarkProvider),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _sectionHeader(BuildContext context, String title) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: cs.primary,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildThemeOption(
    BuildContext context,
    ThemeProvider themeProvider,
    String label,
    ThemeMode mode,
    IconData icon, {
    bool isTop = false,
    bool isBottom = false,
  }) {
    final cs = Theme.of(context).colorScheme;
    final isSelected = themeProvider.themeMode == mode;

    return ListTile(
      leading: Icon(icon, color: isSelected ? cs.primary : cs.onSurfaceVariant),
      title: Text(label),
      trailing: isSelected ? Icon(Icons.check_circle, color: cs.primary) : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: isTop ? const Radius.circular(20) : Radius.zero,
          bottom: isBottom ? const Radius.circular(20) : Radius.zero,
        ),
      ),
      onTap: () => themeProvider.toggleTheme(mode),
    );
  }

  void _showFolderManager(BuildContext context, BookmarkProvider provider) {
    final cs = Theme.of(context).colorScheme;
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          icon: Icon(Icons.folder_outlined, color: cs.primary),
          title: const Text('Manage Folders'),
          content: SizedBox(
            width: double.maxFinite,
            child: Consumer<BookmarkProvider>(
              builder: (context, ref, child) {
                if (ref.folders.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: Text(
                        'No folders yet',
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                    ),
                  );
                }

                // Build flat list with depth for tree display
                final List<(Folder, int)> flatTree = [];
                void buildTree(int? parentId, int depth) {
                  final children =
                      ref.folders.where((f) => f.parentId == parentId).toList()
                        ..sort((a, b) => a.name.compareTo(b.name));
                  for (var folder in children) {
                    flatTree.add((folder, depth));
                    buildTree(folder.id, depth + 1);
                  }
                }

                buildTree(null, 0);

                return ListView.builder(
                  shrinkWrap: true,
                  itemCount: flatTree.length,
                  itemBuilder: (context, index) {
                    final (folder, depth) = flatTree[index];
                    final hasChildren = ref.folders.any(
                      (f) => f.parentId == folder.id,
                    );
                    return Padding(
                      padding: EdgeInsets.only(left: depth * 24.0),
                      child: ListTile(
                        leading: Icon(
                          hasChildren ? Icons.folder_open : Icons.folder,
                          color: cs.primary,
                          size: depth > 0 ? 20 : 24,
                        ),
                        title: Text(
                          folder.name,
                          style: TextStyle(fontSize: depth > 0 ? 13 : 15),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: Icon(
                                Icons.create_new_folder_outlined,
                                color: cs.primary,
                                size: 20,
                              ),
                              tooltip: 'Add Subfolder',
                              onPressed: () {
                                Navigator.pop(context);
                                _showAddFolderDialog(
                                  context,
                                  provider,
                                  parentId: folder.id,
                                  parentName: folder.name,
                                );
                              },
                            ),
                            IconButton(
                              icon: Icon(
                                Icons.delete_outline,
                                color: cs.error,
                                size: 20,
                              ),
                              tooltip: 'Delete',
                              onPressed: () =>
                                  provider.deleteFolder(folder.id!),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
            FilledButton.tonalIcon(
              onPressed: () {
                Navigator.pop(context);
                _showAddFolderDialog(context, provider);
              },
              icon: const Icon(Icons.add),
              label: const Text('Add Folder'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _reEnrichBookmarks(
    BuildContext context,
    BookmarkProvider provider,
  ) async {
    final apiKey = await GeminiService.getApiKey();
    if (apiKey == null || apiKey.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Set your Gemini API key first'),
            duration: Duration(seconds: 3),
          ),
        );
      }
      return;
    }

    final toEnrich = provider.bookmarks
        .where((b) => b.description.isEmpty || b.tags.isEmpty)
        .toList();
    if (toEnrich.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('All bookmarks are already enriched ✨'),
            duration: Duration(seconds: 3),
          ),
        );
      }
      return;
    }

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('🤖 Enriching ${toEnrich.length} bookmarks with AI...'),
          duration: const Duration(seconds: 4),
        ),
      );
    }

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
      }

      if (context.mounted) {
        provider.loadData();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✨ AI enriched $enrichedCount bookmarks'),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      debugPrint("Re-enrich error: $e");
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Enrichment failed: $e'),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  void _showAddFolderDialog(
    BuildContext context,
    BookmarkProvider provider, {
    int? parentId,
    String? parentName,
  }) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          icon: Icon(
            Icons.create_new_folder_outlined,
            color: Theme.of(context).colorScheme.primary,
          ),
          title: Text(
            parentName != null
                ? 'New Subfolder in "$parentName"'
                : 'New Folder',
          ),
          content: TextField(
            controller: controller,
            decoration: InputDecoration(
              hintText: 'Folder Name',
              prefixIcon: const Icon(Icons.folder_outlined),
              helperText: parentName != null
                  ? 'This will be inside "$parentName"'
                  : null,
            ),
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (controller.text.isNotEmpty) {
                  provider.addFolder(controller.text, parentId: parentId);
                }
                Navigator.pop(context);
              },
              child: const Text('Create'),
            ),
          ],
        );
      },
    );
  }

  void _showApiKeyDialog(BuildContext context) async {
    final currentKey = await GeminiService.getApiKey();
    final controller = TextEditingController(text: currentKey ?? '');

    if (context.mounted) {
      showDialog(
        context: context,
        builder: (context) {
          return AlertDialog(
            icon: Icon(
              Icons.key_outlined,
              color: Theme.of(context).colorScheme.tertiary,
            ),
            title: const Text('Gemini API Key'),
            content: TextField(
              controller: controller,
              decoration: const InputDecoration(
                hintText: 'Enter your API Key',
                helperText: 'Get it from Google AI Studio',
                prefixIcon: Icon(Icons.vpn_key_outlined),
              ),
              obscureText: true,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () async {
                  await GeminiService.saveApiKey(controller.text.trim());
                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('API Key saved!')),
                    );
                  }
                },
                child: const Text('Save'),
              ),
            ],
          );
        },
      );
    }
  }

  void _showModelPicker(BuildContext context) async {
    final cs = Theme.of(context).colorScheme;

    // Show loading dialog while fetching models
    if (!context.mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final models = await GeminiService.fetchAvailableModels();
      final currentModel = await GeminiService.getModel();

      if (!context.mounted) return;
      Navigator.pop(context); // dismiss loading spinner

      if (models.isEmpty) {
        _showErrorPopup(context, 'No models available for your API key.');
        return;
      }

      if (!context.mounted) return;
      showDialog(
        context: context,
        builder: (ctx) {
          String selected = currentModel;
          return StatefulBuilder(
            builder: (ctx, setDialogState) {
              return AlertDialog(
                icon: Icon(Icons.model_training, color: cs.tertiary),
                title: const Text('Select Model'),
                content: SizedBox(
                  width: double.maxFinite,
                  height: 320,
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: models.length,
                    itemBuilder: (ctx, index) {
                      final model = models[index];
                      final isSelected = model == selected;
                      return ListTile(
                        dense: true,
                        title: Text(
                          model,
                          style: TextStyle(
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.normal,
                            color: isSelected ? cs.primary : cs.onSurface,
                          ),
                        ),
                        trailing: isSelected
                            ? Icon(Icons.check_circle, color: cs.primary)
                            : null,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        selectedTileColor: cs.primaryContainer,
                        selected: isSelected,
                        onTap: () {
                          setDialogState(() => selected = model);
                        },
                      );
                    },
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () async {
                      await GeminiService.saveModel(selected);
                      if (ctx.mounted) {
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(content: Text('Model set to: $selected')),
                        );
                      }
                    },
                    child: const Text('Save'),
                  ),
                ],
              );
            },
          );
        },
      );
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context); // dismiss loading spinner
        _showErrorPopup(context, e.toString());
      }
    }
  }

  void _showErrorPopup(BuildContext context, String message) {
    final cs = Theme.of(context).colorScheme;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.error_outline, color: cs.error),
        title: const Text('Error'),
        content: Text(message),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}
