import 'dart:convert';
import 'dart:async';
import '../http.dart' as http;

class BoxAlert {
  final http.AliyunIoTClient _client = http.AliyunIoTClient();
  final List<Timer> _activeTimers = [];

  // 查询设备数据，获取药品信息
  Future<Map<String, dynamic>> queryDeviceData() async {
    try {
      final result = await _client.QueryDevicePropertyStatus(
        onProgress: (page, totalPage) {
          print('正在查询第 $page 页...');
        },
      );
      // 解析返回的数据
      final rawJson = result['raw'] as String;
      if (rawJson.isNotEmpty) {
        final Map<String, dynamic> rawMap = json.decode(rawJson);
        final List<dynamic> idValueList = rawMap['Data']?['List']?['PropertyStatusInfo'] ?? [];
        return {
          'raw': rawJson,
          'idValueList': idValueList,
        };
      } else {
        return {
          'raw': '',
          'idValueList': <Map<String, dynamic>>[],
        };
      }
    } catch (e) {
      print('查询设备数据失败: $e');
      // 返回空数据，但保持数据结构一致
      return {
        'raw': '',
        'idValueList': <Map<String, dynamic>>[],
      };
    }
  }

  Future<void> scheduleReminders({
    required List<DateTime> dates,
    required int advanceMinutes,
    bool nonBlocking = true,
  }) async {
    print('[药盒提醒] 开始设置药盒提醒，共 ${dates.length} 个时间点');
    
    final now = DateTime.now();
    int scheduledCount = 0;
    
    for (int i = 0; i < dates.length; i++) {
      final date = dates[i];
      final scheduledDate = date.subtract(Duration(minutes: advanceMinutes));
      
      print('[药盒提醒] 设置提醒 $i: 原时间=${_formatDateTime(date)}, 提前${advanceMinutes}分钟后=${_formatDateTime(scheduledDate)}');
      
      // 确保提醒时间在未来
      if (scheduledDate.isAfter(now)) {
        final delayDuration = scheduledDate.difference(now);
        
        // 创建定时器，在指定时间触发药盒提醒
        final timer = Timer(delayDuration, () async {
          print('[药盒提醒] ⏰ 提醒时间到！开始执行药盒提醒序列...');
          await _executeBoxAlertSequence(i);
        });
        
        _activeTimers.add(timer);
        scheduledCount++;
        
        print('[药盒提醒] ✅ 提醒 $i 已设置，将在 ${delayDuration.inSeconds} 秒后触发');
      } else {
        print('[药盒提醒] ⚠️ 提醒 $i 时间已过，跳过: ${_formatDateTime(scheduledDate)}');
      }
    }
    
    print('[药盒提醒] 🎯 药盒提醒设置完成，成功设置了 $scheduledCount 个定时器');
    
    if (scheduledCount == 0) {
      throw Exception('没有设置任何有效的药盒提醒');
    }
  }

  // 执行药盒提醒序列：发送alert=1，等待5秒，发送alert=0
  Future<void> _executeBoxAlertSequence(int reminderIndex) async {
    try {
      print('[药盒提醒] 🚨 执行提醒序列 $reminderIndex');
      
      // 步骤1：发送 alert=1 开始响铃
      print('[药盒提醒] 📡 发送开始信号: {"alert": 1}');
      final startResult = await _client.setDeviceProperty(key: 'alert', value: 1);
      
      if (startResult) {
        print('[药盒提醒] ✅ 开始信号发送成功，药盒开始响铃');
      } else {
        print('[药盒提醒] ❌ 开始信号发送失败');
        return; // 如果开始信号失败，就不继续了
      }

      // 步骤2：等待5秒
      print('[药盒提醒] ⏳ 等待5秒后发送停止信号...');
      await Future.delayed(const Duration(seconds: 5));
      
      // 步骤3：发送 alert=0 停止响铃
      print('[药盒提醒] 📡 发送停止信号: {"alert": 0}');
      final stopResult = await _client.setDeviceProperty(key: 'alert', value: 0);
      
      if (stopResult) {
        print('[药盒提醒] ✅ 停止信号发送成功，药盒停止响铃');
        print('[药盒提醒] 🎉 提醒序列 $reminderIndex 执行完成');
      } else {
        print('[药盒提醒] ❌ 停止信号发送失败');
        
        // 如果停止信号失败，再次尝试发送停止信号
        print('[药盒提醒] 🔄 重试发送停止信号...');
        await Future.delayed(const Duration(seconds: 1));
        final retryResult = await _client.setDeviceProperty(key: 'alert', value: 0);
        
        if (retryResult) {
          print('[药盒提醒] ✅ 重试成功，药盒停止响铃');
        } else {
          print('[药盒提醒] ❌ 重试失败，请手动检查药盒状态');
        }
      }
      
    } catch (e) {
      print('[药盒提醒] ❌ 执行提醒序列失败: $e');
      
      // 发生异常时，尝试发送停止信号确保药盒不会一直响铃
      try {
        print('[药盒提醒] 🛑 异常处理：尝试发送停止信号');
        await _client.setDeviceProperty(key: 'alert', value: 0);
        print('[药盒提醒] ✅ 异常停止信号发送成功');
      } catch (stopError) {
        print('[药盒提醒] ❌ 异常停止信号发送失败: $stopError');
      }
    }
  }

  // 取消所有药盒提醒
  void cancelAllReminders() {
    print('[药盒提醒] 🗑️ 取消所有药盒提醒定时器，共 ${_activeTimers.length} 个');
    for (final timer in _activeTimers) {
      timer.cancel();
    }
    _activeTimers.clear();
    print('[药盒提醒] ✅ 所有定时器已取消');
  }

  // 格式化日期时间用于日志显示
  String _formatDateTime(DateTime dateTime) {
    return '${dateTime.year}-${dateTime.month.toString().padLeft(2, '0')}-${dateTime.day.toString().padLeft(2, '0')} '
           '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}:${dateTime.second.toString().padLeft(2, '0')}';
  }

  // 获取当前活跃的提醒数量
  int get activeReminderCount => _activeTimers.length;

  // 析构时清理定时器
  void dispose() {
    cancelAllReminders();
  }
} 