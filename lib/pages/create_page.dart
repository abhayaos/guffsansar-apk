import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';

/// Create tab: working post composer — pick a community, write a post and
/// send it to the backend. The formatting toolbar inserts markup into the
/// body instead of sitting there as decoration.
class CreatePage extends StatefulWidget {
  const CreatePage({this.onClose, this.onPosted, super.key});

  /// Called when the close (X) button is tapped.
  final VoidCallback? onClose;

  /// Called with the new short id after a successful post.
  final ValueChanged<String>? onPosted;

  @override
  State<CreatePage> createState() => _CreatePageState();
}

class _CreatePageState extends State<CreatePage> {
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  bool _hasTitle = false;
  bool _posting = false;
  String _community = '';
  List<String> _communities = const <String>[];

  @override
  void initState() {
    super.initState();
    _titleController.addListener(() {
      final has = _titleController.text.trim().isNotEmpty;
      if (has != _hasTitle) setState(() => _hasTitle = has);
    });
    _loadCommunities();
  }

  Future<void> _loadCommunities() async {
    try {
      final names = await ApiService.instance.fetchCommunities();
      if (mounted) setState(() => _communities = names);
    } on ApiException {
      // Offline: posting to a profile still works; the picker stays useful.
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF1E2530),
          content: Text(
            message,
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
        ),
      );
  }

  /// Inserts a snippet at the caret, optionally leaving the caret inside it
  /// (used for `[text](url)` links).
  void _insert(String snippet, {int caretBack = 0}) {
    final value = _bodyController.text;
    final selection = _bodyController.selection;
    final start = selection.isValid ? selection.start : value.length;
    final end = selection.isValid && selection.end > start
        ? selection.end
        : start;
    _bodyController.value = TextEditingValue(
      text: '${value.substring(0, start)}$snippet${value.substring(end)}',
      selection: TextSelection.collapsed(
        offset: start + snippet.length - caretBack,
      ),
    );
  }

  void _wrapSelection(String marker) {
    final selection = _bodyController.selection;
    final value = _bodyController.text;
    final start = selection.isValid ? selection.start : value.length;
    final end = selection.isValid && selection.end > start
        ? selection.end
        : start;
    final picked = value.substring(start, end);
    if (picked.isEmpty) {
      _insert('$marker$marker', caretBack: marker.length);
      return;
    }
    _bodyController.value = TextEditingValue(
      text:
          '${value.substring(0, start)}$marker$picked$marker${value.substring(end)}',
      selection: TextSelection.collapsed(offset: end + marker.length * 2),
    );
  }

  void _pickCommunity() {
    final options = _communities.isEmpty
        ? const <String>['guffsansar']
        : _communities;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF141C2B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Post to',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 300),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    _CommunityOption(
                      name: '',
                      label: 'My profile',
                      selected: _community.isEmpty,
                      onTap: () {
                        setState(() => _community = '');
                        Navigator.pop(ctx);
                      },
                    ),
                    for (final name in options)
                      _CommunityOption(
                        name: name,
                        label: 'r/$name',
                        selected: _community == name,
                        onTap: () {
                          setState(() => _community = name);
                          Navigator.pop(ctx);
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _post() async {
    final title = _titleController.text.trim();
    if (title.isEmpty || _posting) return;
    if (!ApiService.instance.isLoggedIn) {
      _snack('Log in to post.');
      return;
    }

    setState(() => _posting = true);
    try {
      final id = await ApiService.instance.createConfession(
        title: title,
        text: _bodyController.text,
        communityName: _community,
      );
      if (!mounted) return;
      _titleController.clear();
      _bodyController.clear();
      setState(() {
        _posting = false;
        _community = '';
      });
      _snack('Posted to Guff Sansar');
      widget.onPosted?.call(id);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _posting = false);
      _snack(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canPost = _hasTitle && !_posting;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top bar: close, community picker, post.
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Row(
            children: [
              GestureDetector(
                onTap: widget.onClose,
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFF3D4654),
                      width: 1.5,
                    ),
                  ),
                  child: const Icon(Icons.close, color: Colors.white, size: 22),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  onTap: _pickCommunity,
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: const Color(0xFF3D4654),
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _community.isEmpty
                                ? 'Select a community'
                                : 'r/$_community',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.unfold_more,
                          color: Colors.white,
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: canPost ? _post : null,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: canPost
                        ? const Color(0xFF2F6FED)
                        : const Color(0xFF1E2530),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Text(
                    _posting ? 'Posting…' : 'Post',
                    style: TextStyle(
                      color: canPost ? Colors.white : const Color(0xFF5C6B7A),
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        // Title field.
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: TextField(
            controller: _titleController,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w600,
            ),
            decoration: const InputDecoration(
              isDense: true,
              border: InputBorder.none,
              hintText: 'Title',
              hintStyle: TextStyle(
                color: Color(0xFF7B8FA3),
                fontSize: 19,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        // Body field.
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _bodyController,
              maxLines: null,
              expands: true,
              minLines: null,
              textAlignVertical: TextAlignVertical.top,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: const InputDecoration(
                border: InputBorder.none,
                hintText: 'body text (optional)',
                hintStyle: TextStyle(color: Color(0xFF6B7280), fontSize: 14),
              ),
            ),
          ),
        ),
        // Suggestion card — tapping it drafts the suggested body.
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    if (_bodyController.text.trim().isEmpty) {
                      _insert(
                        'What is one thing you wish your college knew about you?',
                      );
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF141C2B),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Icon(
                          Icons.lightbulb_outline,
                          color: Colors.white,
                          size: 22,
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Asking community questions and sharing interesting videos related to your community',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: canPost ? _post : null,
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: const Color(0xFF141C2B),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(
                    Icons.north_east,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
              ),
            ],
          ),
        ),
        // Formatting toolbar — inserts markup into the body field.
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _ToolIcon(
                icon: Icons.link,
                tooltip: 'Link',
                onTap: () => _insert('[]()', caretBack: 3),
              ),
              _ToolIcon(
                icon: Icons.image_outlined,
                tooltip: 'Image',
                onTap: () => _insert('[image]'),
              ),
              _ToolIcon(
                icon: Icons.play_circle_outline,
                tooltip: 'Video',
                onTap: () => _insert('[video]'),
              ),
              _ToolIcon(
                icon: Icons.format_list_bulleted,
                tooltip: 'List',
                onTap: () => _insert('\n- '),
              ),
              _ToolText(label: 'B', onTap: () => _wrapSelection('**')),
              _ToolText(
                label: 'i',
                italic: true,
                onTap: () => _wrapSelection('*'),
              ),
              _ToolIcon(
                icon: Icons.sell_outlined,
                tooltip: 'Tag',
                onTap: () => _insert('#'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CommunityOption extends StatelessWidget {
  const _CommunityOption({
    required this.name,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: const Icon(Icons.group_outlined, color: Color(0xFFB7BFC9)),
    title: Text(
      label,
      style: TextStyle(
        color: selected ? const Color(0xFFF26A1B) : Colors.white,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    ),
    onTap: onTap,
  );
}

class _ToolIcon extends StatelessWidget {
  const _ToolIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onTap,
    icon: Icon(icon, color: const Color(0xFFB7BFC9), size: 24),
  );
}

class _ToolText extends StatelessWidget {
  const _ToolText({
    required this.label,
    required this.onTap,
    this.italic = false,
  });

  final String label;
  final bool italic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.all(10),
      child: Text(
        label,
        style: TextStyle(
          color: const Color(0xFFB7BFC9),
          fontSize: 16,
          fontStyle: italic ? FontStyle.italic : FontStyle.normal,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}
