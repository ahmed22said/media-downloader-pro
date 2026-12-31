import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Programmable dio adapter for tests: no real network, responses are
/// exactly what each test declares. Cancellation is honoured the way a
/// real adapter honours it (the body stream errors with a cancel
/// [DioException] when the token is cancelled).
class MockHttpAdapter implements HttpClientAdapter {
  MockHttpAdapter(this.handler);

  final FutureOr<ResponseBody> Function(RequestOptions options) handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final body = await handler(options);
    if (cancelFuture == null) return body;

    late StreamController<Uint8List> controller;
    StreamSubscription<Uint8List>? subscription;
    controller = StreamController<Uint8List>(
      onListen: () {
        subscription = body.stream.listen(
          controller.add,
          onError: controller.addError,
          onDone: () {
            if (!controller.isClosed) controller.close();
          },
        );
      },
      onCancel: () => subscription?.cancel(),
    );
    unawaited(cancelFuture.then((_) {
      if (!controller.isClosed) {
        controller.addError(DioException(
          requestOptions: options,
          type: DioExceptionType.cancel,
        ));
        unawaited(controller.close());
      }
      unawaited(subscription?.cancel());
    }));
    return ResponseBody(
      controller.stream,
      body.statusCode,
      headers: body.headers,
      isRedirect: body.isRedirect,
      statusMessage: body.statusMessage,
      redirects: body.redirects,
    );
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody bytesResponse(
  List<int> bytes, {
  int statusCode = 200,
  Map<String, List<String>> headers = const {},
}) {
  return ResponseBody(
    Stream.value(Uint8List.fromList(bytes)),
    statusCode,
    headers: {
      Headers.contentLengthHeader: ['${bytes.length}'],
      ...headers,
    },
  );
}

ResponseBody emptyResponse({
  int statusCode = 200,
  Map<String, List<String>> headers = const {},
}) {
  return ResponseBody(
    const Stream.empty(),
    statusCode,
    headers: headers,
  );
}

ResponseBody jsonResponse(
  Map<String, dynamic> json, {
  int statusCode = 200,
}) {
  final bytes = utf8.encode(jsonEncode(json));
  return bytesResponse(
    bytes,
    statusCode: statusCode,
    headers: {
      Headers.contentTypeHeader: ['application/json'],
    },
  );
}

Dio dioWithAdapter(HttpClientAdapter adapter) {
  final dio = Dio();
  dio.httpClientAdapter = adapter;
  return dio;
}
