class ErrorResponse {
  final String status;
  final String code;
  final String message;

  const ErrorResponse({
    this.status = 'success',
    this.code = '200',
    this.message = '',
  });
}