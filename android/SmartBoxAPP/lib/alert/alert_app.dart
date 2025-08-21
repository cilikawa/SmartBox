import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest.dart' as tz;

class AppAlert {
  final FlutterLocalNotificationsPlugin _flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;

  Future<void> initialize() async {
    if (_isInitialized) return;

    // 初始化时区数据
    tz.initializeTimeZones();

    const androidSettings = AndroidInitializationSettings('@mipmap/launcher_icon');
    final initializationSettings = const InitializationSettings(android: androidSettings);
    
    try {
      final initResult = await _flutterLocalNotificationsPlugin.initialize(
        initializationSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) async {
          print('通知被点击: ${response.payload}');
        },
      );

      if (initResult == null || !initResult) {
        throw Exception('通知初始化失败');
      }
      
      // 为Android创建通知渠道
      final androidPlatformChannelSpecifics = const AndroidNotificationChannel(
        'medicine_reminder',
        '用药提醒',
        description: '用药提醒通知',
        importance: Importance.high,
        playSound: true,
        enableVibration: true,
        showBadge: true,
      );

      await _flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(androidPlatformChannelSpecifics);

      _isInitialized = true;
      print('通知初始化成功');
    } catch (e) {
      print('通知初始化失败: $e');
      throw Exception('通知初始化失败: $e');
    }
  }

  Future<bool> requestPermissions() async {
    try {
      print('开始请求通知权限...');
      
      // 请求通知权限
      final notificationStatus = await Permission.notification.status;
      print('当前通知权限状态: $notificationStatus');
      
      if (!notificationStatus.isGranted) {
        final notificationResult = await Permission.notification.request();
        print('通知权限请求结果: $notificationResult');
        if (!notificationResult.isGranted) {
          print('通知权限被拒绝');
          return false;
        }
      }

      // 检查系统级通知是否启用
      final androidImpl = _flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      
      if (androidImpl != null) {
        final areNotificationsEnabled = await androidImpl.areNotificationsEnabled() ?? false;
        print('系统通知是否启用: $areNotificationsEnabled');
        
        if (!areNotificationsEnabled) {
          print('系统通知未启用');
          return false;
        }
      }

      // 请求精确定时器权限（Android 12+）
      final alarmStatus = await Permission.scheduleExactAlarm.status;
      print('当前精确定时器权限状态: $alarmStatus');
      
      if (!alarmStatus.isGranted) {
        final alarmResult = await Permission.scheduleExactAlarm.request();
        print('精确定时器权限请求结果: $alarmResult');
        if (!alarmResult.isGranted) {
          print('精确定时器权限被拒绝');
          return false;
        }
      }

      print('所有权限检查通过');
      return true;
    } catch (e) {
      print('权限请求失败: $e');
      return false;
    }
  }

  Future<void> scheduleReminders({
    required List<DateTime> dates,
    required int medicineId,
    required String title,
    required String message,
    required int advanceMinutes,
  }) async {
    try {
      print('开始设置应用提醒...');
      
      if (!_isInitialized) {
        await initialize();
      }

      // 再次检查权限
      final hasPermissions = await requestPermissions();
      if (!hasPermissions) {
        throw Exception('通知权限未开启或被拒绝');
      }

      // 先取消该药品的所有现有提醒
      await cancelReminders(medicineId);

      int successCount = 0;
      List<String> failedTimes = [];
      final now = DateTime.now();

      print('准备设置 ${dates.length} 个提醒');

      for (int i = 0; i < dates.length; i++) {
        try {
          final date = dates[i];
          final scheduledDate = date.subtract(Duration(minutes: advanceMinutes));
          
          print('设置提醒 $i: 原时间=${date}, 提前${advanceMinutes}分钟后=${scheduledDate}');
          
          // 确保通知时间在未来
          if (scheduledDate.isAfter(now)) {
            final notificationId = medicineId * 1000 + i;
            
            // 计算延迟时间（毫秒）
            final delayMs = scheduledDate.difference(now).inMilliseconds;
            
            if (delayMs > 0) {
              // 使用Future.delayed + show的方式来避免zonedSchedule的问题
              _scheduleDelayedNotification(
                notificationId,
                title,
                message,
                delayMs,
              );
              
              successCount++;
              print('提醒 $i 设置成功，ID: $notificationId, 延迟: ${delayMs}ms');
            } else {
              print('提醒 $i 时间已过，跳过');
            }
          } else {
            print('提醒 $i 时间已过，跳过: ${scheduledDate}');
          }
        } catch (e) {
          print('设置提醒 $i 失败: $e');
          failedTimes.add(dates[i].toString());
        }
      }

      print('提醒设置完成，成功: $successCount, 失败: ${failedTimes.length}');

      if (successCount == 0) {
        throw Exception('没有成功设置任何提醒');
      } else if (failedTimes.isNotEmpty) {
        throw Exception('部分提醒设置失败: ${failedTimes.join(", ")}');
      }
    } catch (e) {
      print('设置应用提醒失败: $e');
      throw e;
    }
  }

  // 新增：使用延迟的方式发送通知
  void _scheduleDelayedNotification(int id, String title, String message, int delayMs) {
    Future.delayed(Duration(milliseconds: delayMs), () async {
      try {
        const androidDetails = AndroidNotificationDetails(
          'medicine_reminder',
          '用药提醒',
          channelDescription: '用药提醒通知',
          importance: Importance.high,
          priority: Priority.high,
          showWhen: true,
          autoCancel: true,
          enableVibration: true,
          playSound: true,
          icon: '@mipmap/launcher_icon',
          channelShowBadge: true,
          visibility: NotificationVisibility.public,
        );

        const notificationDetails = NotificationDetails(
          android: androidDetails,
        );
        
        await _flutterLocalNotificationsPlugin.show(
          id,
          title,
          message,
          notificationDetails,
        );
        
        print('延迟通知已发送，ID: $id');
      } catch (e) {
        print('延迟通知发送失败: $e');
      }
    });
  }

  Future<void> cancelReminders(int medicineId) async {
    try {
      // 取消该药品的所有提醒（1000个可能的ID）
      for (int i = 0; i < 1000; i++) {
        await _flutterLocalNotificationsPlugin.cancel(medicineId * 1000 + i);
      }
      print('已取消药品 $medicineId 的所有提醒');
    } catch (e) {
      print('取消提醒失败: $e');
    }
  }
} 