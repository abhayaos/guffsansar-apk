import 'package:material_ui/material_ui.dart';

import 'pages/create_page.dart';
import 'pages/home_page.dart';
import 'pages/inbox_page.dart';
import 'pages/invite_page.dart';
import 'pages/profile_page.dart';
import 'services/pending_invite.dart';
import 'widgets/app_drawer.dart';
import 'widgets/bottom_nav_bar.dart';

/// App shell: keeps all four tabs alive in an [IndexedStack] and swaps the
/// visible one when a bottom-nav item is tapped. The header's 3-line menu
/// opens [AppDrawer] over the top.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;

  /// Bumped after a successful post so the already-mounted Home feed reloads.
  final ValueNotifier<int> _feedRefresh = ValueNotifier<int>(0);

  /// Set when a community is picked in the drawer.
  final ValueNotifier<String?> _community = ValueNotifier<String?>(null);

  @override
  void initState() {
    super.initState();
    _resumePendingInvite();
  }

  /// Invite deep link arrived before login → resume it once we're in.
  void _resumePendingInvite() {
    final token = PendingInvite.token;
    if (token == null || token.isEmpty) return;
    Future<void>.delayed(const Duration(milliseconds: 100), () {
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => InvitePage(token: token)),
      );
    });
  }

  @override
  void dispose() {
    _feedRefresh.dispose();
    _community.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(refresh: _feedRefresh, communityFilter: _community),
      CreatePage(
        onClose: () => setState(() => _index = 0),
        onPosted: (_) {
          _feedRefresh.value++;
          setState(() => _index = 0);
        },
      ),
      const InboxPage(),
      ProfilePage(
        onCompose: () => setState(() => _index = 1),
        onSearch: () => setState(() => _index = 0),
      ),
    ];
    return Scaffold(
      drawer: AppDrawer(
        selectedIndex: _index,
        onSelect: (i) => setState(() => _index = i),
        onCommunity: (name) {
          _community.value = name;
          setState(() => _index = 0);
        },
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: IndexedStack(index: _index, children: pages),
            ),
            BottomNavBar(
              selectedIndex: _index,
              onTap: (i) => setState(() => _index = i),
            ),
          ],
        ),
      ),
    );
  }
}
