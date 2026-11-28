import 'package:flutter/foundation.dart';

class AppLogger {
  AppLogger._();

  static void debug(String message) {
    if (kDebugMode) {
      debugPrint('[DEBUG] MindcueNotes: $message');
    }
  }

  static void info(String message) {
    if (kDebugMode) {
      debugPrint('[INFO] MindcueNotes: $message');
    }
  }

  static void warning(String message, [dynamic error, StackTrace? stackTrace]) {
    if (kDebugMode) {
      debugPrint('[WARNING] MindcueNotes: $message');
      if (error != null) debugPrint('Warning details: $error');
      if (stackTrace != null) debugPrint('StackTrace: $stackTrace');
    }
  }

  static void warn(String message, [dynamic error, StackTrace? stackTrace]) =>
      warning(message, error, stackTrace);

  static void error(String message, [dynamic error, StackTrace? stackTrace]) {
    if (kDebugMode) {
      debugPrint('[ERROR] MindcueNotes: $message');
      if (error != null) debugPrint('Error details: $error');
      if (stackTrace != null) debugPrint('StackTrace: $stackTrace');
    }
  }
}
