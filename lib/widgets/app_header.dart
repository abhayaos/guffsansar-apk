import 'package:material_ui/material_ui.dart';

import '../util/app_theme.dart';
import 'nav_icons.dart';

/// Top bar: hamburger/back button + pill-shaped search field with the orange
/// logo dot. With a [controller] supplied the field is live; otherwise it
/// renders the original static pill.
///
/// Colors come from [Theme.of] so the bar reads correctly in light + dark.
class AppHeader extends StatelessWidget {
  const AppHeader({
    this.controller,
    this.focusNode,
    this.onChanged,
    this.onClear,
    this.onBack,
    super.key,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final searching = controller != null && controller!.text.trim().isNotEmpty;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final onSurface = scheme.onSurface;
    final muted = onSurface.withValues(alpha: 0.55);
    // Pill background: a touch off the bar background for contrast in both modes.
    final pillColor = scheme.surfaceContainerHighest;
    final borderColor = scheme.outline;

    return Container(
      color: theme.scaffoldBackgroundColor,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Row(
        children: [
          IconButton(
            tooltip: searching ? 'Back' : 'Menu',
            onPressed: searching ? onBack : () => Scaffold.of(context).openDrawer(),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            icon: searching
                ? Icon(Icons.arrow_back, color: onSurface, size: 26)
                : NavSvgIcon(svg: kHamburgerSvg, size: 26, color: onSurface),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 5),
              decoration: BoxDecoration(
                color: pillColor,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: borderColor, width: 1.5),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppTheme.accent,
                    ),
                    child: const Icon(
                      Icons.chat_bubble_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: controller == null
                        ? Text(
                            'Search Guff Sansar',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: muted, fontSize: 14, fontWeight: FontWeight.w400),
                          )
                        : TextField(
                            controller: controller,
                            focusNode: focusNode,
                            onChanged: onChanged,
                            textInputAction: TextInputAction.search,
                            style: TextStyle(color: onSurface, fontSize: 14),
                            decoration: InputDecoration(
                              hintText: 'Search Guff Sansar',
                              hintStyle: TextStyle(color: muted, fontSize: 14),
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                  ),
                  if (searching)
                    IconButton(
                      tooltip: 'Clear search',
                      onPressed: onClear,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                      icon: Icon(Icons.close, color: muted, size: 18),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
