import 'package:flutter/material.dart';

import '../../../app/app_router.dart';
import '../../../app/app_theme.dart';
import '../../../app/design_widgets.dart';
import '../controllers/item_list_controller.dart';
import '../item.dart';
import '../item_service.dart';
import '../widgets/item_card.dart';
import '../widgets/item_actions.dart';
import '../../../core/async_action.dart';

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
  final _action = AsyncAction();
  late final _changes = Listenable.merge([_controller, _action]);
  bool _confirming = false;
  bool _showSearch = false;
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

  Future<void> _edit(Item item) async {
    final conflict = await Navigator.of(
      context,
    ).pushNamed<bool>(AppRouter.itemForm, arguments: item.id);
    if (mounted && conflict == false) {
      Navigator.of(context).pushNamed(AppRouter.itemDetail, arguments: item.id);
    }
  }

  Future<void> _delete(Item item) async {
    if (_confirming || _action.isBusy) return;
    setState(() => _confirming = true);
    final confirmed = await confirmItemAction(context, delete: true);
    if (!mounted) return;
    setState(() => _confirming = false);
    if (!confirmed) return;
    final success = await _action.run(() => widget.itemService.delete(item.id));
    if (mounted && success) {
      final messenger = ScaffoldMessenger.of(context);
      messenger.clearSnackBars();
      messenger.showSnackBar(const SnackBar(content: Text('게시글을 삭제했어요.')));
    }
  }

  @override
  void dispose() {
    _action.dispose();
    _controller.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _changes,
    builder: (context, _) {
      final items = _controller.items;
      final mine = widget.authorId != null;
      return SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: [
            if (_action.isBusy) const LinearProgressIndicator(),
            if (_action.isBusy) const Text('서버 확인이 끝날 때까지 기다려 주세요.'),
            if (_action.error != null)
              Text(
                _action.error!.message,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (mine) ...[
              const SizedBox(height: 8),
              Text(
                '내가 남긴 물품 기록이에요.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              TextButton.icon(
                onPressed: () => setState(() => _showSearch = !_showSearch),
                icon: const DesignIcon('search', size: 16),
                label: const Text('검색·필터'),
              ),
              const SizedBox(height: 8),
            ],
            if (!mine || _showSearch) ...[
              TextField(
                controller: _search,
                decoration: InputDecoration(
                  hintText: '어떤 물건을 찾고 있나요?',
                  prefixIcon: const Padding(
                    padding: EdgeInsets.all(14),
                    child: DesignIcon('search', size: 20),
                  ),
                  fillColor: AppTheme.surface,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (_) => _filter(),
              ),
              const SizedBox(height: 16),
              if (!mine)
                Row(
                  children: [
                    for (final type in ItemType.values) ...[
                      if (type == ItemType.found) const SizedBox(width: 12),
                      Expanded(
                        child: _RegistrationButton(
                          type: type,
                          onPressed: () => Navigator.of(
                            context,
                          ).pushNamed(AppRouter.itemForm, arguments: type),
                        ),
                      ),
                    ],
                  ],
                ),
              const SizedBox(height: 16),
            ],
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                ChoiceChip(
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  label: Text(mine ? '전체 ${_controller.countFor(null)}' : '전체'),
                  selected: _type == null,
                  onSelected: (_) {
                    setState(() => _type = null);
                    _filter();
                  },
                ),
                for (final type in ItemType.values)
                  ChoiceChip(
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    label: Text(
                      mine
                          ? '${type.label} ${_controller.countFor(type)}'
                          : type.label,
                    ),
                    selected: _type == type,
                    onSelected: (_) {
                      setState(() => _type = type);
                      _filter();
                    },
                  ),
              ],
            ),
            if (!mine || _showSearch) ...[
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      label: const Text('모든 물품'),
                      selected: _category == null,
                      onSelected: (_) {
                        setState(() => _category = null);
                        _filter();
                      },
                    ),
                    for (final category in ItemCategory.values)
                      ChoiceChip(
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        label: Text(category.label),
                        selected: _category == category,
                        onSelected: (_) {
                          setState(() => _category = category);
                          _filter();
                        },
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            if (!mine) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '최근 등록된 물품',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  Text('최신순', style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
              const SizedBox(height: 12),
            ],
            if (_controller.isFromCache)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('저장된 목록을 확인하고 있어요. 이전 정보일 수 있어요.'),
              ),
            if (_controller.isLoading)
              const ListStatePanel(title: '물품을 불러오는 중이에요', loading: true),
            if (_controller.error != null)
              ListStatePanel(
                title: '목록을 불러오지 못했어요',
                message: _controller.error!.message,
                error: true,
                action: OutlinedButton(
                  onPressed: _controller.retry,
                  child: const Text('다시 조회'),
                ),
              ),
            if (!_controller.isLoading &&
                _controller.error == null &&
                items.isEmpty)
              ListStatePanel(
                title: _controller.hasFilters
                    ? '조건에 맞는 물품이 없어요.'
                    : _controller.isFromCache
                    ? '아직 불러온 물품이 없어요. 연결 상태를 확인해 주세요.'
                    : mine
                    ? '아직 작성한 글이 없어요.'
                    : '아직 등록된 물품이 없어요.',
                action: _controller.hasFilters
                    ? TextButton(
                        onPressed: _reset,
                        child: const Text('검색·필터 초기화'),
                      )
                    : FilledButton(
                        onPressed: () =>
                            Navigator.of(context).pushNamed(AppRouter.itemForm),
                        child: const Text('물품 등록'),
                      ),
              ),
            for (final item in items)
              ItemCard(
                key: ValueKey(item.id),
                item: item,
                actions: mine && item.authorId == widget.authorId
                    ? ItemActions(
                        item: item,
                        compact: true,
                        busy: _action.isBusy || _confirming,
                        onEdit: () => _edit(item),
                        onDelete: () => _delete(item),
                      )
                    : null,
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

class _RegistrationButton extends StatelessWidget {
  const _RegistrationButton({required this.type, required this.onPressed});
  final ItemType type;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => Material(
    color: type == ItemType.lost ? AppTheme.brandColor : AppTheme.brandSoft,
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Row(
          children: [
            DesignIcon(
              type == ItemType.lost ? 'register_search' : 'package_check',
              size: 22,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${type.label}물 등록',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    type == ItemType.lost ? '잃어버렸어요' : '주인을 찾아요',
                    style: const TextStyle(fontSize: 11),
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
