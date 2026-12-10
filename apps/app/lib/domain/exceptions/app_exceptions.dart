class UnexpectedException implements Exception {}

class NetworkUnavailableException implements Exception {}

class InvalidInputException implements Exception {}

// A retried action reused its key with different input; the action must start over with a fresh key.
class OperationKeyReusedException implements Exception {}
