import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// SharedPreferences 및 로컬 파일 스토리지 유틸리티.
class StorageUtils {
  StorageUtils._();

  static SharedPreferences? _prefs;

  /// SharedPreferences 초기화
  static Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  /// 앱 문서 또는 임시 캐시 내 파일 경로 반환
  static Future<String> getFilePath(String fileName, {bool inCache = false}) async {
    final directory = inCache
        ? await getTemporaryDirectory()
        : await getApplicationDocumentsDirectory();
    return '${directory.path}/$fileName';
  }

  /// 파일 존재 여부 확인
  static Future<bool> fileExists(String filePath) async {
    final file = File(filePath);
    return file.exists();
  }

  /// 텍스트 파일 읽기
  static Future<String?> readTextFile(String filePath) async {
    try {
      final file = File(filePath);
      if (await file.exists()) {
        return await file.readAsString();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// 텍스트 파일 쓰기
  static Future<bool> writeTextFile(String filePath, String content) async {
    try {
      final file = File(filePath);
      await file.writeAsString(content);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 파일 크기 조회 (바이트)
  static Future<int?> getFileSize(String filePath) async {
    try {
      final file = File(filePath);
      if (await file.exists()) {
        return await file.length();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// 파일 삭제
  static Future<bool> deleteFile(String filePath) async {
    try {
      final file = File(filePath);
      if (await file.exists()) {
        await file.delete();
      }
      return true;
    } catch (_) {
      return false;
    }
  }
}
