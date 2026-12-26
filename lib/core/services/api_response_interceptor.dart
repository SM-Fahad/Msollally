import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:msollaally/core/services/end_points.dart';
import 'package:msollaally/core/services/plan_upgrade_prompt_service.dart';

/// Global [HttpOverrides] that transparently inspects `401` and `403` JSON
/// responses from the Msollally API across both `http` and `NetworkCaller`:
/// - `403` with `UPGRADE_REQUIRED` / `QUOTA_EXCEEDED` -> shows Upgrade sheet.
/// - `401` (including `"Session has been revoked"`) -> clears tokens, sets
///   device-switch notice banner, and redirects to Login.
class ApiResponseHttpOverrides extends HttpOverrides {
  final HttpOverrides? _previous;

  ApiResponseHttpOverrides([this._previous]);

  static void install() {
    final current = HttpOverrides.current;
    if (current is ApiResponseHttpOverrides) return;
    HttpOverrides.global = ApiResponseHttpOverrides(current);
  }

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final baseClient =
        _previous?.createHttpClient(context) ?? super.createHttpClient(context);
    return _InterceptingHttpClient(baseClient);
  }
}

class _InterceptingHttpClient implements HttpClient {
  final HttpClient _inner;
  late final String _apiHost = Uri.tryParse(Urls.baseUrl)?.host ?? '';

  _InterceptingHttpClient(this._inner);

  bool _shouldInspect(Uri url) {
    if (_apiHost.isEmpty) return false;
    return url.host == _apiHost;
  }

  HttpClientRequest _wrapRequest(Uri url, HttpClientRequest request) {
    if (!_shouldInspect(url)) return request;
    return _InterceptingHttpClientRequest(url, request);
  }

  @override
  Future<HttpClientRequest> open(
    String method,
    String host,
    int port,
    String path,
  ) async {
    final req = await _inner.open(method, host, port, path);
    final uri = Uri(scheme: 'https', host: host, port: port, path: path);
    return _wrapRequest(uri, req);
  }

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    final req = await _inner.openUrl(method, url);
    return _wrapRequest(url, req);
  }

  @override
  Future<HttpClientRequest> get(String host, int port, String path) =>
      open('GET', host, port, path);

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);

  @override
  Future<HttpClientRequest> post(String host, int port, String path) =>
      open('POST', host, port, path);

  @override
  Future<HttpClientRequest> postUrl(Uri url) => openUrl('POST', url);

  @override
  Future<HttpClientRequest> put(String host, int port, String path) =>
      open('PUT', host, port, path);

  @override
  Future<HttpClientRequest> putUrl(Uri url) => openUrl('PUT', url);

  @override
  Future<HttpClientRequest> delete(String host, int port, String path) =>
      open('DELETE', host, port, path);

  @override
  Future<HttpClientRequest> deleteUrl(Uri url) => openUrl('DELETE', url);

  @override
  Future<HttpClientRequest> patch(String host, int port, String path) =>
      open('PATCH', host, port, path);

  @override
  Future<HttpClientRequest> patchUrl(Uri url) => openUrl('PATCH', url);

  @override
  Future<HttpClientRequest> head(String host, int port, String path) =>
      open('HEAD', host, port, path);

  @override
  Future<HttpClientRequest> headUrl(Uri url) => openUrl('HEAD', url);

  // Delegate remaining HttpClient members
  @override
  bool get autoUncompress => _inner.autoUncompress;
  @override
  set autoUncompress(bool value) => _inner.autoUncompress = value;

  @override
  Duration? get connectionTimeout => _inner.connectionTimeout;
  @override
  set connectionTimeout(Duration? value) => _inner.connectionTimeout = value;

  @override
  Duration get idleTimeout => _inner.idleTimeout;
  @override
  set idleTimeout(Duration value) => _inner.idleTimeout = value;

  @override
  int? get maxConnectionsPerHost => _inner.maxConnectionsPerHost;
  @override
  set maxConnectionsPerHost(int? value) => _inner.maxConnectionsPerHost = value;

  @override
  String? get userAgent => _inner.userAgent;
  @override
  set userAgent(String? value) => _inner.userAgent = value;

  @override
  void addCredentials(
    Uri url,
    String realm,
    HttpClientCredentials credentials,
  ) => _inner.addCredentials(url, realm, credentials);

  @override
  void addProxyCredentials(
    String host,
    int port,
    String realm,
    HttpClientCredentials credentials,
  ) => _inner.addProxyCredentials(host, port, realm, credentials);

  @override
  set authenticate(
    Future<bool> Function(Uri url, String scheme, String? realm)? f,
  ) => _inner.authenticate = f;

  @override
  set authenticateProxy(
    Future<bool> Function(String host, int port, String scheme, String? realm)?
    f,
  ) => _inner.authenticateProxy = f;

  @override
  set badCertificateCallback(
    bool Function(X509Certificate cert, String host, int port)? callback,
  ) => _inner.badCertificateCallback = callback;

  @override
  set connectionFactory(
    Future<ConnectionTask<Socket>> Function(
      Uri url,
      String? proxyHost,
      int? proxyPort,
    )?
    f,
  ) => _inner.connectionFactory = f;

  @override
  set findProxy(String Function(Uri url)? f) => _inner.findProxy = f;

  @override
  set keyLog(Function(String line)? callback) => _inner.keyLog = callback;

  @override
  void close({bool force = false}) => _inner.close(force: force);
}

class _InterceptingHttpClientRequest implements HttpClientRequest {
  final Uri _requestUri;
  final HttpClientRequest _inner;

  _InterceptingHttpClientRequest(this._requestUri, this._inner);

  Future<HttpClientResponse> _inspectIfNeeded(
    HttpClientResponse response,
  ) async {
    final code = response.statusCode;
    if (code != 401 && code != 403) {
      return response;
    }

    final chunks = <List<int>>[];
    await for (final chunk in response) {
      chunks.add(chunk);
    }
    final allBytes = chunks.expand((c) => c).toList(growable: false);

    if (allBytes.isNotEmpty) {
      try {
        final bodyText = utf8.decode(allBytes, allowMalformed: true);
        final decoded = jsonDecode(bodyText);
        if (decoded is Map<String, dynamic>) {
          if (code == 403) {
            PlanUpgradePromptService.handleForbiddenPayload(decoded);
          } else if (code == 401) {
            final rawMsg = decoded['message'];
            final msg = rawMsg is List
                ? rawMsg.map((e) => e.toString()).join(' ')
                : rawMsg?.toString();
            unawaited(
              PlanUpgradePromptService.handleUnauthorizedPayload(
                requestPath: _requestUri.path,
                message: msg,
              ),
            );
          }
        }
      } catch (_) {}
    } else if (code == 401) {
      unawaited(
        PlanUpgradePromptService.handleUnauthorizedPayload(
          requestPath: _requestUri.path,
        ),
      );
    }

    return _ReplayHttpClientResponse(response, allBytes);
  }

  @override
  Future<HttpClientResponse> close() async {
    final res = await _inner.close();
    return _inspectIfNeeded(res);
  }

  @override
  Future<HttpClientResponse> get done async {
    final res = await _inner.done;
    return _inspectIfNeeded(res);
  }

  @override
  Encoding get encoding => _inner.encoding;
  @override
  set encoding(Encoding value) => _inner.encoding = value;

  @override
  bool get bufferOutput => _inner.bufferOutput;
  @override
  set bufferOutput(bool value) => _inner.bufferOutput = value;

  @override
  int get contentLength => _inner.contentLength;
  @override
  set contentLength(int value) => _inner.contentLength = value;

  @override
  bool get followRedirects => _inner.followRedirects;
  @override
  set followRedirects(bool value) => _inner.followRedirects = value;

  @override
  int get maxRedirects => _inner.maxRedirects;
  @override
  set maxRedirects(int value) => _inner.maxRedirects = value;

  @override
  bool get persistentConnection => _inner.persistentConnection;
  @override
  set persistentConnection(bool value) => _inner.persistentConnection = value;

  @override
  HttpConnectionInfo? get connectionInfo => _inner.connectionInfo;
  @override
  List<Cookie> get cookies => _inner.cookies;
  @override
  HttpHeaders get headers => _inner.headers;
  @override
  String get method => _inner.method;
  @override
  Uri get uri => _inner.uri;

  @override
  void abort([Object? exception, StackTrace? stackTrace]) =>
      _inner.abort(exception, stackTrace);
  @override
  void add(List<int> data) => _inner.add(data);
  @override
  void addError(Object error, [StackTrace? stackTrace]) =>
      _inner.addError(error, stackTrace);
  @override
  Future addStream(Stream<List<int>> stream) => _inner.addStream(stream);
  @override
  Future flush() => _inner.flush();
  @override
  void write(Object? object) => _inner.write(object);
  @override
  void writeAll(Iterable objects, [String separator = '']) =>
      _inner.writeAll(objects, separator);
  @override
  void writeCharCode(int charCode) => _inner.writeCharCode(charCode);
  @override
  void writeln([Object? object = '']) => _inner.writeln(object);
}

class _ReplayHttpClientResponse extends StreamView<List<int>>
    implements HttpClientResponse {
  final HttpClientResponse _inner;

  _ReplayHttpClientResponse(this._inner, List<int> bytes)
    : super(
        bytes.isEmpty
            ? const Stream<List<int>>.empty()
            : Stream<List<int>>.value(bytes),
      );

  @override
  X509Certificate? get certificate => _inner.certificate;
  @override
  HttpClientResponseCompressionState get compressionState =>
      _inner.compressionState;
  @override
  HttpConnectionInfo? get connectionInfo => _inner.connectionInfo;
  @override
  int get contentLength => _inner.contentLength;
  @override
  List<Cookie> get cookies => _inner.cookies;
  @override
  Future<Socket> detachSocket() => _inner.detachSocket();
  @override
  HttpHeaders get headers => _inner.headers;
  @override
  bool get isRedirect => _inner.isRedirect;
  @override
  bool get persistentConnection => _inner.persistentConnection;
  @override
  String get reasonPhrase => _inner.reasonPhrase;
  @override
  Future<HttpClientResponse> redirect([
    String? method,
    Uri? url,
    bool? followLoops,
  ]) => _inner.redirect(method, url, followLoops);
  @override
  List<RedirectInfo> get redirects => _inner.redirects;
  @override
  int get statusCode => _inner.statusCode;
}
