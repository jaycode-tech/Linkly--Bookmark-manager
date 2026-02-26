import 'package:flutter/material.dart';

/// Result of a duplicate URL dialog
enum DuplicateAction { replace, keepBoth, skip }

/// For bulk import: remembers the user's "apply to all" choice
enum BulkDuplicateAction { replaceAll, keepAll, skipAll, askEach }

class DuplicateDialog {
  /// Show a dialog for a single duplicate URL.
  /// Returns the user's chosen action.
  static Future<DuplicateAction?> show(
    BuildContext context,
    String url, {
    int existingCount = 1,
  }) async {
    final cs = Theme.of(context).colorScheme;

    return showDialog<DuplicateAction>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.content_copy, color: cs.tertiary),
        title: const Text('Duplicate Found'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'This URL already exists ($existingCount bookmark${existingCount > 1 ? 's' : ''}):',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                url,
                style: TextStyle(
                  fontSize: 12,
                  color: cs.primary,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, DuplicateAction.skip),
            child: const Text('Skip'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(ctx, DuplicateAction.keepBoth),
            child: const Text('Keep Both'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, DuplicateAction.replace),
            child: const Text('Replace'),
          ),
        ],
      ),
    );
  }

  /// Show a bulk dialog during import when duplicates are found.
  /// Returns the bulk action to apply.
  static Future<BulkDuplicateAction?> showBulk(
    BuildContext context,
    int duplicateCount,
  ) async {
    final cs = Theme.of(context).colorScheme;

    return showDialog<BulkDuplicateAction>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.library_add_check_outlined, color: cs.tertiary),
        title: const Text('Duplicates Detected'),
        content: Text(
          'Found $duplicateCount bookmark${duplicateCount > 1 ? 's' : ''} that already exist. What would you like to do?',
          style: TextStyle(color: cs.onSurfaceVariant),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, BulkDuplicateAction.skipAll),
            child: const Text('Skip All'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(ctx, BulkDuplicateAction.keepAll),
            child: const Text('Keep Both'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, BulkDuplicateAction.replaceAll),
            child: const Text('Replace All'),
          ),
        ],
      ),
    );
  }
}
