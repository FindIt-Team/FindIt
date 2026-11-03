import 'package:flutter/material.dart';

import '../item_service.dart';
import 'item_list_screen.dart';

class MyItemsScreen extends StatelessWidget {
  const MyItemsScreen({
    super.key,
    required this.itemService,
    required this.authorId,
  });
  final ItemService itemService;
  final String authorId;

  @override
  Widget build(BuildContext context) =>
      ItemListScreen(itemService: itemService, authorId: authorId);
}
