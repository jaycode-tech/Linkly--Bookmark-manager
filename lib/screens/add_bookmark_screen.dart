import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/bookmark_provider.dart';
import '../models/folder.dart';
import '../models/bookmark.dart';
import '../services/gemini_service.dart';
import '../database/database_helper.dart';
import '../widgets/duplicate_dialog.dart';

class AddBookmarkScreen extends StatefulWidget {
  final Bookmark? bookmark;

  const AddBookmarkScreen({super.key, this.bookmark});

  @override
  State<AddBookmarkScreen> createState() => _AddBookmarkScreenState();
}

class _AddBookmarkScreenState extends State<AddBookmarkScreen> {
  final _formKey = GlobalKey<FormState>();
  final _urlController = TextEditingController();
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _tagController = TextEditingController();

  int? _selectedFolderId;
  List<String> _tags = [];
  bool _isAnalyzing = false;

  @override
  void initState() {
    super.initState();
    if (widget.bookmark != null) {
      _urlController.text = widget.bookmark!.url;
      _titleController.text = widget.bookmark!.title;
      _descController.text = widget.bookmark!.description;
      _selectedFolderId = widget.bookmark!.folderId;
      _tags = List.from(widget.bookmark!.tags);
    }
  }

  @override
  void dispose() {
    _urlController.dispose();
    _titleController.dispose();
    _descController.dispose();
    _tagController.dispose();
    super.dispose();
  }

  void _addTag(String tag) {
    tag = tag.trim().toLowerCase();
    if (tag.isNotEmpty && !_tags.contains(tag)) {
      setState(() {
        _tags.add(tag);
        _tagController.clear();
      });
    }
  }

  void _removeTag(String tag) {
    setState(() {
      _tags.remove(tag);
    });
  }

  Future<void> _analyzeWithAI() async {
    final url = _urlController.text.trim();
    if (url.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please enter a URL first')));
      return;
    }

    setState(() => _isAnalyzing = true);

    try {
      final result = await GeminiService.analyzeBookmark(
        url,
        userTitle: _titleController.text,
      );
      if (result == null) throw Exception('No response from Gemini API');

      if (mounted) {
        setState(() {
          _titleController.text = result.title;
          _descController.text = result.description;

          for (var tag in result.tags) {
            final lowerTag = tag.trim().toLowerCase();
            if (lowerTag.isNotEmpty && !_tags.contains(lowerTag)) {
              _tags.add(lowerTag);
            }
          }

          if (result.category.isNotEmpty) {
            final provider = Provider.of<BookmarkProvider>(
              context,
              listen: false,
            );
            final lowercaseCategory = result.category.toLowerCase();
            try {
              final folder = provider.folders.firstWhere(
                (f) => f.name.toLowerCase() == lowercaseCategory,
              );
              _selectedFolderId = folder.id;
            } catch (_) {}
          }
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('AI Analysis failed: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _isAnalyzing = false);
      }
    }
  }

  void _saveBookmark() async {
    if (_formKey.currentState!.validate()) {
      final provider = Provider.of<BookmarkProvider>(context, listen: false);

      if (widget.bookmark != null) {
        // Editing an existing bookmark — just update
        final updated = widget.bookmark!.copyWith(
          url: _urlController.text.trim(),
          title: _titleController.text.trim(),
          description: _descController.text.trim(),
          folderId: _selectedFolderId,
          tags: _tags,
        );
        await provider.updateBookmark(updated);
      } else {
        // Creating new — check for duplicate URL
        final url = _urlController.text.trim();
        final existing = await DatabaseHelper.instance.findBookmarksByUrl(url);

        if (existing.isNotEmpty && mounted) {
          final action = await DuplicateDialog.show(
            context,
            url,
            existingCount: existing.length,
          );

          if (action == null || action == DuplicateAction.skip) return;

          if (action == DuplicateAction.replace) {
            for (var b in existing) {
              await provider.deleteBookmark(b.id!);
            }
          }
        }

        await provider.addBookmark(
          url: url,
          title: _titleController.text.trim(),
          description: _descController.text.trim(),
          folderId: _selectedFolderId,
          tags: _tags,
        );

        // Auto-enrich with Gemini if description/tags are empty and user didn't manually analyze
        if (_descController.text.trim().isEmpty || _tags.isEmpty) {
          _autoEnrichLast(provider, url);
        }
      }

      if (mounted) {
        Navigator.pop(context);
      }
    }
  }

  /// Fire-and-forget Gemini enrichment for the just-created bookmark
  void _autoEnrichLast(BookmarkProvider provider, String url) async {
    try {
      final apiKey = await GeminiService.getApiKey();
      if (apiKey == null || apiKey.isEmpty) return;

      final bookmarks = await DatabaseHelper.instance.findBookmarksByUrl(url);
      if (bookmarks.isEmpty) return;
      final bm = bookmarks.last; // the one we just created

      final result = await GeminiService.analyzeBookmark(
        bm.url,
        userTitle: bm.title,
      );
      if (result == null) return;

      final enriched = bm.copyWith(
        title: bm.title.isEmpty || bm.title == bm.url ? result.title : bm.title,
        description: bm.description.isEmpty
            ? result.description
            : bm.description,
        tags: bm.tags.isEmpty
            ? result.tags.map((t) => t.trim().toLowerCase()).toList()
            : bm.tags,
      );

      await DatabaseHelper.instance.updateBookmark(enriched);
      provider.loadData(); // refresh UI
    } catch (_) {
      // Silently ignore — no API key or service error
    }
  }

  @override
  Widget build(BuildContext context) {
    final folders = Provider.of<BookmarkProvider>(context).folders;
    final isEditing = widget.bookmark != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Bookmark' : 'New Bookmark'),
        elevation: 0,
        backgroundColor: Colors.transparent,
        actions: [
          TextButton(
            onPressed: _isAnalyzing ? null : _saveBookmark,
            child: const Text(
              'Save',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _isAnalyzing
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Gemini is analyzing this link...'),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _urlController,
                            decoration: InputDecoration(
                              labelText: 'URL',
                              hintText: 'https://example.com',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              prefixIcon: const Icon(Icons.link),
                            ),
                            keyboardType: TextInputType.url,
                            validator: (value) =>
                                (value == null || value.isEmpty)
                                ? 'Please enter a URL'
                                : null,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          height:
                              56, // Match standard Material input height loosely
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Colors.purple, Colors.deepPurple],
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: IconButton(
                            icon: const Icon(
                              Icons.auto_awesome,
                              color: Colors.white,
                            ),
                            tooltip: 'AI Analyze',
                            onPressed: _analyzeWithAI,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _titleController,
                      decoration: InputDecoration(
                        labelText: 'Title',
                        hintText: 'My Awesome Site',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _descController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: 'Description',
                        hintText: 'Optional description...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    DropdownButtonFormField<int>(
                      decoration: InputDecoration(
                        labelText: 'Folder',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        prefixIcon: const Icon(Icons.folder_outlined),
                      ),
                      initialValue: _selectedFolderId,
                      items: [
                        const DropdownMenuItem<int>(
                          value: null,
                          child: Text('Uncategorized'),
                        ),
                        ...folders.map((Folder folder) {
                          return DropdownMenuItem<int>(
                            value: folder.id,
                            child: Text(folder.name),
                          );
                        }),
                      ],
                      onChanged: (int? newValue) =>
                          setState(() => _selectedFolderId = newValue),
                    ),
                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _tagController,
                      decoration: InputDecoration(
                        labelText: 'Add Tag',
                        hintText: 'Press enter or comma to add',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        prefixIcon: const Icon(Icons.tag),
                      ),
                      onFieldSubmitted: _addTag,
                      onChanged: (val) {
                        if (val.endsWith(',') || val.endsWith(' ')) {
                          _addTag(val.substring(0, val.length - 1));
                        }
                      },
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8.0,
                      runSpacing: 4.0,
                      children: _tags
                          .map(
                            (tag) => Chip(
                              label: Text(
                                tag,
                                style: const TextStyle(fontSize: 12),
                              ),
                              onDeleted: () => _removeTag(tag),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
