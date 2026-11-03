import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/app_exception.dart';
import '../item_service.dart';
import '../item.dart';

class ItemListController extends ChangeNotifier {
  ItemListController(ItemService service, {this.authorId, this.onlyOpen = true})
    : _service = service;

  final ItemService _service;
  final String? authorId;
  final bool onlyOpen;
  StreamSubscription<ItemPage>? _subscription;
  List<Item> _items = const [];
  bool _isLoading = true;
  bool _isFromCache = true;
  bool _isDisposed = false;
  bool _isRetrying = false;
  AppException? _error;
  String _query = '';
  ItemType? _type;
  ItemCategory? _category;

  int countFor(ItemType? type) =>
      _items.where((item) => type == null || item.type == type).length;
  bool get isLoading => _isLoading;
  bool get isFromCache => _isFromCache;
  bool get hasFilters =>
      _query.isNotEmpty || _type != null || _category != null;
  AppException? get error => _error;
  List<Item> get items {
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
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(result);
  }

  void start() {
    if (_subscription != null || _isDisposed || _isRetrying) return;
    _isLoading = true;
    _error = null;
    try {
      _subscription = _service.watchItems(authorId: authorId).listen((page) {
        if (_isDisposed) return;
        _items = page.items;
        _isFromCache = page.isFromCache;
        _isLoading = false;
        _error = null;
        notifyListeners();
      }, onError: (Object error) => _setError(error));
    } catch (error) {
      _setError(error);
      return;
    }
    if (!_isDisposed) notifyListeners();
  }

  Future<void> retry() async {
    if (_isDisposed || _isRetrying) return;
    _isRetrying = true;
    final subscription = _subscription;
    _subscription = null;
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await subscription?.cancel();
    } catch (error) {
      _setError(error);
      return;
    } finally {
      _isRetrying = false;
    }
    start();
  }

  void _setError(Object error) {
    if (_isDisposed) return;
    _isLoading = false;
    _error = AppException.from(error);
    notifyListeners();
  }

  void setFilters({String query = '', ItemType? type, ItemCategory? category}) {
    if (_isDisposed) return;
    _query = query.trim().toLowerCase();
    _type = type;
    _category = category;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    final subscription = _subscription;
    if (subscription != null) unawaited(subscription.cancel());
    super.dispose();
  }
}
