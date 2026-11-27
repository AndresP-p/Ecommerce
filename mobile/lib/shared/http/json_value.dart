/// Strict shared protocol readers: malformed server data never becomes success.
abstract final class JsonValue {
  static Map<String, dynamic> object(Object? value) =>
      value is Map<String, dynamic>
      ? value
      : throw const FormatException('Expected object');
  static List<dynamic> array(Object? value) => value is List<dynamic>
      ? value
      : throw const FormatException('Expected array');
  static String text(Object? value) => value is String && value.isNotEmpty
      ? value
      : throw const FormatException('Expected text');
  static int integer(Object? value) =>
      value is int ? value : throw const FormatException('Expected integer');
  static double number(Object? value) => value is num && value.isFinite
      ? value.toDouble()
      : throw const FormatException('Expected finite number');
}
