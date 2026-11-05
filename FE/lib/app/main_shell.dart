import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'design_widgets.dart';

import '../features/items/screens/item_list_screen.dart';
import '../features/items/screens/my_items_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/auth/auth_service.dart';
import '../features/items/item_service.dart';

/// 기본 탭과 현재 선택한 탭의 상태를 관리한다.
class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    required this.authService,
    required this.itemService,
  });
  final ItemService itemService;
  final AuthService authService;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _selectedIndex == 0
            ? const FindItLogo(compact: true)
            : Text(_selectedIndex == 1 ? '내 게시글' : '마이페이지'),
      ),
      // 탭을 바꿔도 각 화면의 검색어·스크롤 상태를 유지한다.
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          ItemListScreen(itemService: widget.itemService),
          MyItemsScreen(
            itemService: widget.itemService,
            authorId: widget.authService.currentUser!.id,
          ),
          ProfileScreen(
            authService: widget.authService,
            onShowMyItems: () => setState(() => _selectedIndex = 1),
          ),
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
            onDestinationSelected: (index) =>
                setState(() => _selectedIndex = index),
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
                icon: DesignIcon('user', size: 21.5, color: AppTheme.muted),
                selectedIcon: DesignIcon(
                  'user',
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
