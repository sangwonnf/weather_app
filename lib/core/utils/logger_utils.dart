import 'dart:developer' as developer;
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'storage_utils.dart';

///
///
///     .
/// -
/// -
/// -
/// -
class LoggerUtils {
  LoggerUtils._();

  static const String _logFileName = 'app_logs.txt';
  static const int _maxLogSize = 5 * 1024 * 1024; // 5MB
  static const int _maxLogFiles = 5;

  static bool _isInitialized = false;
  static LogLevel _logLevel = LogLevel.info;
  static bool _enableFileLogging = kDebugMode;
  static bool _enableConsoleLogging = true;
  static final DateFormat _dateFormat = DateFormat('yyyy-MM-dd HH:mm:ss.SSS');
  static final RegExp _sensitiveParamPattern = RegExp(
    r'(serviceKey|authKey|apiKey|key|token|password|secret)=([^&\s]+)',
    caseSensitive: false,
  );

  ///
  static Future<void> init({
    LogLevel logLevel = LogLevel.info,
    bool? enableFileLogging,
    bool enableConsoleLogging = true,
  }) async {
    _logLevel = logLevel;
    _enableFileLogging = enableFileLogging ?? kDebugMode;
    _enableConsoleLogging = enableConsoleLogging;
    _isInitialized = true;

    if (_enableFileLogging) {
      await _rotateLogsIfNeeded();
    }

    info(
      'Logger initialized - Level: ${logLevel.name}, File: $_enableFileLogging, Console: $enableConsoleLogging',
    );
  }

  ///
  static void setLogLevel(LogLevel level) {
    _logLevel = level;
    info('Log level changed to: ${level.name}');
  }

  ///   /
  static void setFileLogging(bool enabled) {
    _enableFileLogging = enabled;
    info('File logging ${enabled ? 'enabled' : 'disabled'}');
  }

  ///   /
  static void setConsoleLogging(bool enabled) {
    _enableConsoleLogging = enabled;
    info('Console logging ${enabled ? 'enabled' : 'disabled'}');
  }

  /// Debug
  static void debug(
    String message, {
    String? tag,
    Object? error,
    StackTrace? stackTrace,
    Map<String, dynamic>? data,
  }) {
    _log(
      LogLevel.debug,
      message,
      tag: tag,
      error: error,
      stackTrace: stackTrace,
      data: data,
    );
  }

  /// Info
  static void info(
    String message, {
    String? tag,
    Object? error,
    StackTrace? stackTrace,
    Map<String, dynamic>? data,
  }) {
    _log(
      LogLevel.info,
      message,
      tag: tag,
      error: error,
      stackTrace: stackTrace,
      data: data,
    );
  }

  /// Warning
  static void warning(
    String message, {
    String? tag,
    Object? error,
    StackTrace? stackTrace,
    Map<String, dynamic>? data,
  }) {
    _log(
      LogLevel.warning,
      message,
      tag: tag,
      error: error,
      stackTrace: stackTrace,
      data: data,
    );
  }

  /// Error
  static void error(
    String message, {
    String? tag,
    Object? error,
    StackTrace? stackTrace,
    Map<String, dynamic>? data,
  }) {
    _log(
      LogLevel.error,
      message,
      tag: tag,
      error: error,
      stackTrace: stackTrace,
      data: data,
    );
  }

  /// Fatal
  static void fatal(
    String message, {
    String? tag,
    Object? error,
    StackTrace? stackTrace,
    Map<String, dynamic>? data,
  }) {
    _log(
      LogLevel.fatal,
      message,
      tag: tag,
      error: error,
      stackTrace: stackTrace,
      data: data,
    );
  }

  ///
  static void network(
    String method,
    String url, {
    int? statusCode,
    Duration? duration,
    Map<String, dynamic>? headers,
    Object? requestBody,
    Object? responseBody,
    Object? error,
  }) {
    final data = <String, dynamic>{
      'method': method,
      'url': url,
      if (statusCode != null) 'statusCode': statusCode,
      if (duration != null) 'duration': '${duration.inMilliseconds}ms',
      if (headers != null) 'headers': headers,
      if (requestBody != null) 'requestBody': requestBody,
      if (responseBody != null) 'responseBody': responseBody,
      if (error != null) 'error': error,
    };

    final level = error != null ? LogLevel.error : LogLevel.info;
    final message = error != null
        ? 'Network request failed: $method $url'
        : 'Network request completed: $method $url';

    _log(level, message, tag: 'NETWORK', data: data);
  }

  ///
  static void performance(
    String operation,
    Duration duration, {
    Map<String, dynamic>? data,
  }) {
    final performanceData = <String, dynamic>{
      'operation': operation,
      'duration': '${duration.inMilliseconds}ms',
      if (data != null) ...data,
    };

    _log(
      LogLevel.info,
      'Performance: $operation took ${duration.inMilliseconds}ms',
      tag: 'PERFORMANCE',
      data: performanceData,
    );
  }

  ///
  static void userAction(
    String action, {
    String? screen,
    Map<String, dynamic>? data,
  }) {
    final actionData = <String, dynamic>{
      'action': action,
      if (screen != null) 'screen': screen,
      if (data != null) ...data,
    };

    _log(
      LogLevel.info,
      'User action: $action',
      tag: 'USER_ACTION',
      data: actionData,
    );
  }

  ///
  static void lifecycle(String event, {Map<String, dynamic>? data}) {
    _log(
      LogLevel.info,
      'App lifecycle: $event',
      tag: 'LIFECYCLE',
      data: data,
    );
  }

  ///
  static void database(
    String operation, {
    String? table,
    Object? query,
    Duration? duration,
    Object? error,
  }) {
    final dbData = <String, dynamic>{
      'operation': operation,
      if (table != null) 'table': table,
      if (query != null) 'query': query,
      if (duration != null) 'duration': '${duration.inMilliseconds}ms',
      if (error != null) 'error': error,
    };

    final level = error != null ? LogLevel.error : LogLevel.debug;
    final message = error != null
        ? 'Database operation failed: $operation'
        : 'Database operation: $operation';

    _log(level, message, tag: 'DATABASE', data: dbData);
  }

  ///
  static void cache(
    String operation,
    String key, {
    bool hit = false,
    Duration? duration,
    Object? error,
  }) {
    final cacheData = <String, dynamic>{
      'operation': operation,
      'key': key,
      'hit': hit,
      if (duration != null) 'duration': '${duration.inMilliseconds}ms',
      if (error != null) 'error': error,
    };

    final level = error != null ? LogLevel.error : LogLevel.debug;
    final message = error != null
        ? 'Cache operation failed: $operation'
        : 'Cache ${hit ? 'hit' : 'miss'}: $operation';

    _log(level, message, tag: 'CACHE', data: cacheData);
  }

  ///
  static void memory({String? context, Map<String, dynamic>? data}) {
    final memoryData = <String, dynamic>{
      if (context != null) 'context': context,
      if (data != null) ...data,
    };

    _log(
      LogLevel.debug,
      'Memory usage${context != null ? ' ($context)' : ''}',
      tag: 'MEMORY',
      data: memoryData,
    );
  }

  ///
  static void security(
    String event, {
    String? userId,
    String? action,
    bool success = true,
    Object? error,
  }) {
    final securityData = <String, dynamic>{
      'event': event,
      if (userId != null) 'userId': userId,
      if (action != null) 'action': action,
      'success': success,
      if (error != null) 'error': error,
    };

    final level = success ? LogLevel.info : LogLevel.warning;
    final message = 'Security event: $event ${success ? 'succeeded' : 'failed'}';

    _log(level, message, tag: 'SECURITY', data: securityData);
  }

  static String _redactSensitive(String input) {
    return input.replaceAllMapped(
      _sensitiveParamPattern,
      (match) => '${match.group(1)}=***',
    );
  }

  ///
  static void _log(
    LogLevel level,
    String message, {
    String? tag,
    Object? error,
    StackTrace? stackTrace,
    Map<String, dynamic>? data,
  }) {
    if (!_isInitialized) {
      developer.log('Logger not initialized. Call LoggerUtils.init() first.');
      return;
    }

    if (level.index < _logLevel.index) {
      return; //
    }

    final timestamp = _dateFormat.format(DateTime.now());
    final logTag = tag ?? _getCallerInfo();
    final safeMessage = _redactSensitive(message);

    String logMessage =
        '[$timestamp] [${level.name.toUpperCase()}] [$logTag] $safeMessage';

    if (data != null && data.isNotEmpty) {
      logMessage += '\nData: ${_formatData(data)}';
    }

    if (error != null) {
      logMessage += '\nError: ${_redactSensitive(error.toString())}';
    }

    if (stackTrace != null) {
      logMessage += '\nStackTrace: ${_redactSensitive(stackTrace.toString())}';
    }

    //
    if (_enableConsoleLogging) {
      _logToConsole(level, logMessage);
    }

    //
    if (_enableFileLogging) {
      _logToFile(logMessage);
    }
  }

  ///
  static void _logToConsole(LogLevel level, String message) {
    switch (level) {
      case LogLevel.debug:
        if (kDebugMode) developer.log(message, level: 500);
        break;
      case LogLevel.info:
        if (kDebugMode) developer.log(message, level: 800);
        break;
      case LogLevel.warning:
        if (kDebugMode) developer.log(message, level: 900);
        break;
      case LogLevel.error:
        if (kDebugMode) developer.log(message, level: 1000);
        break;
      case LogLevel.fatal:
        if (kDebugMode) developer.log(message, level: 1200);
        break;
    }
  }

  ///
  static void _logToFile(String message) {
    try {
      _writeLogToFile(message);
    } catch (e) {
      if (kDebugMode) {
        developer.log('Failed to write log to file: $e');
      }
    }
  }

  ///
  static Future<void> _writeLogToFile(String message) async {
    try {
      final logPath = await StorageUtils.getFilePath(_logFileName);
      final file = File(logPath);

      await file.writeAsString(
        '$message\n',
        mode: FileMode.append,
      );

      //
      await _rotateLogsIfNeeded();
    } catch (e) {
      //      (  )
    }
  }

  ///
  static Future<void> _rotateLogsIfNeeded() async {
    try {
      final logPath = await StorageUtils.getFilePath(_logFileName);
      final file = File(logPath);

      if (await file.exists()) {
        final fileSize = await file.length();

        if (fileSize > _maxLogSize) {
          await _rotateLogFiles();
        }
      }
    } catch (e) {
      //
    }
  }

  ///
  static Future<void> _rotateLogFiles() async {
    try {
      //
      for (int i = _maxLogFiles - 1; i >= 1; i--) {
        final oldPath = await StorageUtils.getFilePath('$_logFileName.$i');
        final newPath = await StorageUtils.getFilePath('$_logFileName.${i + 1}');

        final oldFile = File(oldPath);
        if (await oldFile.exists()) {
          if (i == _maxLogFiles - 1) {
            await oldFile.delete(); //
          } else {
            await oldFile.rename(newPath); //
          }
        }
      }

      //    .1
      final currentPath = await StorageUtils.getFilePath(_logFileName);
      final archivedPath = await StorageUtils.getFilePath('$_logFileName.1');

      final currentFile = File(currentPath);
      if (await currentFile.exists()) {
        await currentFile.rename(archivedPath);
      }
    } catch (e) {
      //
    }
  }

  ///
  static String _getCallerInfo() {
    final stackTrace = StackTrace.current;
    final frames = stackTrace.toString().split('\n');

    // LoggerUtils
    for (final frame in frames) {
      if (!frame.contains('LoggerUtils') &&
          !frame.contains('dart:core') &&
          frame.trim().isNotEmpty) {
        final match = RegExp(r'([^/\\]+\.dart):(\d+)').firstMatch(frame);
        if (match != null) {
          return '${match.group(1)}:${match.group(2)}';
        }
      }
    }

    return 'UNKNOWN';
  }

  ///
  static String _formatData(Map<String, dynamic> data) {
    final buffer = StringBuffer();

    data.forEach((key, value) {
      buffer.write('$key: ');
      final redacted = _redactSensitive(value.toString());
      if (redacted.length > 200) {
        buffer.write('${redacted.substring(0, 200)}...');
      } else {
        buffer.write(redacted);
      }
      buffer.write(', ');
    });

    String result = buffer.toString();
    if (result.endsWith(', ')) {
      result = result.substring(0, result.length - 2);
    }

    return result;
  }

  ///
  static Future<String?> readLogFile() async {
    try {
      final logPath = await StorageUtils.getFilePath(_logFileName);
      return await StorageUtils.readTextFile(logPath);
    } catch (e) {
      return null;
    }
  }

  ///
  static Future<List<String>> getLogFiles() async {
    try {
      final logFiles = <String>[];

      //
      final currentPath = await StorageUtils.getFilePath(_logFileName);
      if (await StorageUtils.fileExists(currentPath)) {
        logFiles.add(currentPath);
      }

      //
      for (int i = 1; i <= _maxLogFiles; i++) {
        final archivedPath = await StorageUtils.getFilePath('$_logFileName.$i');
        if (await StorageUtils.fileExists(archivedPath)) {
          logFiles.add(archivedPath);
        }
      }

      return logFiles;
    } catch (e) {
      return [];
    }
  }

  ///
  static Future<int> getLogFileSize() async {
    try {
      final logFiles = await getLogFiles();
      int totalSize = 0;

      for (final filePath in logFiles) {
        final size = await StorageUtils.getFileSize(filePath);
        totalSize += size ?? 0;
      }

      return totalSize;
    } catch (e) {
      return 0;
    }
  }

  ///
  static Future<bool> clearLogs() async {
    try {
      final logFiles = await getLogFiles();

      for (final filePath in logFiles) {
        await StorageUtils.deleteFile(filePath);
      }

      info('Log files cleared');
      return true;
    } catch (e) {
      error('Failed to clear log files', error: e);
      return false;
    }
  }

  ///
  static Future<String?> exportLogs() async {
    try {
      final logFiles = await getLogFiles();
      final buffer = StringBuffer();

      buffer.writeln('=== Weather App Logs Export ===');
      buffer.writeln('Export Date: ${DateTime.now()}');
      buffer.writeln('Total Files: ${logFiles.length}');
      buffer.writeln('');

      for (int i = 0; i < logFiles.length; i++) {
        final filePath = logFiles[i];
        final content = await StorageUtils.readTextFile(filePath);

        if (content != null) {
          buffer.writeln('=== Log File ${i + 1}: $filePath ===');
          buffer.writeln(content);
          buffer.writeln('');
        }
      }

      return buffer.toString();
    } catch (e) {
      error('Failed to export logs', error: e);
      return null;
    }
  }

  ///
  static Future<T> measurePerformance<T>(
    String operation,
    Future<T> Function() function, {
    String? tag,
    Map<String, dynamic>? data,
  }) async {
    final stopwatch = Stopwatch()..start();

    try {
      final result = await function();
      stopwatch.stop();

      performance(
        operation,
        stopwatch.elapsed,
        data: data,
      );

      return result;
    } catch (e, stackTrace) {
      stopwatch.stop();

      error(
        'Performance measurement failed for: $operation',
        tag: tag,
        error: e,
        stackTrace: stackTrace,
        data: {
          'operation': operation,
          'duration': '${stopwatch.elapsedMilliseconds}ms',
          if (data != null) ...data,
        },
      );

      rethrow;
    }
  }

  ///
  static T measurePerformanceSync<T>(
    String operation,
    T Function() function, {
    String? tag,
    Map<String, dynamic>? data,
  }) {
    final stopwatch = Stopwatch()..start();

    try {
      final result = function();
      stopwatch.stop();

      performance(
        operation,
        stopwatch.elapsed,
        data: data,
      );

      return result;
    } catch (e, stackTrace) {
      stopwatch.stop();

      error(
        'Performance measurement failed for: $operation',
        tag: tag,
        error: e,
        stackTrace: stackTrace,
        data: {
          'operation': operation,
          'duration': '${stopwatch.elapsedMilliseconds}ms',
          if (data != null) ...data,
        },
      );

      rethrow;
    }
  }

  ///
  static Future<LogStats> getLogStats() async {
    try {
      final logContent = await readLogFile();
      if (logContent == null) {
        return LogStats.empty();
      }

      final lines = logContent.split('\n');
      int debugCount = 0;
      int infoCount = 0;
      int warningCount = 0;
      int errorCount = 0;
      int fatalCount = 0;

      for (final line in lines) {
        if (line.contains('[DEBUG]')) {
          debugCount++;
        } else if (line.contains('[INFO]')) {
          infoCount++;
        } else if (line.contains('[WARNING]')) {
          warningCount++;
        } else if (line.contains('[ERROR]')) {
          errorCount++;
        } else if (line.contains('[FATAL]')) {
          fatalCount++;
        }
      }

      final totalSize = await getLogFileSize();
      final fileCount = (await getLogFiles()).length;

      return LogStats(
        debugCount: debugCount,
        infoCount: infoCount,
        warningCount: warningCount,
        errorCount: errorCount,
        fatalCount: fatalCount,
        totalSize: totalSize,
        fileCount: fileCount,
      );
    } catch (e) {
      return LogStats.empty();
    }
  }
}

///
enum LogLevel { debug, info, warning, error, fatal }

///
class LogStats {
  final int debugCount;
  final int infoCount;
  final int warningCount;
  final int errorCount;
  final int fatalCount;
  final int totalSize;
  final int fileCount;

  const LogStats({
    required this.debugCount,
    required this.infoCount,
    required this.warningCount,
    required this.errorCount,
    required this.fatalCount,
    required this.totalSize,
    required this.fileCount,
  });

  factory LogStats.empty() {
    return const LogStats(
      debugCount: 0,
      infoCount: 0,
      warningCount: 0,
      errorCount: 0,
      fatalCount: 0,
      totalSize: 0,
      fileCount: 0,
    );
  }

  int get totalCount => debugCount + infoCount + warningCount + errorCount + fatalCount;
  int get warningAndErrorCount => warningCount + errorCount + fatalCount;

  double get errorRate => totalCount > 0 ? warningAndErrorCount / totalCount : 0.0;

  @override
  String toString() {
    return 'LogStats('
        'total: $totalCount, '
        'debug: $debugCount, '
        'info: $infoCount, '
        'warning: $warningCount, '
        'error: $errorCount, '
        'fatal: $fatalCount, '
        'size: ${totalSize}B, '
        'files: $fileCount'
        ')';
  }
}
