import 'package:flutter/material.dart';

import 'app/find_it_app.dart';
import 'features/auth/auth_service.dart';
import 'features/items/item_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    FindItApp(
      itemService: ItemService(),
      initializeServices: () async => AuthService(),
    ),
  );
}
