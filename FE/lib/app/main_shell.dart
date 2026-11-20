import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'design_widgets.dart';

import '../features/chat/chat_list_screen.dart';
import '../features/chat/chat_service.dart';
import '../features/items/screens/item_list_screen.dart';
import '../features/items/screens/my_items_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/auth/auth_service.dart';
import '../features/items/item_service.dart';
import 'app_router.dart';

/// 기본 탭과 현재 선택한 탭의 상태를 관리한다.
class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    required this.authService,
    required this.itemService,
    required this.chatService,
  });
  final ItemService itemService;
  final AuthService authService;
  final ChatService chatService;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  static const _tabTitles = ['홈', '내 게시글', '채팅', '마이페이지'];
  int _selectedIndex = 0;
  bool _hasOpenedMyItems = false;
  bool _hasOpenedProfile = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _selectedIndex == 0
            ? const FindItLogo(compact: true)
            : Text(_tabTitles[_selectedIndex]),
        actions: [
          if (_selectedIndex == 3)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: IconButton(
                tooltip: '설정',
                onPressed: () => Navigator.of(
                  context,
                ).pushNamed<void>(AppRouter.profileSettings),
                icon: const DesignIcon('settings', size: 23),
              ),
            ),
        ],
      ),
      // 탭을 바꿔도 각 화면의 검색어·스크롤 상태를 유지한다.
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          ItemListScreen(itemService: widget.itemService),
          if (_hasOpenedMyItems)
            MyItemsScreen(
              itemService: widget.itemService,
              authorId: widget.authService.currentUser!.id,
            )
          else
            const SizedBox.shrink(),
          if (_selectedIndex == 2)
            ChatListScreen(
              service: widget.chatService,
              userId: widget.authService.currentUser!.id,
              onOpenRoom: (room) => Navigator.of(
                context,
              ).pushNamed<void>(AppRouter.chatRoom, arguments: room),
            )
          else
            const SizedBox.shrink(),
          if (_hasOpenedProfile)
            ProfileScreen(authService: widget.authService)
          else
            const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppTheme.border)),
        ),
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            height: 64,
            indicatorColor: Colors.transparent,
            labelTextStyle: WidgetStateProperty.resolveWith(
              (states) => TextStyle(
                fontFamily: 'NotoSansKR',
                fontSize: 11,
                color: states.contains(WidgetState.selected)
                    ? AppTheme.brandAccent
                    : AppTheme.muted,
                fontWeight: states.contains(WidgetState.selected)
                    ? FontWeight.w700
                    : FontWeight.w400,
              ),
            ),
          ),
          child: NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (index) {
              if (index == _selectedIndex) return;
              setState(() {
                _selectedIndex = index;
                if (index == 1) _hasOpenedMyItems = true;
                if (index == 3) _hasOpenedProfile = true;
              });
            },
            destinations: const [
              NavigationDestination(
                icon: DesignIcon('home', size: 21, color: AppTheme.muted),
                selectedIcon: DesignIcon(
                  'home',
                  size: 21,
                  color: AppTheme.brandAccent,
                ),
                label: '홈',
              ),
              NavigationDestination(
                icon: DesignIcon('post', size: 19.5, color: AppTheme.muted),
                selectedIcon: DesignIcon(
                  'post',
                  size: 19.5,
                  color: AppTheme.brandAccent,
                ),
                label: '내 게시글',
              ),
              NavigationDestination(
                icon: DesignIcon('chat', size: 20, color: AppTheme.muted),
                selectedIcon: DesignIcon(
                  'chat',
                  size: 20,
                  color: AppTheme.brandAccent,
                ),
                label: '채팅',
              ),
              NavigationDestination(
                icon: DesignIcon(
                  'profile_user',
                  size: 21.5,
                  color: AppTheme.muted,
                ),
                selectedIcon: DesignIcon(
                  'profile_user',
                  size: 21.5,
                  color: AppTheme.brandAccent,
                ),
                label: '마이페이지',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
