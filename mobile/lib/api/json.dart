/// Обёртка над JSON-объектом ответа с типизированными геттерами.
/// Для второстепенных сущностей (олимпиады, рейтинг, учителя, админка) вместо отдельных классов.
extension type J(Map<String, dynamic> map) implements Object {
  int i(String key) => (map[key] as num?)?.toInt() ?? 0;
  int? iN(String key) => (map[key] as num?)?.toInt();
  double d(String key) => (map[key] as num?)?.toDouble() ?? 0;
  double? dN(String key) => (map[key] as num?)?.toDouble();
  String s(String key) => map[key] == null ? '' : '${map[key]}';
  String? sN(String key) {
    final value = map[key];
    if (value == null) return null;
    final text = '$value';
    return text.isEmpty ? null : text;
  }

  bool b(String key) => map[key] == true;
  bool? bN(String key) => map[key] as bool?;
  DateTime? t(String key) => DateTime.tryParse(s(key))?.toLocal();
  J o(String key) => J(_asMap(map[key]) ?? <String, dynamic>{});
  J? oN(String key) {
    final m = _asMap(map[key]);
    return m == null ? null : J(m);
  }

  List<J> l(String key) => [
        for (final item in (map[key] as List? ?? const []))
          if (_asMap(item) != null) J(_asMap(item)!),
      ];
  List<String> ls(String key) => [for (final item in (map[key] as List? ?? const [])) '$item'];
  List<int> li(String key) => [for (final item in (map[key] as List? ?? const [])) (item as num).toInt()];
  bool has(String key) => map[key] != null;
}

Map<String, dynamic>? _asMap(Object? value) => value is Map ? value.cast<String, dynamic>() : null;

List<J> jList(Object? data) => [
      for (final item in (data as List? ?? const []))
        if (item is Map) J(item.cast<String, dynamic>()),
    ];
