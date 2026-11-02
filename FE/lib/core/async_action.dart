import 'package:flutter/foundation.dart';

import 'app_exception.dart';

class AsyncAction extends ChangeNotifier {
  bool _isBusy = false;
  bool _isDisposed = false;
  AppException? _error;

  bool get isBusy => _isBusy;
  bool get isDisposed => _isDisposed;
  AppException? get error => _error;

  Future<bool> run(Future<void> Function() task) async {
    if (_isBusy || _isDisposed) return false;
    _isBusy = true;
    _error = null;
    notifyListeners();
    try {
      await task();
      return !_isDisposed;
    } catch (error) {
      if (!_isDisposed) _error = AppException.from(error);
      return false;
    } finally {
      _isBusy = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
