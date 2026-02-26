import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/bookmark.dart';

enum ViewMode { grid, list }

class BookmarkCard extends StatelessWidget {
  final Bookmark bookmark;
  final ViewMode viewMode;
  final VoidCallback onDelete;
  final VoidCallback onEdit;

  const BookmarkCard({
    super.key,
    required this.bookmark,
    required this.viewMode,
    required this.onDelete,
    required this.onEdit,
  });

  void _launchURL(BuildContext context, String rawUrl) async {
    String safeUrl = rawUrl.startsWith('http') ? rawUrl : 'https://$rawUrl';
    final Uri uri = Uri.tryParse(safeUrl) ?? Uri();
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not launch $rawUrl')));
      }
    }
  }

  String _getDomain(String url) {
    String safeUrl = url.startsWith('http') ? url : 'https://$url';
    try {
      final uri = Uri.parse(safeUrl);
      return uri.host.replaceFirst('www.', '');
    } catch (_) {
      return url;
    }
  }

  String _getThumbnailUrl(String rawUrl) {
    String safeUrl = rawUrl.startsWith('http') ? rawUrl : 'https://$rawUrl';
    return 'https://image.thum.io/get/width/400/$safeUrl';
  }

  void _showMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit'),
              onTap: () {
                Navigator.pop(ctx);
                onEdit();
              },
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: const Text('Delete', style: TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.pop(ctx);
                onDelete();
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFavicon(String domain, {double size = 28}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
        color: Colors.white.withValues(alpha: 0.2),
      ),
      padding: const EdgeInsets.all(2),
      child: ClipOval(
        child: Image.network(
          'https://www.google.com/s2/favicons?domain=$domain&sz=64',
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) =>
              Icon(Icons.link, size: size * 0.55, color: Colors.white70),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final domain = _getDomain(bookmark.url);
    final isList = viewMode == ViewMode.list;

    if (isList) {
      return _buildListCard(context, domain);
    } else {
      return _buildGridCard(context, domain);
    }
  }

  Widget _buildListCard(BuildContext context, String domain) {
    final dateStr = bookmark.createdAt.split('T').first;
    final theme = Theme.of(context);
    final thumbnailUrl = _getThumbnailUrl(bookmark.url);

    return GestureDetector(
      onTap: () => _launchURL(context, bookmark.url),
      child: Card(
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: Image.network(
                thumbnailUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    Container(color: theme.colorScheme.surface),
              ),
            ),
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Colors.black.withValues(alpha: 0.85),
                      Colors.black.withValues(alpha: 0.70),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10.0),
              child: Row(
                children: [
                  _buildFavicon(domain, size: 34),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          bookmark.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            color: Colors.white,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                domain,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.blue.shade200,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              dateStr,
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.grey.shade400,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 32,
                    height: 32,
                    child: IconButton(
                      icon: const Icon(Icons.more_vert, size: 18),
                      color: Colors.grey.shade400,
                      padding: EdgeInsets.zero,
                      onPressed: () => _showMenu(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGridCard(BuildContext context, String domain) {
    final validTags = bookmark.tags.where((t) => t.trim().isNotEmpty).toList();
    final dateStr = bookmark.createdAt.split('T').first;
    final theme = Theme.of(context);
    final thumbnailUrl = _getThumbnailUrl(bookmark.url);

    return GestureDetector(
      onTap: () => _launchURL(context, bookmark.url),
      child: Card(
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              thumbnailUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  Container(color: theme.colorScheme.surface),
            ),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.50),
                    Colors.black.withValues(alpha: 0.88),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header row
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildFavicon(domain, size: 26),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              bookmark.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                                height: 1.2,
                                color: Colors.white,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 1),
                            Text(
                              domain,
                              style: TextStyle(
                                fontSize: 9,
                                color: Colors.blue.shade200,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () => _showMenu(context),
                        child: Padding(
                          padding: const EdgeInsets.only(left: 2),
                          child: Icon(
                            Icons.more_vert,
                            size: 16,
                            color: Colors.grey.shade400,
                          ),
                        ),
                      ),
                    ],
                  ),

                  if (bookmark.description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      bookmark.description,
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.grey.shade300,
                        height: 1.2,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],

                  const Spacer(),

                  // Tags + date footer
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            ...validTags
                                .take(2)
                                .map<Widget>(
                                  (tag) => Flexible(
                                    child: Padding(
                                      padding: const EdgeInsets.only(right: 3),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 5,
                                          vertical: 1,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(
                                            alpha: 0.15,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: Text(
                                          '#$tag',
                                          style: TextStyle(
                                            fontSize: 8,
                                            fontWeight: FontWeight.w500,
                                            color: Colors.blue.shade200,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            if (validTags.length > 2)
                              Text(
                                '+${validTags.length - 2}',
                                style: TextStyle(
                                  fontSize: 8,
                                  color: Colors.grey.shade400,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        dateStr,
                        style: TextStyle(
                          fontSize: 8,
                          color: Colors.grey.shade400,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
