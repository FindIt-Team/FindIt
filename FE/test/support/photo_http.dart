import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// NetworkImage fixture only; never connects to a real host or photo service.
void Function() usePhotoFixture(Uint8List bytes) {
  debugNetworkImageHttpClientProvider = () => _PhotoClient(bytes);
  void clear() {
    debugNetworkImageHttpClientProvider = null;
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
  }

  addTearDown(clear);
  return clear;
}

class _PhotoClient extends Fake implements HttpClient {
  _PhotoClient(this.bytes);
  final Uint8List bytes;
  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _PhotoRequest(bytes);
}

class _PhotoRequest extends Fake implements HttpClientRequest {
  _PhotoRequest(this.bytes);
  final Uint8List bytes;
  @override
  Future<HttpClientResponse> close() async => _PhotoResponse(bytes);
}

class _PhotoResponse extends StreamView<List<int>>
    implements HttpClientResponse {
  _PhotoResponse(this.bytes) : super(Stream.value(bytes));
  final Uint8List bytes;
  @override
  int get statusCode => 200;
  @override
  int get contentLength => bytes.length;
  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
