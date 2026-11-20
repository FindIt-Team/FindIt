import 'package:flutter/material.dart';

import '../features/chat/chat_room_screen.dart';
import '../features/chat/chat_service.dart';
import '../features/items/screens/item_detail_screen.dart';
import '../features/items/screens/item_form_screen.dart';
import '../features/profile/profile_edit_screen.dart';
import '../features/profile/settings_screen.dart';
import 'main_shell.dart';
import '../features/items/item.dart';
import '../features/items/item_service.dart';
import '../features/auth/auth_service.dart';

/// 인증된 세션 내부에서 사용할 화면 경로와 인자를 관리한다.
class AppRouter {
  static const home = '/';
  static const itemDetail = '/items/detail';
  static const itemForm = '/items/form';
  static const chatRoom = '/chat/room';
  static const profileEdit = '/profile/edit';
  static const profileSettings = '/profile/settings';

  static Route<dynamic> onGenerateRoute(
    RouteSettings settings, {
    required AuthService authService,
    required ItemService itemService,
    required ChatService chatService,
  }) {
    final arguments = settings.arguments;
    final Widget screen;
    switch (settings.name) {
      case home:
        screen = MainShell(
          authService: authService,
          itemService: itemService,
          chatService: chatService,
        );
      case itemDetail when arguments is String && arguments.isNotEmpty:
        screen = ItemDetailScreen(
          itemId: arguments,
          itemService: itemService,
          currentUserId: authService.currentUser!.id,
          onContact: (context, item) =>
              Navigator.of(context).pushNamed<void>(chatRoom, arguments: item),
        );
      case chatRoom when arguments is Item:
        final userId = authService.currentUser!.id;
        screen = ChatRoomScreen(
          service: chatService,
          userId: userId,
          roomId: ChatService.inquiryId(arguments.id, userId),
          itemTitle: arguments.title,
          inquiryItemId: arguments.id,
        );
      case chatRoom when arguments is ChatRoom:
        screen = ChatRoomScreen(
          service: chatService,
          userId: authService.currentUser!.id,
          roomId: arguments.id,
          itemTitle: arguments.itemTitle,
        );
      case itemForm
          when arguments == null ||
              arguments is ItemType ||
              arguments is String:
        screen = ItemFormScreen(
          itemService: itemService,
          authorId: authService.currentUser!.id,
          initialType: arguments is ItemType ? arguments : ItemType.lost,
          itemId: arguments is String ? arguments : null,
        );
      case profileEdit:
        screen = ProfileEditScreen(authService: authService);
      case profileSettings:
        screen = SettingsScreen(authService: authService);
      default:
        screen = const Scaffold(body: Center(child: Text('화면을 찾을 수 없어요.')));
    }
    if (settings.name == itemForm || settings.name == profileEdit) {
      return MaterialPageRoute<bool>(
        settings: settings,
        builder: (_) => screen,
      );
    }
    return MaterialPageRoute<void>(settings: settings, builder: (_) => screen);
  }
}
