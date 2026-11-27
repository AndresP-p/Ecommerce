final _operationPattern = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

void validateOperationId(String value) {
  if (!_operationPattern.hasMatch(value) ||
      value == '00000000-0000-0000-0000-000000000000') {
    throw ArgumentError('Invalid operation');
  }
}
