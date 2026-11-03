import 'package:flutter/material.dart';

import '../../../app/app_router.dart';
import '../controllers/item_list_controller.dart';
import '../item.dart';
import '../item_service.dart';
import '../widgets/item_card.dart';

class ItemListScreen extends StatefulWidget {
  const ItemListScreen({super.key, required this.itemService, this.authorId});
  final ItemService itemService;
  final String? authorId;

  @override
  State<ItemListScreen> createState() => _ItemListScreenState();
}

class _ItemListScreenState extends State<ItemListScreen> {
  late final _controller = ItemListController(
    widget.itemService,
    authorId: widget.authorId,
    onlyOpen: widget.authorId == null,
  )..start();
  final _search = TextEditingController();
  ItemType? _type;
  ItemCategory? _category;

  void _filter() => _controller.setFilters(
    query: _search.text,
    type: _type,
    category: _category,
  );

  void _reset() {
    _search.clear();
    setState(() {
      _type = null;
      _category = null;
    });
    _filter();
  }

  @override
  void dispose() {
    _controller.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final items = _controller.items;
      final mine = widget.authorId != null;
      return SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              mine ? '내 물품 기록' : '분실물·습득물',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            if (!mine) ...[
              Wrap(
                spacing: 8,
                children: [
                  for (final type in ItemType.values)
                    FilledButton.icon(
                      onPressed: () => Navigator.of(
                        context,
                      ).pushNamed(AppRouter.itemForm, arguments: type),
                      icon: Icon(
                        type == ItemType.lost
                            ? Icons.search
                            : Icons.add_box_outlined,
                      ),
                      label: Text('${type.label}물 등록'),
                    ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _search,
              decoration: const InputDecoration(
                labelText: '물품명 검색',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (_) => _filter(),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('전체 유형'),
                  selected: _type == null,
                  onSelected: (_) {
                    setState(() => _type = null);
                    _filter();
                  },
                ),
                for (final type in ItemType.values)
                  ChoiceChip(
                    label: Text(type.label),
                    selected: _type == type,
                    onSelected: (_) {
                      setState(() => _type = type);
                      _filter();
                    },
                  ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                ChoiceChip(
                  label: const Text('모든 물품'),
                  selected: _category == null,
                  onSelected: (_) {
                    setState(() => _category = null);
                    _filter();
                  },
                ),
                for (final category in ItemCategory.values)
                  ChoiceChip(
                    label: Text(category.label),
                    selected: _category == category,
                    onSelected: (_) {
                      setState(() => _category = category);
                      _filter();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(mine ? '내 게시글 ${items.length}건' : '찾는 중·보관 중인 물품'),
            if (_controller.isFromCache)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('저장된 목록을 확인하고 있어요. 이전 정보일 수 있어요.'),
              ),
            if (_controller.isLoading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (_controller.error != null) ...[
              Text(
                _controller.error!.message,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              TextButton(
                onPressed: _controller.retry,
                child: const Text('다시 조회'),
              ),
            ],
            if (!_controller.isLoading &&
                _controller.error == null &&
                items.isEmpty) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  _controller.hasFilters
                      ? '조건에 맞는 물품이 없어요.'
                      : _controller.isFromCache
                      ? '아직 불러온 물품이 없어요. 연결 상태를 확인해 주세요.'
                      : mine
                      ? '아직 작성한 글이 없어요.'
                      : '아직 등록된 물품이 없어요.',
                ),
              ),
              if (_controller.hasFilters)
                TextButton(onPressed: _reset, child: const Text('검색·필터 초기화')),
              if (!_controller.hasFilters)
                TextButton(
                  onPressed: () =>
                      Navigator.of(context).pushNamed(AppRouter.itemForm),
                  child: const Text('물품 등록'),
                ),
            ],
            for (final item in items)
              ItemCard(
                item: item,
                onTap: () => Navigator.of(
                  context,
                ).pushNamed(AppRouter.itemDetail, arguments: item.id),
              ),
          ],
        ),
      );
    },
  );
}
