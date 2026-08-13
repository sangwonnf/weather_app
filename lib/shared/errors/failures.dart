import 'package:equatable/equatable.dart';

enum FailureCode {
  server,
  cache,
  network,
  location,
  permission,
  validation,
  unknown,
}

/// App-owned failure contract. Presentation maps [code] to localized copy.
abstract class Failure extends Equatable {
  final FailureCode code;
  final String? diagnosticMessage;

  const Failure({
    required this.code,
    this.diagnosticMessage,
  });

  /// Backward-compatible diagnostic access for callers that need it.
  String get message => diagnosticMessage ?? code.name;

  @override
  List<Object?> get props => [code, diagnosticMessage];
}

class ServerFailure extends Failure {
  final int? statusCode;

  const ServerFailure({
    this.statusCode,
    String? message,
  }) : super(code: FailureCode.server, diagnosticMessage: message);

  @override
  List<Object?> get props => [code, diagnosticMessage, statusCode];
}

class CacheFailure extends Failure {
  const CacheFailure({String? message})
    : super(code: FailureCode.cache, diagnosticMessage: message);
}

class NetworkFailure extends Failure {
  const NetworkFailure({String? message})
    : super(code: FailureCode.network, diagnosticMessage: message);
}

class LocationFailure extends Failure {
  const LocationFailure({String? message})
    : super(code: FailureCode.location, diagnosticMessage: message);
}

class PermissionFailure extends Failure {
  const PermissionFailure({String? message})
    : super(code: FailureCode.permission, diagnosticMessage: message);
}

class ValidationFailure extends Failure {
  final Map<String, String>? errors;

  const ValidationFailure({
    this.errors,
    String? message,
  }) : super(code: FailureCode.validation, diagnosticMessage: message);

  @override
  List<Object?> get props => [code, diagnosticMessage, errors ?? const {}];
}

class UnknownFailure extends Failure {
  const UnknownFailure({String? message})
    : super(code: FailureCode.unknown, diagnosticMessage: message);
}
