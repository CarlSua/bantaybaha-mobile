/// Base failure class for error handling.
abstract class Failure {
  final String message;
  const Failure(this.message);
}

/// Network-related failures.
class NetworkFailure extends Failure {
  const NetworkFailure(super.message);
}

/// Authentication-related failures.
class AuthFailure extends Failure {
  const AuthFailure(super.message);
}

/// Location-related failures.
class LocationFailure extends Failure {
  const LocationFailure(super.message);
}

/// Data-related failures.
class DataFailure extends Failure {
  const DataFailure(super.message);
}

