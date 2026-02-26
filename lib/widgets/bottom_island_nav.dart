import 'package:flutter/material.dart';

class BottomIslandNav extends StatefulWidget {
  final bool isVisible;
  final bool isSearchOpen;
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onSearchToggle;
  final VoidCallback onSearchClose;
  final VoidCallback onSettingsTap;
  final VoidCallback onAddTap;

  const BottomIslandNav({
    super.key,
    required this.isVisible,
    required this.isSearchOpen,
    required this.searchQuery,
    required this.onSearchChanged,
    required this.onSearchToggle,
    required this.onSearchClose,
    required this.onSettingsTap,
    required this.onAddTap,
  });

  @override
  State<BottomIslandNav> createState() => _BottomIslandNavState();
}

class _BottomIslandNavState extends State<BottomIslandNav> {
  final FocusNode _searchFocusNode = FocusNode();

  @override
  void didUpdateWidget(covariant BottomIslandNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSearchOpen && !oldWidget.isSearchOpen) {
      _searchFocusNode.requestFocus();
    } else if (!widget.isSearchOpen && oldWidget.isSearchOpen) {
      _searchFocusNode.unfocus();
    }
  }

  @override
  void dispose() {
    _searchFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return AnimatedPositioned(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOutBack,
      bottom: widget.isVisible ? 32.0 : -100.0,
      left: 0,
      right: 0,
      child: Center(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: cs.surfaceContainer,
            borderRadius: BorderRadius.circular(40),
            border: Border.all(color: cs.outlineVariant, width: 1),
            boxShadow: [
              BoxShadow(
                color: cs.shadow.withValues(alpha: 0.2),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Settings
              _buildIconButton(
                icon: Icons.settings_outlined,
                onTap: widget.onSettingsTap,
                tooltip: 'Settings',
              ),
              const SizedBox(width: 6),

              // Search
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
                width: widget.isSearchOpen ? 240.0 : 52.0,
                height: 52.0,
                decoration: BoxDecoration(
                  color: widget.isSearchOpen
                      ? cs.surfaceContainerHighest
                      : cs.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(26),
                ),
                child: widget.isSearchOpen
                    ? Row(
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(
                              left: 14.0,
                              right: 6.0,
                            ),
                            child: Icon(
                              Icons.search,
                              color: cs.onSurfaceVariant,
                              size: 20,
                            ),
                          ),
                          Expanded(
                            child: TextField(
                              focusNode: _searchFocusNode,
                              style: TextStyle(color: cs.onSurface),
                              decoration: InputDecoration(
                                hintText: 'Search...',
                                hintStyle: TextStyle(
                                  color: cs.onSurfaceVariant,
                                ),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                              ),
                              onChanged: widget.onSearchChanged,
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.close,
                              size: 20,
                              color: cs.onSurfaceVariant,
                            ),
                            onPressed: widget.onSearchClose,
                          ),
                        ],
                      )
                    : InkWell(
                        onTap: widget.onSearchToggle,
                        borderRadius: BorderRadius.circular(26),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Icon(Icons.search, size: 26, color: cs.primary),
                            if (widget.searchQuery.isNotEmpty)
                              Positioned(
                                top: 10,
                                right: 10,
                                child: Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: cs.tertiary,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: cs.surfaceContainer,
                                      width: 2,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
              ),
              const SizedBox(width: 6),

              // Add Bookmark
              _buildPrimaryButton(
                icon: Icons.add,
                onTap: widget.onAddTap,
                tooltip: 'Add Bookmark',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildIconButton({
    required IconData icon,
    required VoidCallback onTap,
    required String tooltip,
  }) {
    final cs = Theme.of(context).colorScheme;

    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16)),
          child: Icon(icon, size: 26, color: cs.onSurfaceVariant),
        ),
      ),
    );
  }

  Widget _buildPrimaryButton({
    required IconData icon,
    required VoidCallback onTap,
    required String tooltip,
  }) {
    final cs = Theme.of(context).colorScheme;

    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: cs.primaryContainer,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(icon, size: 26, color: cs.onPrimaryContainer),
        ),
      ),
    );
  }
}
