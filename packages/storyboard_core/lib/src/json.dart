/// Strict readers that turn malformed input into [FormatException].
library;

Map<String, Object?> asObject(Object? value, String what) {
  if (value is Map<String, Object?>) return value;
  throw FormatException('$what must be an object');
}

List<Object?> asList(Object? value, String what) {
  if (value is List<Object?>) return value;
  throw FormatException('$what must be a list');
}

double asDouble(Object? value, String what) {
  if (value is num && value.isFinite) return value.toDouble();
  throw FormatException('$what must be a finite number');
}

int asInt(Object? value, String what) {
  if (value is int) return value;
  throw FormatException('$what must be an integer');
}

void checkVersion(Map<String, Object?> json, String what) {
  if (json['version'] != 1) {
    throw FormatException('$what has an unsupported version');
  }
}

/// Runs [build], reporting a rejected value as bad input.
T guarded<T>(T Function() build) {
  try {
    return build();
  } on ArgumentError catch (e) {
    throw FormatException('${e.name ?? 'value'}: ${e.message}');
  }
}
