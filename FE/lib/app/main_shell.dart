import 'package:flutter/material.dart';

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
      appBar: AppBar(title: const Text('FindIt')),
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
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: '홈',
          ),
          NavigationDestination(
            icon: Icon(Icons.article_outlined),
            selectedIcon: Icon(Icons.article),
            label: '내 게시글',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: '마이페이지',
          ),
        ],
      ),
    );
  }
}
