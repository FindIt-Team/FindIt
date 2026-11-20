import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/app_exception.dart';
import '../item_service.dart';
import '../item.dart';

enum ItemSort {
  newest('최신순'),
  oldest('과거순');

  const ItemSort(this.label);
  final String label;
}

class ItemListController extends ChangeNotifier {
  ItemListController(ItemService service, {this.authorId, this.onlyOpen = true})
    : _service = service;

  final ItemService _service;
  final String? authorId;
  final bool onlyOpen;
  StreamSubscription<ItemPage>? _subscription;
  List<Item> _items = const [];
  List<Item>? _filteredItems;
  bool _isLoading = true;
  bool _isFromCache = true;
  bool _isDisposed = false;
  bool _isRebinding = false;
  int _generation = 0;
  int _window = 30;
  bool _hasMore = false;
  Timer? _searchTimer;
  AppException? _error;
  String _query = '';
  ItemType? _type;
  ItemCategory? _category;
  ItemSort _sort = ItemSort.newest;
  ItemSort get sort => _sort;
  bool get hasMore => _hasMore;

  void setSort(ItemSort value) {
    if (_isDisposed || value == _sort) return;
    _sort = value;
    _filteredItems = null;
    _window = 30;
    unawaited(_restart());
  }

  bool get isLoading => _isLoading;
  bool get isFromCache => _isFromCache;
  bool get hasFilters =>
      _query.isNotEmpty || _type != null || _category != null;
  AppException? get error => _error;
  List<Item> get items => _filteredItems ??= _filterItems();

  List<Item> _filterItems() {
    final result =
        _items
            .where(
              (item) =>
                  (!onlyOpen || item.status == ItemStatus.open) &&
                  (_type == null || item.type == _type) &&
                  (_category == null || item.category == _category) &&
                  item.title.toLowerCase().contains(_query),
            )
            .toList()
          ..sort((a, b) {
            final order = _sort == ItemSort.newest
                ? b.createdAt.compareTo(a.createdAt)
                : a.createdAt.compareTo(b.createdAt);
            return order == 0 ? a.id.compareTo(b.id) : order;
          });
    return List.unmodifiable(result);
  }

  void start() {
    if (_subscription != null || _isDisposed || _isRebinding) return;
    _isLoading = true;
    _error = null;
    final generation = _generation;
    try {
      _subscription = _service
          .watchItems(
            authorId: authorId,
            options: ItemListQuery(
              onlyOpen: onlyOpen,
              type: _type,
              category: _category,
              oldestFirst: _sort == ItemSort.oldest,
              // Firestore has no substring search. Keep global title search complete.
              limit: _query.isEmpty ? _window : null,
            ),
          )
          .listen(
            (page) {
              if (_isDisposed || generation != _generation) return;
              _items = page.items;
              _filteredItems = null;
              _hasMore = page.hasMore;
              _isFromCache = page.isFromCache;
              _isLoading = false;
              _error = null;
              notifyListeners();
            },
            onError: (Object error) {
              if (generation == _generation) _setError(error);
            },
          );
    } catch (error) {
      _setError(error);
      return;
    }
    if (!_isDisposed) notifyListeners();
  }

  Future<void> retry() async {
    if (_isDisposed || _isLoading) return;
    await _restart();
  }

  Future<void> loadMore() async {
    if (_isDisposed || _isLoading || !_hasMore || _query.isNotEmpty) return;
    _window += 30;
    await _restart();
  }

  Future<void> _restart() async {
    if (_isDisposed) return;
    _searchTimer?.cancel();
    final generation = ++_generation;
    _isRebinding = true;
    final subscription = _subscription;
    _subscription = null;
    _isLoading = true;
    _error = null;
    if (subscription != null) {
      unawaited(_cancel(subscription));
    }
    // The generation guard rejects old events; attaching the new query does not
    // depend on an old platform subscription completing cancellation.
    _isRebinding = false;
    if (generation == _generation) start();
  }

  Future<void> _cancel(StreamSubscription<ItemPage> subscription) async {
    // Cancellation belongs to the old query, not the new query's result.
    // Also observe disposal failures so they cannot become unhandled errors.
    try {
      await subscription.cancel();
    } catch (_) {
      debugPrint('[FindIt] Previous item subscription cancellation failed.');
    }
  }

  void _setError(Object error) {
    if (_isDisposed) return;
    _isLoading = false;
    _error = AppException.from(error);
    notifyListeners();
  }

  void setFilters({String query = '', ItemType? type, ItemCategory? category}) {
    if (_isDisposed) return;
    final normalized = query.trim().toLowerCase();
    if (_query == normalized && _type == type && _category == category) return;
    final textChanged = _query != normalized;
    _query = normalized;
    _type = type;
    _category = category;
    _filteredItems = null;
    _window = 30;
    _searchTimer?.cancel();
    if (textChanged && _query.isNotEmpty) {
      // Stop applying old query events while the user is typing.
      _generation++;
      _isLoading = true;
      _hasMore = false;
      _error = null;
      _searchTimer = Timer(
        const Duration(milliseconds: 350),
        () => unawaited(_restart()),
      );
      notifyListeners();
    } else {
      unawaited(_restart());
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _searchTimer?.cancel();
    final subscription = _subscription;
    if (subscription != null) unawaited(_cancel(subscription));
    super.dispose();
  }
}
