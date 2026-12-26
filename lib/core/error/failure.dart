/// Typed failures of the data layer, each with a text for the reader.
sealed class Failure implements Exception {
  const Failure(this.message);

  final String message;

  @override
  String toString() => message;
}

final class NetworkFailure extends Failure {
  const NetworkFailure([
    super.message = 'You seem to be offline. Check your connection.',
  ]);
}

final class TimeoutFailure extends Failure {
  const TimeoutFailure([
    super.message = 'The library took too long to answer. Try again.',
  ]);
}

final class ServerFailure extends Failure {
  const ServerFailure([
    super.message = 'The library is not answering right now. Try again soon.',
  ]);
}

final class RateLimitFailure extends Failure {
  const RateLimitFailure([
    super.message = 'Too many searches at once. Wait a moment and try again.',
  ]);
}

final class UnknownFailure extends Failure {
  const UnknownFailure([super.message = 'Something went wrong. Try again.']);
}
