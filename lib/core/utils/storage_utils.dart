import 'dart:convert';
import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';

///  
/// 
///         .
/// - SharedPreferences 
/// -   
/// -  
/// -  
class StorageUtils {
  StorageUtils._();

  static SharedPreferences? _prefs;

  /// SharedPreferences 
  static Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  /// SharedPreferences  
  static SharedPreferences get prefs {
    if (_prefs == null) {
      throw StateError('StorageUtils not initialized. Call StorageUtils.init() first.');
    }
    return _prefs!;
  }

  // ============ SharedPreferences   ============

  ///  
  static Future<bool> setString(String key, String value) async {
    await init();
    return prefs.setString(key, value);
  }

  ///  
  static String? getString(String key, {String? defaultValue}) {
    return prefs.getString(key) ?? defaultValue;
  }

  ///  
  static Future<bool> setInt(String key, int value) async {
    await init();
    return prefs.setInt(key, value);
  }

  ///  
  static int? getInt(String key, {int? defaultValue}) {
    return prefs.getInt(key) ?? defaultValue;
  }

  ///  
  static Future<bool> setDouble(String key, double value) async {
    await init();
    return prefs.setDouble(key, value);
  }

  ///  
  static double? getDouble(String key, {double? defaultValue}) {
    return prefs.getDouble(key) ?? defaultValue;
  }

  ///  
  static Future<bool> setBool(String key, bool value) async {
    await init();
    return prefs.setBool(key, value);
  }

  ///  
  static bool? getBool(String key, {bool? defaultValue}) {
    return prefs.getBool(key) ?? defaultValue;
  }

  ///   
  static Future<bool> setStringList(String key, List<String> value) async {
    await init();
    return prefs.setStringList(key, value);
  }

  ///   
  static List<String>? getStringList(String key, {List<String>? defaultValue}) {
    return prefs.getStringList(key) ?? defaultValue;
  }

  /// JSON  
  static Future<bool> setJson(String key, Map<String, dynamic> value) async {
    final jsonString = jsonEncode(value);
    return setString(key, jsonString);
  }

  /// JSON  
  static Map<String, dynamic>? getJson(String key) {
    final jsonString = getString(key);
    if (jsonString == null) return null;
    
    try {
      return jsonDecode(jsonString) as Map<String, dynamic>;
    } catch (e) {
      return null;
    }
  }

  /// JSON  
  static Future<bool> setJsonList(String key, List<Map<String, dynamic>> value) async {
    final jsonString = jsonEncode(value);
    return setString(key, jsonString);
  }

  /// JSON  
  static List<Map<String, dynamic>>? getJsonList(String key) {
    final jsonString = getString(key);
    if (jsonString == null) return null;
    
    try {
      final decoded = jsonDecode(jsonString);
      if (decoded is List) {
        return decoded.cast<Map<String, dynamic>>();
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  ///   
  static Future<bool> remove(String key) async {
    await init();
    return prefs.remove(key);
  }

  ///   
  static Future<bool> clear() async {
    await init();
    return prefs.clear();
  }

  ///    
  static bool containsKey(String key) {
    return prefs.containsKey(key);
  }

  ///   
  static Set<String> getAllKeys() {
    return prefs.getKeys();
  }

  ///   
  static Set<String> getKeysByPattern(String pattern) {
    final regex = RegExp(pattern);
    return getAllKeys().where((key) => regex.hasMatch(key)).toSet();
  }

  ///   
  static Set<String> getKeysByPrefix(String prefix) {
    return getAllKeys().where((key) => key.startsWith(prefix)).toSet();
  }

  ///     
  static Future<void> removeByPrefix(String prefix) async {
    final keys = getKeysByPrefix(prefix);
    for (final key in keys) {
      await remove(key);
    }
  }

  // ============     ============

  ///    
  static Future<Directory> getAppDocumentsDirectory() async {
    return getApplicationDocumentsDirectory();
  }

  ///    
  static Future<Directory> getAppSupportDirectory() async {
    return getApplicationSupportDirectory();
  }

  ///   
  static Future<Directory> getTempDirectory() async {
    return getTemporaryDirectory();
  }

  ///   
  static Future<Directory?> getCacheDirectory() async {
    if (Platform.isIOS) {
      return getLibraryDirectory();
    } else {
      return getExternalCacheDirectories().then((dirs) => dirs?.first);
    }
  }

  ///   
  static Future<String> getFilePath(String fileName, {bool inCache = false}) async {
    final directory = inCache 
        ? await getTempDirectory()
        : await getAppDocumentsDirectory();
    return '${directory.path}/$fileName';
  }

  ///   
  static Future<String> getDirectoryPath(String dirName, {bool inCache = false}) async {
    final directory = inCache 
        ? await getTempDirectory()
        : await getAppDocumentsDirectory();
    final fullPath = '${directory.path}/$dirName';
    
    //   
    final dir = Directory(fullPath);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    
    return fullPath;
  }

  ///    
  static Future<bool> fileExists(String filePath) async {
    final file = File(filePath);
    return file.exists();
  }

  ///    
  static Future<bool> directoryExists(String dirPath) async {
    final directory = Directory(dirPath);
    return directory.exists();
  }

  ///   ()
  static Future<String?> readTextFile(String filePath) async {
    try {
      final file = File(filePath);
      if (await file.exists()) {
        return await file.readAsString();
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  ///   ()
  static Future<bool> writeTextFile(String filePath, String content) async {
    try {
      final file = File(filePath);
      await file.writeAsString(content);
      return true;
    } catch (e) {
      return false;
    }
  }

  ///   ()
  static Future<List<int>?> readBytesFile(String filePath) async {
    try {
      final file = File(filePath);
      if (await file.exists()) {
        return await file.readAsBytes();
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  ///   ()
  static Future<bool> writeBytesFile(String filePath, List<int> bytes) async {
    try {
      final file = File(filePath);
      await file.writeAsBytes(bytes);
      return true;
    } catch (e) {
      return false;
    }
  }

  /// JSON  
  static Future<Map<String, dynamic>?> readJsonFile(String filePath) async {
    final content = await readTextFile(filePath);
    if (content == null) return null;
    
    try {
      return jsonDecode(content) as Map<String, dynamic>;
    } catch (e) {
      return null;
    }
  }

  /// JSON  
  static Future<bool> writeJsonFile(String filePath, Map<String, dynamic> data) async {
    try {
      final jsonString = jsonEncode(data);
      return writeTextFile(filePath, jsonString);
    } catch (e) {
      return false;
    }
  }

  ///  
  static Future<bool> deleteFile(String filePath) async {
    try {
      final file = File(filePath);
      if (await file.exists()) {
        await file.delete();
      }
      return true;
    } catch (e) {
      return false;
    }
  }

  ///  
  static Future<bool> deleteDirectory(String dirPath, {bool recursive = false}) async {
    try {
      final directory = Directory(dirPath);
      if (await directory.exists()) {
        await directory.delete(recursive: recursive);
      }
      return true;
    } catch (e) {
      return false;
    }
  }

  ///  
  static Future<bool> copyFile(String sourcePath, String destinationPath) async {
    try {
      final sourceFile = File(sourcePath);
      if (await sourceFile.exists()) {
        await sourceFile.copy(destinationPath);
        return true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  ///  
  static Future<bool> moveFile(String sourcePath, String destinationPath) async {
    try {
      final sourceFile = File(sourcePath);
      if (await sourceFile.exists()) {
        await sourceFile.rename(destinationPath);
        return true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  ///   
  static Future<int?> getFileSize(String filePath) async {
    try {
      final file = File(filePath);
      if (await file.exists()) {
        return await file.length();
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  ///    
  static Future<DateTime?> getFileModifiedTime(String filePath) async {
    try {
      final file = File(filePath);
      if (await file.exists()) {
        final stat = await file.stat();
        return stat.modified;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  ///     
  static Future<List<FileSystemEntity>> listDirectoryContents(
    String dirPath, {
    bool recursive = false,
  }) async {
    try {
      final directory = Directory(dirPath);
      if (await directory.exists()) {
        return directory.list(recursive: recursive).toList();
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  ///    
  static Future<List<File>> listFiles(String dirPath, {bool recursive = false}) async {
    final contents = await listDirectoryContents(dirPath, recursive: recursive);
    return contents.whereType<File>().toList();
  }

  ///    
  static Future<List<Directory>> listDirectories(String dirPath, {bool recursive = false}) async {
    final contents = await listDirectoryContents(dirPath, recursive: recursive);
    return contents.whereType<Directory>().toList();
  }

  ///   
  static List<File> filterFilesByExtension(List<File> files, String extension) {
    return files.where((file) => file.path.toLowerCase().endsWith(extension.toLowerCase())).toList();
  }

  ///   
  static Future<int> calculateDirectorySize(String dirPath) async {
    int totalSize = 0;
    final files = await listFiles(dirPath, recursive: true);
    
    for (final file in files) {
      try {
        final size = await file.length();
        totalSize += size;
      } catch (e) {
        //    
      }
    }
    
    return totalSize;
  }

  // ============   ============

  ///   (  )
  static Future<bool> setCache(
    String key, 
    String value, {
    Duration? expiry,
  }) async {
    final cacheData = {
      'value': value,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
      'expiry': expiry?.inMilliseconds,
    };
    
    return setJson('cache_$key', cacheData);
  }

  ///   (  )
  static String? getCache(String key) {
    final cacheData = getJson('cache_$key');
    if (cacheData == null) return null;
    
    final timestamp = cacheData['timestamp'] as int?;
    final expiry = cacheData['expiry'] as int?;
    final value = cacheData['value'] as String?;
    
    if (timestamp == null || value == null) return null;
    
    //   
    if (expiry != null) {
      final expiryTime = timestamp + expiry;
      if (DateTime.now().millisecondsSinceEpoch > expiryTime) {
        remove('cache_$key'); //   
        return null;
      }
    }
    
    return value;
  }

  ///   
  static Future<void> clearCache() async {
    final cacheKeys = getKeysByPrefix('cache_');
    for (final key in cacheKeys) {
      await remove(key);
    }
  }

  ///   
  static Future<void> cleanExpiredCache() async {
    final cacheKeys = getKeysByPrefix('cache_');
    
    for (final key in cacheKeys) {
      final cacheData = getJson(key);
      if (cacheData == null) continue;
      
      final timestamp = cacheData['timestamp'] as int?;
      final expiry = cacheData['expiry'] as int?;
      
      if (timestamp != null && expiry != null) {
        final expiryTime = timestamp + expiry;
        if (DateTime.now().millisecondsSinceEpoch > expiryTime) {
          await remove(key);
        }
      }
    }
  }

  ///   
  static int getCacheSize() {
    final cacheKeys = getKeysByPrefix('cache_');
    return cacheKeys.length;
  }

  // ============   ============

  ///   
  static Future<bool> setSetting(String key, dynamic value) async {
    final settingsKey = 'setting_$key';
    
    if (value is String) {
      return setString(settingsKey, value);
    } else if (value is int) {
      return setInt(settingsKey, value);
    } else if (value is double) {
      return setDouble(settingsKey, value);
    } else if (value is bool) {
      return setBool(settingsKey, value);
    } else if (value is List<String>) {
      return setStringList(settingsKey, value);
    } else if (value is Map<String, dynamic>) {
      return setJson(settingsKey, value);
    } else {
      //   JSON 
      return setString(settingsKey, jsonEncode(value));
    }
  }

  ///   
  static T? getSetting<T>(String key, {T? defaultValue}) {
    final settingsKey = 'setting_$key';
    
    if (T == String) {
      return getString(settingsKey, defaultValue: defaultValue as String?) as T?;
    } else if (T == int) {
      return getInt(settingsKey, defaultValue: defaultValue as int?) as T?;
    } else if (T == double) {
      return getDouble(settingsKey, defaultValue: defaultValue as double?) as T?;
    } else if (T == bool) {
      return getBool(settingsKey, defaultValue: defaultValue as bool?) as T?;
    } else {
      final value = getString(settingsKey);
      if (value == null) return defaultValue;
      
      try {
        return jsonDecode(value) as T;
      } catch (e) {
        return defaultValue;
      }
    }
  }

  ///   
  static Future<void> clearSettings() async {
    final settingKeys = getKeysByPrefix('setting_');
    for (final key in settingKeys) {
      await remove(key);
    }
  }

  ///   
  static Map<String, dynamic> getAllSettings() {
    final settings = <String, dynamic>{};
    final settingKeys = getKeysByPrefix('setting_');
    
    for (final key in settingKeys) {
      final settingKey = key.substring('setting_'.length);
      final value = getString(key);
      
      if (value != null) {
        try {
          settings[settingKey] = jsonDecode(value);
        } catch (e) {
          settings[settingKey] = value;
        }
      }
    }
    
    return settings;
  }

  ///   
  static Future<bool> exportSettings(String filePath) async {
    final settings = getAllSettings();
    return writeJsonFile(filePath, settings);
  }

  ///   
  static Future<bool> importSettings(String filePath) async {
    final settings = await readJsonFile(filePath);
    if (settings == null) return false;
    
    for (final entry in settings.entries) {
      await setSetting(entry.key, entry.value);
    }
    
    return true;
  }

  // ============   ============

  ///     ()
  static Future<int> calculateStorageSize() async {
    int totalSize = 0;
    
    // SharedPreferences  ()
    final keys = getAllKeys();
    for (final key in keys) {
      final value = getString(key);
      if (value != null) {
        totalSize += value.length * 2; // UTF-16  2 
      }
    }
    
    //    
    final docsDir = await getAppDocumentsDirectory();
    totalSize += await calculateDirectorySize(docsDir.path);
    
    //   
    final cacheDir = await getCacheDirectory();
    if (cacheDir != null) {
      totalSize += await calculateDirectorySize(cacheDir.path);
    }
    
    return totalSize;
  }

  ///   
  static Future<void> cleanupStorage() async {
    await cleanExpiredCache();
    
    //   
    final tempDir = await getTempDirectory();
    final tempFiles = await listFiles(tempDir.path);
    
    for (final file in tempFiles) {
      try {
        final modifiedTime = await file.stat().then((stat) => stat.modified);
        final age = DateTime.now().difference(modifiedTime);
        
        // 7     
        if (age.inDays > 7) {
          await file.delete();
        }
      } catch (e) {
        //   
      }
    }
  }

  ///  
  static Future<bool> createBackup(String backupPath) async {
    try {
      final preferences = <String, dynamic>{};

      //  SharedPreferences
      for (final key in getAllKeys()) {
        if (!key.startsWith('setting_') && !key.startsWith('cache_')) {
          preferences[key] = getString(key);
        }
      }

      final backupData = {
        'settings': getAllSettings(),
        'preferences': preferences,
        'timestamp': DateTime.now().toIso8601String(),
      };

      return writeJsonFile(backupPath, backupData);
    } catch (e) {
      return false;
    }
  }

  ///  
  static Future<bool> restoreBackup(String backupPath) async {
    final backupData = await readJsonFile(backupPath);
    if (backupData == null) return false;
    
    try {
      //  
      final settings = backupData['settings'] as Map<String, dynamic>?;
      if (settings != null) {
        for (final entry in settings.entries) {
          await setSetting(entry.key, entry.value);
        }
      }
      
      //   
      final preferences = backupData['preferences'] as Map<String, dynamic>?;
      if (preferences != null) {
        for (final entry in preferences.entries) {
          await setString(entry.key, entry.value.toString());
        }
      }
      
      return true;
    } catch (e) {
      return false;
    }
  }
}