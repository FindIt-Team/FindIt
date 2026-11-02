import 'package:flutter/material.dart';

import '../features/items/screens/item_detail_screen.dart';
import '../features/items/screens/item_form_screen.dart';
import 'main_shell.dart';

/// 인증된 세션 내부에서 사용할 화면 경로와 인자를 관리한다.
class AppRouter {
  static const home = '/';
  static const itemDetail = '/items/detail';
  static const itemForm = '/items/form';

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final arguments = settings.arguments;
    final Widget screen;
    switch (settings.name) {
      case home:
        screen = const MainShell();
      case itemDetail when arguments is String && arguments.isNotEmpty:
        screen = ItemDetailScreen(itemId: arguments);
      case itemForm when arguments == null || arguments is String:
        screen = ItemFormScreen(itemId: arguments as String?);
      default:
        screen = const Scaffold(body: Center(child: Text('화면을 찾을 수 없어요.')));
    }
    return MaterialPageRoute<void>(settings: settings, builder: (_) => screen);
  }
}
