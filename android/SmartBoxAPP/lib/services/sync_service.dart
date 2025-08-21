import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../database/database_helper.dart';

class SyncService {
  static const String _baseUrl = 'http://YOUR_SERVER_IP:8080/api'; // 请替换为您的服务器地址
  static const String _tokenKey = 'auth_token';
  static const String _userIdKey = 'user_id';
  static const String _syncVersionKey = 'sync_version';
  static const String _deviceIdKey = 'device_id';

  late SharedPreferences _prefs;
  bool _isInitialized = false;

  Future<void> init() async {
    if (!_isInitialized) {
      _prefs = await SharedPreferences.getInstance();
      _isInitialized = true;
    }
  }

  // 设置服务器地址
  static String get baseUrl => _baseUrl;

  // 生成设备ID
  Future<String> _getDeviceId() async {
    await init();
    String? deviceId = _prefs.getString(_deviceIdKey);
    if (deviceId == null) {
      deviceId = 'flutter_${DateTime.now().millisecondsSinceEpoch}';
      await _prefs.setString(_deviceIdKey, deviceId);
    }
    return deviceId;
  }

  // 获取认证token
  Future<String?> _getToken() async {
    await init();
    return _prefs.getString(_tokenKey);
  }

  // 保存认证token
  Future<void> _saveToken(String token) async {
    await init();
    await _prefs.setString(_tokenKey, token);
  }

  // 获取用户ID
  Future<String?> _getUserId() async {
    await init();
    return _prefs.getString(_userIdKey);
  }

  // 保存用户ID
  Future<void> _saveUserId(String userId) async {
    await init();
    await _prefs.setString(_userIdKey, userId);
  }

  // 获取同步版本
  Future<int> _getSyncVersion() async {
    await init();
    return _prefs.getInt(_syncVersionKey) ?? 0;
  }

  // 保存同步版本
  Future<void> _saveSyncVersion(int version) async {
    await init();
    await _prefs.setInt(_syncVersionKey, version);
  }

  // 构建请求头
  Future<Map<String, String>> _buildHeaders() async {
    final headers = {
      'Content-Type': 'application/json',
    };
    
    final token = await _getToken();
    if (token != null) {
      headers['Authorization'] = 'Bearer $token';
    }
    
    return headers;
  }

  // 用户登录/注册
  Future<bool> login({String? name, String? avatarUrl}) async {
    try {
      final deviceId = await _getDeviceId();
      
      final response = await http.post(
        Uri.parse('$_baseUrl/auth/login'),
        headers: await _buildHeaders(),
        body: jsonEncode({
          'device_id': deviceId,
          'device_type': 'flutter',
          'name': name,
          'avatar_url': avatarUrl,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['code'] == 200) {
          await _saveToken(data['data']['token']);
          await _saveUserId(data['data']['user_id']);
          await _saveSyncVersion(data['data']['sync_version']);
          return true;
        }
      }
      
      print('登录失败: ${response.body}');
      return false;
    } catch (e) {
      print('登录异常: $e');
      return false;
    }
  }

  // 上传用药提醒到云端
  Future<bool> syncRemindersToCloud() async {
    try {
      final userId = await _getUserId();
      final deviceId = await _getDeviceId();
      
      if (userId == null) {
        print('用户未登录，无法同步');
        return false;
      }

      // 获取本地提醒数据
      final dbHelper = DatabaseHelper();
      final localReminders = await dbHelper.getMedicines();
      
      if (localReminders.isEmpty) {
        print('没有需要同步的提醒');
        return true;
      }

      // 格式化提醒数据
      final reminders = localReminders.map((reminder) {
        return {
          'local_id': reminder['id'].toString(),
          'name': reminder['name'],
          'dose': reminder['dose'],
          'times': (reminder['times'] as String?)?.split(',') ?? [],
          'remind_type': reminder['remind_type'],
          'freq_days': reminder['freq_days'],
          'start_date': reminder['start_date'],
          'end_date': reminder['end_date'],
          'is_active': reminder['only_record'] == 0, // only_record为0表示活跃
        };
      }).toList();

      final syncVersion = await _getSyncVersion();
      
      final response = await http.post(
        Uri.parse('$_baseUrl/reminders/sync'),
        headers: await _buildHeaders(),
        body: jsonEncode({
          'user_id': userId,
          'device_id': deviceId,
          'reminders': reminders,
          'sync_version': syncVersion,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['code'] == 200) {
          // 更新同步版本
          await _saveSyncVersion(data['data']['new_sync_version']);
          print('同步成功，新版本: ${data['data']['new_sync_version']}');
          return true;
        }
      }
      
      print('同步失败: ${response.body}');
      return false;
    } catch (e) {
      print('同步异常: $e');
      return false;
    }
  }

  // 检查服务器连通性
  Future<bool> checkServerConnection() async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/../health'),
        headers: {'Content-Type': 'application/json'},
      ).timeout(const Duration(seconds: 5));
      
      return response.statusCode == 200;
    } catch (e) {
      print('服务器连通性检查失败: $e');
      return false;
    }
  }

  // 获取同步状态
  Future<Map<String, dynamic>> getSyncStatus() async {
    final userId = await _getUserId();
    final token = await _getToken();
    final syncVersion = await _getSyncVersion();
    final isLoggedIn = userId != null && token != null;
    final serverConnected = await checkServerConnection();
    
    return {
      'is_logged_in': isLoggedIn,
      'server_connected': serverConnected,
      'sync_version': syncVersion,
      'user_id': userId,
      'last_sync_time': _prefs.getString('last_sync_time'),
    };
  }

  // 自动同步（在添加/更新提醒后调用）
  Future<void> autoSync() async {
    try {
      final status = await getSyncStatus();
      if (status['is_logged_in'] && status['server_connected']) {
        await syncRemindersToCloud();
        await _prefs.setString('last_sync_time', DateTime.now().toIso8601String());
      }
    } catch (e) {
      print('自动同步失败: $e');
    }
  }

  // 清除同步数据（登出时调用）
  Future<void> clearSyncData() async {
    await init();
    await _prefs.remove(_tokenKey);
    await _prefs.remove(_userIdKey);
    await _prefs.remove(_syncVersionKey);
    await _prefs.remove('last_sync_time');
  }
}
