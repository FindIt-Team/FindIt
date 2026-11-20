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
  ItemType? _type;
  ItemCategory? _category;

  void _filter() => _controller.setFilters(
    query: _search.text,
    type: _type,
    category: _category,
  );

  void _clearSearch() {
    _search.clear();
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
      showAppNotice(messenger, '게시글을 삭제했어요.');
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
      final hasQuery = _search.text.trim().isNotEmpty;
      final header = <Widget>[
        if (_action.isBusy) const LinearProgressIndicator(),
        if (_action.isBusy) const Text('서버 확인이 끝날 때까지 기다려 주세요.'),
        if (_action.error != null)
          Text(
            _action.error!.message,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ...[
          TextField(
            controller: _search,
            decoration: InputDecoration(
              hintText: '어떤 물건을 찾고 있나요?',
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: '검색어 지우기',
                      onPressed: _clearSearch,
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: AppTheme.muted,
                      ),
                    ),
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
          if (!mine) const SizedBox(height: 16),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            ChoiceChip(
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              label: const Text('전체'),
              selected: _type == null,
              onSelected: (_) {
                setState(() => _type = null);
                _filter();
              },
            ),
            for (final type in ItemType.values)
              ChoiceChip(
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                label: Text(type.label),
                selected: _type == type,
                onSelected: (_) {
                  setState(() => _type = type);
                  _filter();
                },
              ),
          ],
        ),
        ...[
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
                  '등록된 물품',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              PopupMenuButton<ItemSort>(
                tooltip: '정렬 순서',
                borderRadius: BorderRadius.zero,
                onSelected: _controller.setSort,
                color: Colors.white,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                position: PopupMenuPosition.under,
                offset: const Offset(0, 4),
                constraints: const BoxConstraints(minWidth: 132, maxWidth: 164),
                menuPadding: const EdgeInsets.all(4),
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: const BorderSide(color: AppTheme.border),
                ),
                itemBuilder: (context) => [
                  for (final sort in ItemSort.values)
                    _RoundedSortMenuItem(
                      value: sort,
                      height: 44,
                      padding: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Text(
                          sort.label,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: _controller.sort == sort
                                ? FontWeight.w500
                                : FontWeight.w400,
                            color: AppTheme.ink,
                          ),
                        ),
                      ),
                    ),
                ],
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _controller.sort.label,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: AppTheme.ink,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 16,
                            color: AppTheme.muted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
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
            title: _controller.isFromCache
                ? '아직 불러온 물품이 없어요. 연결 상태를 확인해 주세요.'
                : hasQuery
                ? '검색 결과가 없어요.'
                : _controller.hasFilters
                ? '아직 해당 분류의 게시글이 없어요.'
                : mine
                ? '아직 작성한 글이 없어요.'
                : '아직 등록된 물품이 없어요.',
            message: !_controller.isFromCache && _controller.hasFilters
                ? hasQuery
                      ? '검색어를 바꾸거나 다른 분류를 선택해 보세요.'
                      : '다른 분류의 게시글도 확인해 보세요.'
                : null,
            action: _controller.hasFilters
                ? null
                : Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: FilledButton(
                      onPressed: () =>
                          Navigator.of(context).pushNamed(AppRouter.itemForm),
                      child: const Text('물품 등록'),
                    ),
                  ),
          ),
      ];
      final showMore = _controller.hasMore && _controller.error == null;
      final itemEnd = header.length + items.length;
      late final indices = {
        for (var i = 0; i < items.length; i++) items[i].id: header.length + i,
      };
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusScope.of(context).unfocus(),
        child: SafeArea(
          top: false,
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            itemCount: itemEnd + (showMore ? 1 : 0),
            findChildIndexCallback: (key) =>
                key is ValueKey<String> ? indices[key.value] : null,
            itemBuilder: (context, index) {
              if (index < header.length) return header[index];
              if (index == itemEnd) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: OutlinedButton(
                    onPressed: _controller.isLoading
                        ? null
                        : _controller.loadMore,
                    child: Text(_controller.isLoading ? '불러오는 중…' : '더 보기'),
                  ),
                );
              }
              final item = items[index - header.length];
              return ItemCard(
                key: ValueKey(item.id),
                item: item,
                itemService: widget.itemService,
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
              );
            },
          ),
        ),
      );
    },
  );
}

class _RoundedSortMenuItem extends PopupMenuItem<ItemSort> {
  const _RoundedSortMenuItem({
    required super.value,
    required super.child,
    super.height,
    super.padding,
  });

  @override
  PopupMenuItemState<ItemSort, _RoundedSortMenuItem> createState() =>
      _RoundedSortMenuItemState();
}

class _RoundedSortMenuItemState
    extends PopupMenuItemState<ItemSort, _RoundedSortMenuItem> {
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: Material(color: Colors.transparent, child: super.build(context)),
  );
}

class _RegistrationButton extends StatelessWidget {
  const _RegistrationButton({required this.type, required this.onPressed});
  final ItemType type;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => Material(
    color: type == ItemType.lost ? AppTheme.brandColor : AppTheme.brandSoft,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: type == ItemType.found
          ? const BorderSide(color: AppTheme.brandColor, width: 1)
          : BorderSide.none,
    ),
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
