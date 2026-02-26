import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import '../providers/bookmark_provider.dart';
import '../providers/theme_provider.dart';
import '../models/bookmark.dart';
import '../models/folder.dart';
import '../widgets/bookmark_card.dart';
import '../widgets/bottom_island_nav.dart';
import '../database/database_helper.dart';
import '../widgets/duplicate_dialog.dart';
import 'add_bookmark_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ScrollController _scrollController = ScrollController();
  late StreamSubscription _intentDataStreamSubscription;

  ViewMode _viewMode = ViewMode.grid;
  bool _groupByFolder = true;
  SortOption _currentSort = SortOption.lastModified;
  final Set<String> _collapsedFolders = {};

  bool _isIslandVisible = true;
  double _lastScrollOffset = 0;

  bool _isSearchOpen = false;
  String _searchQuery = '';

  bool _showScrollButton = false;
  bool _isScrollingDown = true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _initSharingIntentListener();
  }

  void _initSharingIntentListener() {
    // For sharing coming from outside the app while the app is in the memory
    _intentDataStreamSubscription = ReceiveSharingIntent.instance.getMediaStream().listen((List<SharedMediaFile> value) {
      if (value.isNotEmpty) {
        debugPrint("Share Event Received (Memory): \${value.map((f) => f.toMap()).toList()}");
        for (var file in value) {
           _handleSharedText(file.path);
        }
      }
    }, onError: (err) {
      debugPrint("getIntentDataStream error: \$err");
    });

    // For sharing coming from outside the app while the app is closed
    ReceiveSharingIntent.instance.getInitialMedia().then((List<SharedMediaFile> value) {
      if (value.isNotEmpty) {
        debugPrint("Share Event Received (Closed): \${value.map((f) => f.toMap()).toList()}");
        for (var file in value) {
           _handleSharedText(file.path);
        }
        // Tell the library that we are done processing the intent.
        ReceiveSharingIntent.instance.reset();
      }
    });
  }

  void _handleSharedText(String text) async {
    if (text.isEmpty) return;

    // Simple regex to find URLs in text. It handles 'http://', 'https://' and simple 'www.' or domain strings.
    RegExp urlRegex = RegExp(
      r"(https?:\/\/[^\s]+)|([-a-zA-Z0-9@:%._\+~#=]{1,256}\.[a-zA-Z0-9()]{1,6}\b([-a-zA-Z0-9()@:%_\+.~#?&//=]*))",
      caseSensitive: false,
    );
    
    final match = urlRegex.firstMatch(text);
    if (match != null) {
      String url = match.group(0)!;
      if (!url.startsWith('http://') && !url.startsWith('https://')) {
          url = 'https://$url'; // Always prefix with https if missing
      }

      // Check for duplicates
      final existing = await DatabaseHelper.instance.findBookmarksByUrl(url);
      if (existing.isNotEmpty && mounted) {
        final action = await DuplicateDialog.show(
          context,
          url,
          existingCount: existing.length,
        );

        if (action == null || action == DuplicateAction.skip) return;

        if (action == DuplicateAction.replace) {
          final provider = Provider.of<BookmarkProvider>(context, listen: false);
          for (var b in existing) {
            await provider.deleteBookmark(b.id!);
          }
        }
      }

      if (!mounted) return;

      // Show processing snackbar
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Adding shared bookmark: \$url...'),
          duration: const Duration(seconds: 2),
        ),
      );

      // Trigger bookmark saving
      Provider.of<BookmarkProvider>(context, listen: false)
          .addBookmark(url: url)
          .then((_) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).clearSnackBars();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Bookmark added successfully.'),
                backgroundColor: Colors.green,
                duration: Duration(seconds: 3),
              ),
            );
          }).catchError((error) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).clearSnackBars();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Failed to add bookmark: \$error'),
                backgroundColor: Colors.red,
                duration: const Duration(seconds: 4),
              ),
            );
          });
    } else {
       ScaffoldMessenger.of(context).showSnackBar(
         const SnackBar(
           content: Text('No valid Link/URL found in shared text.'),
           duration: Duration(seconds: 3),
         ),
       );
    }
  }

  @override
  void dispose() {
    _intentDataStreamSubscription.cancel();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    final currentOffset = _scrollController.offset;
    final maxScroll = _scrollController.position.maxScrollExtent;

    // Island visibility logic
    if ((currentOffset - _lastScrollOffset).abs() > 10) {
      if (currentOffset > _lastScrollOffset && currentOffset > 50) {
        setState(() {
          _isIslandVisible = false;
          if (_searchQuery.isEmpty) _isSearchOpen = false;
        });
      } else {
        setState(() {
          _isIslandVisible = true;
        });
      }
    }

    // Scroll button logic
    if (maxScroll > 0) {
      final delta = currentOffset - _lastScrollOffset;
      if (delta > 0) {
        setState(() {
          _isScrollingDown = true;
          _showScrollButton = true;
        });
      } else if (delta < 0) {
        setState(() {
          _isScrollingDown = false;
          _showScrollButton = currentOffset > 20;
        });
      }

      if (currentOffset >= maxScroll - 20) {
        setState(() => _showScrollButton = false);
      }
    }

    _lastScrollOffset = currentOffset;
  }

  void _scrollToTop() {
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  void _scrollToBottom() {
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  void _cycleSort() {
    setState(() {
      switch (_currentSort) {
        case SortOption.lastModified:
          _currentSort = SortOption.dateAdded;
          break;
        case SortOption.dateAdded:
          _currentSort = SortOption.alphabetical;
          break;
        case SortOption.alphabetical:
          _currentSort = SortOption.lastModified;
          break;
      }
    });
    Provider.of<BookmarkProvider>(
      context,
      listen: false,
    ).setSortOption(_currentSort);
  }

  String _getSortLabel() {
    switch (_currentSort) {
      case SortOption.lastModified:
        return 'Recent';
      case SortOption.dateAdded:
        return 'Oldest';
      case SortOption.alphabetical:
        return 'A-Z';
    }
  }

  IconData _getSortIcon() {
    switch (_currentSort) {
      case SortOption.lastModified:
        return Icons.update;
      case SortOption.dateAdded:
        return Icons.schedule;
      case SortOption.alphabetical:
        return Icons.text_rotation_none;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final themeProvider = Provider.of<ThemeProvider>(context);

    return Scaffold(
      body: Stack(
        children: [
          Consumer<BookmarkProvider>(
            builder: (context, provider, child) {
              return CustomScrollView(
                controller: _scrollController,
                physics: provider.bookmarks.isEmpty
                    ? const NeverScrollableScrollPhysics()
                    : null,
                slivers: [
                  // Sticky Header
                  SliverAppBar(
                    floating: true,
                    snap: true,
                    pinned: true,
                    elevation: 0,
                    backgroundColor: cs.surfaceContainerLowest,
                    title: const Text('Linkly'),
                    actions: [
                      IconButton(
                        icon: Icon(
                          themeProvider.themeMode == ThemeMode.dark
                              ? Icons.light_mode_outlined
                              : Icons.dark_mode_outlined,
                        ),
                        onPressed: () {
                          final newMode =
                              themeProvider.themeMode == ThemeMode.dark
                              ? ThemeMode.light
                              : ThemeMode.dark;
                          themeProvider.toggleTheme(newMode);
                        },
                      ),
                      const SizedBox(width: 8),
                    ],
                    bottom: PreferredSize(
                      preferredSize: const Size.fromHeight(52),
                      child: Consumer<BookmarkProvider>(
                        builder: (context, provider, child) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16.0,
                              vertical: 4.0,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '${provider.bookmarks.length} BOOKMARKS',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.grey.shade500,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: cs.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    children: [
                                      _buildToolbarIcon(
                                        icon: Icons.folder,
                                        isActive: _groupByFolder,
                                        onTap: () => setState(
                                          () =>
                                              _groupByFolder = !_groupByFolder,
                                        ),
                                      ),
                                      _buildToolbarIcon(
                                        icon: _getSortIcon(),
                                        isActive: false,
                                        onTap: _cycleSort,
                                        label: _getSortLabel(),
                                      ),
                                      Container(
                                        width: 1,
                                        height: 16,
                                        color: cs.outlineVariant,
                                        margin: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                        ),
                                      ),
                                      _buildToolbarIcon(
                                        icon: Icons.grid_view,
                                        isActive: _viewMode == ViewMode.grid,
                                        onTap: () => setState(
                                          () => _viewMode = ViewMode.grid,
                                        ),
                                      ),
                                      _buildToolbarIcon(
                                        icon: Icons.view_list,
                                        isActive: _viewMode == ViewMode.list,
                                        onTap: () => setState(
                                          () => _viewMode = ViewMode.list,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),

                  // Bookmarks Content
                  Consumer<BookmarkProvider>(
                    builder: (context, provider, child) {
                      if (provider.isLoading) {
                        return const SliverFillRemaining(
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }

                      if (provider.bookmarks.isEmpty) {
                        return SliverFillRemaining(
                          hasScrollBody: false,
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(24),
                                  decoration: BoxDecoration(
                                    color: theme.brightness == Brightness.dark
                                        ? Colors.grey[850]
                                        : Colors.grey[100],
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.search,
                                    size: 48,
                                    color: Colors.grey.shade400,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'No bookmarks found',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      if (_groupByFolder) {
                        // Build a flat list of folder entries with depth for tree display
                        final List<_FolderEntry> entries = [];

                        // Get bookmarks by folderId
                        final Map<int?, List<Bookmark>> bmsByFolder = {};
                        for (var b in provider.bookmarks) {
                          bmsByFolder.putIfAbsent(b.folderId, () => []).add(b);
                        }

                        // Recursive tree builder
                        void buildTree(int? parentId, int depth) {
                          final children =
                              provider.folders
                                  .where((f) => f.parentId == parentId)
                                  .toList()
                                ..sort((a, b) => a.name.compareTo(b.name));
                          for (var folder in children) {
                            // Count bookmarks in this folder + all descendants
                            int totalCount =
                                bmsByFolder[folder.id]?.length ?? 0;
                            void countDescendants(int? pid) {
                              for (var child in provider.folders.where(
                                (f) => f.parentId == pid,
                              )) {
                                totalCount +=
                                    bmsByFolder[child.id]?.length ?? 0;
                                countDescendants(child.id);
                              }
                            }

                            countDescendants(folder.id);

                            entries.add(
                              _FolderEntry(
                                folder: folder,
                                depth: depth,
                                bookmarks: bmsByFolder[folder.id] ?? [],
                                totalCount: totalCount,
                              ),
                            );

                            // Add children if not collapsed
                            if (!_collapsedFolders.contains(
                              'folder_${folder.id}',
                            )) {
                              buildTree(folder.id, depth + 1);
                            }
                          }
                        }

                        // Add "Unsorted" first (bookmarks with no folder)
                        final unsorted = bmsByFolder[null] ?? [];
                        if (unsorted.isNotEmpty) {
                          entries.insert(
                            0,
                            _FolderEntry(
                              folder: null,
                              depth: 0,
                              bookmarks: unsorted,
                              totalCount: unsorted.length,
                            ),
                          );
                        }

                        // Build tree starting from root folders (parentId = null)
                        buildTree(null, 0);

                        return SliverList(
                          delegate: SliverChildBuilderDelegate((
                            context,
                            index,
                          ) {
                            final entry = entries[index];
                            final folderId = entry.folder?.id;
                            final folderName = entry.folder?.name ?? 'Unsorted';
                            final collapseKey = folderId != null
                                ? 'folder_$folderId'
                                : 'folder_unsorted';
                            final isCollapsed = _collapsedFolders.contains(
                              collapseKey,
                            );
                            final hasChildren =
                                folderId != null &&
                                provider.folders.any(
                                  (f) => f.parentId == folderId,
                                );
                            final leftPad = 28.0 + (entry.depth * 20.0);

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                InkWell(
                                  onTap: () {
                                    setState(() {
                                      if (isCollapsed) {
                                        _collapsedFolders.remove(collapseKey);
                                      } else {
                                        _collapsedFolders.add(collapseKey);
                                      }
                                    });
                                  },
                                  child: Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      leftPad,
                                      entry.depth > 0 ? 12 : 24,
                                      16,
                                      8,
                                    ),
                                    child: Row(
                                      children: [
                                        if (hasChildren ||
                                            entry.bookmarks.isNotEmpty)
                                          AnimatedRotation(
                                            turns: isCollapsed ? -0.25 : 0,
                                            duration: const Duration(
                                              milliseconds: 200,
                                            ),
                                            child: Icon(
                                              Icons.expand_more,
                                              size: 18,
                                              color: theme.colorScheme.primary,
                                            ),
                                          )
                                        else
                                          const SizedBox(width: 18),
                                        const SizedBox(width: 4),
                                        Icon(
                                          entry.depth > 0
                                              ? Icons.folder_open_outlined
                                              : Icons.folder_outlined,
                                          size: 16,
                                          color: theme.colorScheme.primary,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            folderName.toUpperCase(),
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: entry.depth > 0
                                                  ? 11
                                                  : 13,
                                              color: entry.depth > 0
                                                  ? Colors.grey.shade500
                                                  : Colors.grey.shade700,
                                              letterSpacing: 0.5,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.grey.withValues(
                                              alpha: 0.1,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          child: Text(
                                            '${entry.totalCount}',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.grey.shade600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (!isCollapsed && entry.bookmarks.isNotEmpty)
                                  _buildGridOrList(entry.bookmarks, provider),
                              ],
                            );
                          }, childCount: entries.length),
                        );
                      } else {
                        return SliverPadding(
                          padding: const EdgeInsets.only(top: 8.0),
                          sliver: _buildSliverGridOrList(
                            provider.bookmarks,
                            provider,
                          ),
                        );
                      }
                    },
                  ),
                  const SliverToBoxAdapter(
                    child: SizedBox(height: 140),
                  ), // Increased space for Island
                ],
              );
            },
          ),

          // Scroll To Top/Bottom button
          if (_showScrollButton)
            Positioned(
              bottom: 120,
              right: 16,
              child: FloatingActionButton(
                mini: true,
                onPressed: _isScrollingDown ? _scrollToBottom : _scrollToTop,
                backgroundColor: theme.scaffoldBackgroundColor.withValues(
                  alpha: 0.9,
                ),
                foregroundColor: theme.colorScheme.primary,
                elevation: 4,
                child: Icon(
                  _isScrollingDown ? Icons.arrow_downward : Icons.arrow_upward,
                ),
              ),
            ),

          // Island Nav
          BottomIslandNav(
            isVisible: _isIslandVisible,
            isSearchOpen: _isSearchOpen,
            searchQuery: _searchQuery,
            onSearchChanged: (val) {
              setState(() => _searchQuery = val);
              Provider.of<BookmarkProvider>(
                context,
                listen: false,
              ).setSearchQuery(val);
            },
            onSearchToggle: () {
              setState(() => _isSearchOpen = true);
            },
            onSearchClose: () {
              setState(() {
                _searchQuery = '';
                _isSearchOpen = false;
              });
              Provider.of<BookmarkProvider>(
                context,
                listen: false,
              ).setSearchQuery('');
            },
            onSettingsTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
            },
            onAddTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AddBookmarkScreen()),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildToolbarIcon({
    required IconData icon,
    required bool isActive,
    required VoidCallback onTap,
    String? label,
  }) {
    final cs = Theme.of(context).colorScheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: isActive ? cs.primaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: isActive ? cs.onPrimaryContainer : cs.onSurfaceVariant,
            ),
            if (label != null) ...[
              const SizedBox(width: 3),
              Text(
                label,
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  int _getGridColumns(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return (width / 180).floor().clamp(2, 6);
  }

  Widget _buildGridOrList(List<Bookmark> bms, BookmarkProvider provider) {
    if (_viewMode == ViewMode.grid) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: GridView.builder(
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: _getGridColumns(context),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.35,
          ),
          itemCount: bms.length,
          itemBuilder: (context, index) => BookmarkCard(
            bookmark: bms[index],
            viewMode: _viewMode,
            onDelete: () => provider.deleteBookmark(bms[index].id!),
            onEdit: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AddBookmarkScreen(bookmark: bms[index]),
                ),
              );
            },
          ),
        ),
      );
    } else {
      return ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: bms.length,
        itemBuilder: (context, index) => Padding(
          padding: const EdgeInsets.only(bottom: 8.0),
          child: SizedBox(
            height: 64,
            child: BookmarkCard(
              bookmark: bms[index],
              viewMode: _viewMode,
              onDelete: () => provider.deleteBookmark(bms[index].id!),
              onEdit: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AddBookmarkScreen(bookmark: bms[index]),
                  ),
                );
              },
            ),
          ),
        ),
      );
    }
  }

  Widget _buildSliverGridOrList(List<Bookmark> bms, BookmarkProvider provider) {
    if (_viewMode == ViewMode.grid) {
      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        sliver: SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: _getGridColumns(context),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.35,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, index) => BookmarkCard(
              bookmark: bms[index],
              viewMode: _viewMode,
              onDelete: () => provider.deleteBookmark(bms[index].id!),
              onEdit: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AddBookmarkScreen(bookmark: bms[index]),
                  ),
                );
              },
            ),
            childCount: bms.length,
          ),
        ),
      );
    } else {
      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) => Padding(
              padding: const EdgeInsets.only(bottom: 8.0),
              child: SizedBox(
                height: 64,
                child: BookmarkCard(
                  bookmark: bms[index],
                  viewMode: _viewMode,
                  onDelete: () => provider.deleteBookmark(bms[index].id!),
                  onEdit: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AddBookmarkScreen(bookmark: bms[index]),
                      ),
                    );
                  },
                ),
              ),
            ),
            childCount: bms.length,
          ),
        ),
      );
    }
  }
}

class _FolderEntry {
  final Folder? folder;
  final int depth;
  final List<Bookmark> bookmarks;
  final int totalCount;

  _FolderEntry({
    required this.folder,
    required this.depth,
    required this.bookmarks,
    required this.totalCount,
  });
}
