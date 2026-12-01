/// Приводит адрес сервера к виду `http(s)://host[:port]` без слеша на конце.
/// Возвращает null, если адрес не похож на сервер.
String? normalizeServerUrl(String raw) {
  var url = raw.trim();
  if (url.isEmpty) return null;
  if (!url.contains('://')) url = 'http://$url';
  while (url.endsWith('/')) {
    url = url.substring(0, url.length - 1);
  }
  if (url.endsWith('/api')) url = url.substring(0, url.length - 4);
  final uri = Uri.tryParse(url);
  if (uri == null || uri.host.isEmpty || (uri.scheme != 'http' && uri.scheme != 'https')) return null;
  return url;
}
