import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'dart:async';
import 'adddrug.dart';
import 'box.dart';
import 'addbox.dart';
import 'package:smartBoxAPP/database/database_helper.dart';
import 'package:smartBoxAPP/http.dart' as http;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/foundation.dart';
import 'login.dart';
import 'user.dart';
import 'tab_placeholder.dart';
import 'scan.dart';
import 'package:another_flushbar/flushbar.dart';
import 'druglog.dart';
import 'alert/alert_app.dart';
import 'report.dart';
import 'remind.dart';
import 'circle_reveal_route.dart';
import 'doctor.dart';
import 'taboo.dart';
import 'instructions.dart';
import 'airecognize.dart';
import 'ai_chat.dart';
import 'ai_reminder.dart';
import 'translation.dart';
import 'services/sync_service.dart';

class HomeScreen extends StatefulWidget {
  final bool hasDevice;
  const HomeScreen({super.key, this.hasDevice = true});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _selectedIndex = 0;
  final List<Map<String, dynamic>> _reminders = [];
  late DateTime _currentDate;
  late List<DateTime> _calendarDays;
  Timer? _dateUpdateTimer;
  Timer? _medicationCheckTimer;
  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();
  final AppAlert _appAlert = AppAlert();
  
  // 添加搜索栏焦点管理
  final FocusNode _searchFocusNode = FocusNode();
  final TextEditingController _searchController = TextEditingController();

  // 新增：所有tab页面
  List<Widget> _pages = [];

  // 新增：是否已添加设备
  late bool _hasDevice;
  
  // 功能栏页面控制
  final PageController _pageController = PageController();
  int _currentFunctionPage = 0;

  // 云同步服务
  final SyncService _syncService = SyncService();

  @override
  void initState() {
    super.initState();
    _currentDate = DateTime.now();
    _calendarDays = _getCurrentWeekDays(_currentDate);
    _hasDevice = widget.hasDevice;
    _loadMedicines();
    _initNotifications();
    _requestNotificationPermission();
    
    // 检查用户登录状态和设备状态
    _checkUserAndDeviceStatus();
    
    // 设置日历更新定时器，每分钟更新一次日期
    _dateUpdateTimer = Timer.periodic(const Duration(minutes: 1), (timer) {
      final now = DateTime.now();
      if (!_isSameDay(_currentDate, now)) {
        setState(() {
          _currentDate = now;
          _syncCalendarToToday();
        });
      }
    });

    // 设置药品提醒检查定时器，每分钟检查一次
    _medicationCheckTimer = Timer.periodic(const Duration(minutes: 1), (timer) {
      _checkMedicationTimes();
    });

    // 初始化药盒监控
    _initializeBoxMonitoring();



    // 添加应用生命周期观察者
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _dateUpdateTimer?.cancel();
    _medicationCheckTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _searchFocusNode.dispose();
    _searchController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      // 应用从后台返回前台时，检查药盒数据
      _initializeBoxMonitoring();
    }
  }

  Future<void> _requestNotificationPermission() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final status = await Permission.notification.status;
      if (!status.isGranted) {
        await Permission.notification.request();
      }
    }
  }

  Future<void> _initNotifications() async {
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );
    await flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        // 处理通知点击事件
        print('Notification clicked: ${response.payload}');
      },
    );
  }

  Future<void> _showNotification(String title, String body) async {
    try {
      const AndroidNotificationDetails androidPlatformChannelSpecifics =
          AndroidNotificationDetails(
        'medication_reminder',
        'Medication Reminder',
        channelDescription: 'Remind you to take medicine',
        importance: Importance.max,
        priority: Priority.high,
        showWhen: true,
        enableVibration: true,
        playSound: true,
      );
      const DarwinNotificationDetails iOSPlatformChannelSpecifics =
          DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );
      const NotificationDetails platformChannelSpecifics = NotificationDetails(
        android: androidPlatformChannelSpecifics,
        iOS: iOSPlatformChannelSpecifics,
      );
      
      print('Showing notification: $title - $body');
      await flutterLocalNotificationsPlugin.show(
        0,
        title,
        body,
        platformChannelSpecifics,
      );
      print('Notification shown successfully');
    } catch (e) {
      print('Error showing notification: $e');
    }
  }

  // 获取当前日期所在的7天区间（周一到周日）
  List<DateTime> _getCurrentWeekDays(DateTime date) {
    int weekday = date.weekday;
    DateTime firstDay = date.subtract(Duration(days: weekday - 1));
    return List.generate(7, (i) => firstDay.add(Duration(days: i)));
  }

  // 检查当前日期是否在_calendarDays区间，不在则切换
  void _syncCalendarToToday() {
    bool inRange = _calendarDays.any((d) => _isSameDay(d, _currentDate));
    if (!inRange) {
      setState(() {
        _calendarDays = _getCurrentWeekDays(_currentDate);
      });
    }
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  // 检查药品提醒时间并发送警报
  Future<void> _checkMedicationTimes() async {
    final now = DateTime.now();
    final currentHour = now.hour;
    final currentMinute = now.minute;
    final currentWeekday = now.weekday - 1; // 0 for Monday, 6 for Sunday

    final client = http.AliyunIoTClient();

    for (var medicine in _reminders) {
      // 检查是否设置了提醒且不是仅记录模式
      if (medicine['only_record'] == 1 || medicine['times'] == null || (medicine['times'] as String).isEmpty) {
        continue;
      }

      // 检查今天是否是服用日
      final String freqDaysStr = medicine['freq_days'] as String? ?? '1,1,1,1,1,1,1';
      final List<bool> freqDays = freqDaysStr.split(',').map((e) => e == '1').toList();

      if (!freqDays[currentWeekday]) {
        continue; // 今天不是服用日
      }

      final List<String> times = (medicine['times'] as String).split(',');
      for (final timeStr in times) {
        try {
          final List<String> parts = timeStr.split(':');
          final int reminderHour = int.parse(parts[0]);
          final int reminderMinute = int.parse(parts[1]);

          if (currentHour == reminderHour && currentMinute == reminderMinute) {
            // 时间匹配，发送警报
            print('发送警报: ${medicine['name']} 在 $timeStr');
            final success = await client.setDeviceProperty(key: 'alert', value: 1);
            if (success) {
              print('警报发送成功');
            } else {
              print('警报发送失败');
            }

            // 如果提醒方式为"应用"，发送本地通知
            if (medicine['remind_type'] == '应用') {
              await _showNotification(
                '吃药提醒',
                '该吃${medicine['name']}了，${medicine['dose']}',
              );
            }
            break; // 找到一个匹配时间就跳出内层循环，检查下一个药品
          }
        } catch (e) {
          print('解析提醒时间错误: $timeStr - $e');
        }
      }
    }
  }

  // 计算下一个提醒时间
  DateTime? _calculateNextReminderTime(Map<String, dynamic> medicine) {
    final String? timesStr = medicine['times'] as String?;
    if (timesStr == null || timesStr.isEmpty || medicine['only_record'] == 1) return null; // 如果没有提醒时间或仅记录，则无下一个提醒

    final List<String> times = timesStr.split(',');
    final DateTime now = DateTime.now();
    DateTime? nextTime;

    for (final time in times) {
      try {
        final List<String> parts = time.split(':');
        final int hour = int.parse(parts[0]);
        final int minute = int.parse(parts[1]);

        DateTime todayReminder = DateTime(now.year, now.month, now.day, hour, minute);

        // 检查今天是否是服用日
        final String freqDaysStr = medicine['freq_days'] as String? ?? '1,1,1,1,1,1,1';
        final List<bool> freqDays = freqDaysStr.split(',').map((e) => e == '1').toList();
        final int currentWeekday = now.weekday - 1; // 0 for Monday, 6 for Sunday

        if (freqDays[currentWeekday]) {
          if (todayReminder.isAfter(now)) {
            if (nextTime == null || todayReminder.isBefore(nextTime)) {
              nextTime = todayReminder;
            }
          }
        }
      } catch (e) {
        // Handle parsing errors, e.g., malformed time strings
        print('Error parsing time: $time - $e');
      }
    }

    // 如果今天没有未来提醒，则检查明天或未来几天
    if (nextTime == null) {
      for (int i = 1; i <= 7; i++) { // 检查未来7天
        final DateTime futureDate = now.add(Duration(days: i));
        final int futureWeekday = futureDate.weekday - 1;
        final String freqDaysStr = medicine['freq_days'] as String? ?? '1,1,1,1,1,1,1';
        final List<bool> freqDays = freqDaysStr.split(',').map((e) => e == '1').toList();

        if (freqDays[futureWeekday]) {
          for (final time in times) {
            try {
              final List<String> parts = time.split(':');
              final int hour = int.parse(parts[0]);
              final int minute = int.parse(parts[1]);
              DateTime futureReminder = DateTime(futureDate.year, futureDate.month, futureDate.day, hour, minute);

              if (nextTime == null || futureReminder.isBefore(nextTime)) {
                nextTime = futureReminder;
              }
            } catch (e) {
              print('Error parsing time for future date: $time - $e');
            }
          }
          if (nextTime != null) break; // 找到最近的未来提醒就停止
        }
      }
    }
    return nextTime;
  }

  // 检查用户登录状态和设备状态
  Future<void> _checkUserAndDeviceStatus() async {
    final dbHelper = DatabaseHelper();
    
    // 先检查用户登录状态
    final user = await dbHelper.getUser();
    if (user != null) {
      setState(() {
        UserInfo.userName = user['displayName'] as String?;
        UserInfo.userAvatar = user['avatarUri'] as String?;
        _hasDevice = (user['hasBox'] as int?) == 1;
      });
    }

    // 如果未登录，检查是否有药品记录（说明之前添加过药盒）
    if (UserInfo.userName == null) {
      final medicines = await dbHelper.getMedicines();
      if (medicines.isNotEmpty) {
        setState(() {
          _hasDevice = false; // 未登录时强制设为false
        });
      }
    }
  }

  Future<void> _loadMedicines() async {
    final dbHelper = DatabaseHelper();
    final List<Map<String, dynamic>> medicines = await dbHelper.getMedicines();

    // 计算每个药品的下一个提醒时间并添加到map中
    final List<Map<String, dynamic>> mutableMedicines = [];
    for (var medicine in medicines) {
      final Map<String, dynamic> mutableMedicine = Map.from(medicine); // 创建一个可变副本
      mutableMedicine['nextReminderTime'] = _calculateNextReminderTime(mutableMedicine);
      mutableMedicines.add(mutableMedicine);
    }

    // 排序：将有提醒时间的排在前面，并按时间升序；没有提醒时间的排在后面
    mutableMedicines.sort((a, b) {
      final DateTime? timeA = a['nextReminderTime'];
      final DateTime? timeB = b['nextReminderTime'];

      if (timeA == null && timeB == null) return 0; // 都为空，保持原有顺序
      if (timeA == null) return 1; // A为空，B不为空，A排在后面
      if (timeB == null) return -1; // B为空，A不为空，B排在后面
      return timeA.compareTo(timeB);
    });

    setState(() {
      _reminders.clear();
      _reminders.addAll(mutableMedicines);
      // 不再修改 _hasDevice 以免覆盖登录流程中的状态
    });
  }

  // 获取指定日期的提醒
  List<Map<String, dynamic>> _getDateReminders(DateTime date) {
    final targetWeekday = date.weekday - 1; // 0 for Monday, 6 for Sunday
    
    return _reminders.where((medicine) {
      // 检查是否设置了提醒且不是仅记录模式
      final hasReminder = medicine['times'] != null && 
                         (medicine['times'] as String).isNotEmpty &&
                         medicine['only_record'] != 1;
      
      if (!hasReminder) return false;
      
      // 检查指定日期是否在时间段内
      final startDateStr = medicine['start_date'] as String?;
      final endDateStr = medicine['end_date'] as String?;
      
      if (startDateStr != null && endDateStr != null) {
        try {
          final startDate = DateTime.parse(startDateStr);
          final endDate = DateTime.parse(endDateStr);
          final targetStart = DateTime(date.year, date.month, date.day);
          
          // 检查指定日期是否在时间段内
          if (targetStart.isBefore(startDate) || targetStart.isAfter(endDate)) {
            return false;
          }
        } catch (e) {
          // 如果日期解析失败，默认包含该日期
        }
      }
      
      // 检查指定日期是否是服用日
      final String freqDaysStr = medicine['freq_days'] as String? ?? '1,1,1,1,1,1,1';
      final List<bool> freqDays = freqDaysStr.split(',').map((e) => e == '1').toList();
      
      return freqDays[targetWeekday];
    }).toList();
  }

  // 获取当天的提醒
  List<Map<String, dynamic>> _getTodayReminders() {
    return _getDateReminders(DateTime.now());
  }

  @override
  Widget build(BuildContext context) {
    // 动态生成tab页面，未登录时药盒页为不可用
    _pages = [
      _buildHomeContent(),
      (UserInfo.userName == null || !_hasDevice) ? const BoxDisabledScreen() : const BoxPage(),
      const AIChatPage(),
      const MessagesScreen(),
      UserPage(
        onLogin: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const LoginPage()),
          );
                      if (result != null && result is Map<String, dynamic>) {
              setState(() {
                UserInfo.userName = result['displayName'] as String?;
                UserInfo.userAvatar = result['avatarUri'] as String?;
                _hasDevice = result['hasDevice'] == true;
                _selectedIndex = 0;
              });
              // 初始化云同步服务
              await _initSyncService();
              // 重新检查设备状态
              await _checkUserAndDeviceStatus();
            }
        },
        onLogout: () {
          setState(() {});
        },
      ),
    ];
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: _pages,
      ),
      floatingActionButton: _selectedIndex == 0 && UserInfo.userName != null ? Hero(
        tag: 'add_drug_fab',
        child: FloatingActionButton(
          onPressed: () async {
                          final result = await Navigator.push(
                context,
                CircleRevealRoute(
                  page: const AddDrugPage(),
                  centerOffset: Offset(MediaQuery.of(context).size.width - 28, MediaQuery.of(context).size.height - 140),
                ),
              );
            if (result != null && result is Map<String, dynamic>) {
              await _loadMedicines();
              // 自动同步新添加的提醒
              await _syncService.autoSync();
              setState(() {});
              await _checkUserAndDeviceStatus();
            }
          },
          backgroundColor: const Color(0xFF66BB6A),
          child: const Icon(Icons.add, color: Colors.white),
        ),
      ) : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: BottomNavigationBar(
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: '首页',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_today_outlined),
            activeIcon: Icon(Icons.calendar_today),
            label: '药盒',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.lightbulb_outline),
            activeIcon: Icon(Icons.lightbulb),
            label: 'AI药知道',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.message_outlined),
            activeIcon: Icon(Icons.message),
            label: '消息',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: '我的',
          ),
        ],
        currentIndex: _selectedIndex,
        onTap: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
      ),
    );
  }

  // 首页内容单独抽出，未登录时顶部显示登录提示，未添加设备时顶部显示设备提示
  Widget _buildHomeContent() {
    final bool isLoggedIn = UserInfo.userName != null;
    return GestureDetector(
      onTap: () {
        // 点击页面其他地方时取消搜索栏焦点
        if (_searchFocusNode.hasFocus) {
          _searchFocusNode.unfocus();
        }
      },
      child: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.only(left: 0, right: 0, top: 0, bottom: 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 顶部绿色背景和日历栏用Stack融合
                Stack(
                  children: [
                    Container(
                      height: 220,
                      decoration: BoxDecoration(
                        color: Colors.green[400],
                        borderRadius: const BorderRadius.only(
                          bottomLeft: Radius.circular(40),
                          bottomRight: Radius.circular(40),
                        ),
                      ),
                      child: Column(
                        children: [
                          // 顶部AppBar区域
                          SafeArea(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Row(
                                      children: [
                                        Text(
                                          isLoggedIn ? '嗨~${UserInfo.userName!}' : '嗨~XXX',
                                          style: const TextStyle(
                                            fontSize: 22,
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(alpha: 0.2),
                                            borderRadius: BorderRadius.circular(16),
                                          ),
                                          child: Row(
                                            children: [
                                              Text(
                                                '药盒 1',
                                                style: const TextStyle(fontSize: 14, color: Colors.white),
                                              ),
                                              PopupMenuButton<String>(
                                                icon: const Icon(Icons.arrow_drop_down, color: Colors.white),
                                                color: Colors.white,
                                                onSelected: (String result) {},
                                                itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                                                  const PopupMenuItem<String>(
                                                    value: 'box1',
                                                    child: Text('药盒 1'),
                                                  ),
                                                  const PopupMenuItem<String>(
                                                    value: 'box2',
                                                    child: Text('添加新药盒'),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  // 头像加白色圆环
                                  Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                    ),
                                    child: CircleAvatar(
                                      radius: 20,
                                      backgroundColor: Colors.grey[300],
                                      backgroundImage: isLoggedIn && UserInfo.userAvatar != null ? NetworkImage(UserInfo.userAvatar!) : null,
                                      child: !isLoggedIn || UserInfo.userAvatar == null
                                          ? const Icon(Icons.person, color: Colors.white)
                                          : null,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          // "记得按时吃药~"
                          Padding(
                            padding: const EdgeInsets.only(left: 20.0, right: 0, top: 0, bottom: 8),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                '记得按时吃药~',
                                style: TextStyle(fontSize: 15, color: Colors.white.withOpacity(0.8)),
                              ),
                            ),
                          ),
                          // 搜索栏
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10.0),
                            child: Container(
                              height: 40,
                              margin: const EdgeInsets.only(top: 0, bottom: 10),
                              padding: const EdgeInsets.symmetric(horizontal: 10.0),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20.0),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.06),
                                    spreadRadius: 1,
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: TextField(
                                controller: _searchController,
                                focusNode: _searchFocusNode,
                                decoration: InputDecoration(
                                  hintText: '搜索功能/状态/文章',
                                  hintStyle: TextStyle(color: Colors.grey[500]),
                                  prefixIcon: Icon(Icons.search, color: Colors.grey[500], size: 20),
                                  suffixIcon: IconButton(
                                    icon: Icon(Icons.qr_code_scanner, color: Colors.grey[500], size: 20),
                                    onPressed: () async {
                                      // 多功能扫码逻辑，首次申请权限时弹窗说明
                                      var status = await Permission.camera.status;
                                      if (!status.isGranted) {
                                        if (status.isDenied || status.isRestricted || status.isLimited) {
                                          Flushbar(
                                            title: '摄像头权限申请',
                                            message: '扫码功能需要使用摄像头权限，请允许以正常使用扫码。',
                                            duration: const Duration(seconds: 3),
                                            flushbarPosition: FlushbarPosition.TOP,
                                            backgroundColor: Colors.white,
                                            titleColor: Colors.black,
                                            messageColor: Colors.black,
                                            borderRadius: BorderRadius.circular(8),
                                            margin: const EdgeInsets.all(14),
                                            icon: const Icon(Icons.camera_alt, color: Colors.lightGreenAccent),
                                          ).show(context);
                                        }
                                        await Permission.camera.request();
                                        status = await Permission.camera.status;
                                        if (!status.isGranted) return;
                                      }
                                      try {
                                        final result = await Navigator.push(context, MaterialPageRoute(builder: (_) => const ScanPage()));
                                        if (result == null) return;
                                        print('首页扫码结果: $result'); // 添加调试信息
                                        if (result == AddBoxPage.correctCode) {
                                          if (UserInfo.userName == null) {
                                            // 未登录时提示
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(
                                                content: Text('请先登录后再添加药盒'),
                                                duration: Duration(seconds: 2),
                                              ),
                                            );
                                            return;
                                          }
                                          
                                          if (!_hasDevice) {
                                            // 更新数据库中的药盒状态
                                            final dbHelper = DatabaseHelper();
                                            await dbHelper.updateUserHasBox(true);
                                            
                                            setState(() {
                                              _hasDevice = true;
                                            });
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(content: Text('药盒添加成功！')),
                                            );
                                          } else {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(content: Text('您已经添加过该药盒')),
                                            );
                                          }
                                        } else {
                                          showDialog(
                                            context: context,
                                            builder: (context) => AlertDialog(
                                              title: const Text('扫码结果'),
                                              content: SelectableText(result.toString()),
                                              actions: [
                                                TextButton(
                                                  onPressed: () => Navigator.of(context).pop(),
                                                  child: const Text('关闭'),
                                                ),
                                              ],
                                            ),
                                          );
                                        }
                                      } catch (e) {
                                        print('首页扫码异常: $e');
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text('扫码异常: $e')),
                                        );
                                      }
                                    },
                                  ),
                                  border: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(vertical: 4.0),
                                ),
                                style: const TextStyle(fontSize: 14),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // 日期栏优化融合
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        height: 36,
                        decoration: const BoxDecoration(
                          color: Color(0xFFF5F5F5),
                          borderRadius: BorderRadius.only(
                            topLeft: Radius.circular(0),
                            topRight: Radius.circular(0),
                            bottomLeft: Radius.circular(40),
                            bottomRight: Radius.circular(40),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            for (var d in _calendarDays)
                              _buildCalendarDay(
                                d.day.toString(),
                                _isSameDay(d, _currentDate),
                                isGrey: d.isAfter(_currentDate),
                                date: d,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                // 未登录时提示登录，未添加设备时提示未添加设备
                if (!isLoggedIn)
                  Container(
                    width: double.infinity,
                    color: Colors.yellow[100],
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
                    margin: const EdgeInsets.only(top: 16, left: 16, right: 16),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline, color: Colors.orange),
                        const SizedBox(width: 12),
                        const Expanded(child: Text('您还未登录，请先登录以使用全部功能', style: TextStyle(fontSize: 16))),
                        ElevatedButton(
                          onPressed: () async {
                            final result = await Navigator.push(
                              context,
                              MaterialPageRoute(builder: (context) => const LoginPage()),
                            );
                            if (result != null && result is Map<String, dynamic>) {
                              setState(() {
                                UserInfo.userName = result['displayName'] as String?;
                                UserInfo.userAvatar = result['avatarUri'] as String?;
                              });
                              // 初始化云同步服务
                              await _initSyncService();
                              // 重新检查设备状态
                              await _checkUserAndDeviceStatus();
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.orange,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          ),
                          child: const Text('去登录', style: TextStyle(color: Colors.white)),
                        ),
                      ],
                    ),
                  ),
                if (isLoggedIn && !_hasDevice)
                  Container(
                    width: double.infinity,
                    color: Colors.red[50],
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
                    margin: const EdgeInsets.only(top: 16, left: 16, right: 16),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline, color: Colors.red),
                        const SizedBox(width: 12),
                        const Expanded(child: Text('您未添加任何设备', style: TextStyle(fontSize: 16, color: Colors.red))),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                // 功能按钮区，改为可滑动的网格
                Container(
                  height: 200, // 固定高度
                  padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 8),
                  child: PageView(
                    controller: _pageController,
                    onPageChanged: (index) {
                      setState(() {
                        _currentFunctionPage = index;
                      });
                    },
                    children: [
                      // 第一页：原有的8个功能
                      _buildFunctionGrid([
                        {'icon': 'assets/home/capsule.svg', 'label': '用药计划', 'onTap': () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (context) => const RemindPage()),
                            );
                        }},
                        {'icon': 'assets/home/report.svg', 'label': '健康报告', 'onTap': () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (context) => const HealthReportPage()),
                            );
                        }},
                        {'icon': 'assets/home/drugbox.svg', 'label': '药盒详细', 'onTap': () {
                            setState(() {
                              _selectedIndex = 1; // 切换到药盒tab
                            });
                        }},
                        {'icon': 'assets/home/doctor.svg', 'label': '问问医生', 'onTap': () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (context) => const DoctorPage()),
                            );
                        }},
                        {'icon': 'assets/home/druglog.svg', 'label': '用药记录', 'onTap': () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (context) => const DrugLogPage()),
                            );
                        }},
                        {'icon': 'assets/home/aidrug.svg', 'label': 'AI识药', 'onTap': () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (context) => const AIRecognizePage()),
                            );
                        }},
                        {'icon': 'assets/home/drugmatching.svg', 'label': '药品搭配', 'onTap': () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (context) => const TabooPage()),
                            );
                        }},
                        {'icon': 'assets/home/instructions.svg', 'label': '查说明书', 'onTap': () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (context) => const InstructionsPage()),
                            );
                        }},
                      ]),
                                             // 第二页：新增的功能
                       _buildFunctionGrid([
                         {'icon': 'assets/home/translation.svg', 'label': '拍照翻译', 'onTap': () {
                           Navigator.push(
                             context,
                             MaterialPageRoute(builder: (context) => const TranslationPage()),
                           );
                         }},
                         {'icon': 'assets/home/bot.svg', 'label': '问AI', 'onTap': () {
                           setState(() {
                             _selectedIndex = 2; // 切换到AI药知道tab
                           });
                         }},
                       ]),
                    ],
                  ),
                ),
                // 添加页面指示器
                _buildPageIndicator(),
                const SizedBox(height: 8),
                // AI提醒功能卡片
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  height: 80,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Stack(
                    children: [
                      // 背景PNG
                      Positioned.fill(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.asset(
                            'assets/home/homeaibar02.png',
                            fit: BoxFit.cover,
                            width: double.infinity,
                            height: double.infinity,
                          ),
                        ),
                      ),
                      // 右侧按钮
                      Positioned(
                        right: 16,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: ElevatedButton(
                            onPressed: () {
                              showModalBottomSheet(
                                context: context,
                                isScrollControlled: true,
                                backgroundColor: Colors.transparent,
                                builder: (context) => const AIReminderPage(),
                              ).then((result) {
                                if (result == true) {
                                  // 刷新首页数据
                                  _loadMedicines();
                                }
                              });
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: Colors.black,
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                              elevation: 3,
                              shadowColor: Colors.black,
                            ),
                            child: const Text(
                              '立即体验',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                // 当日用药提醒模块 - 固定显示
                if (isLoggedIn)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.grey.withOpacity(0.2)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 标题：当日用药提醒
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            '当日用药提醒',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey[800],
                            ),
                          ),
                        ),
                        // 当日提醒列表
                        _buildTodayRemindersList(),
                      ],
                    ),
                  ),
                const SizedBox(height: 20),
                if (isLoggedIn) const SizedBox(height: 80), // 为FAB留出空间
              ],
            ),
          ),
        ],
      ),
    );
  }

  // 用药卡片
  Widget _buildMedicationCard(Map<String, dynamic> reminder, int index) {
    // 计算一天服用次数和单次剂量
    final times = (reminder['times'] as String?)?.split(',') ?? [];
    final timesCount = times.length;
    final dose = reminder['dose'] ?? '';
    final todayReminders = _getTodayReminders();
    
    return GestureDetector(
      onTap: () => _showReminderDetail(reminder),
      child: Container(
        margin: EdgeInsets.only(bottom: index < todayReminders.length - 1 ? 12 : 0),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.grey[50],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.withOpacity(0.1)),
        ),
        child: Row(
          children: [
            // 药品图片
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(Icons.medication, size: 24, color: Colors.blue[400]),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    reminder['name'] ?? '',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '一天${timesCount}次，一次$dose',
                    style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Icon(Icons.notifications_active_outlined, color: Colors.green[600], size: 20),
                const SizedBox(height: 2),
                Text(
                  times.isNotEmpty ? times.first : '未设置',
                  style: TextStyle(fontSize: 14, color: Colors.green[700], fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // 检查是否在服药时间范围内
  bool _isWithinMedicationTime(Map<String, dynamic> reminder) {
    final now = DateTime.now();
    final currentTime = now.hour * 60 + now.minute; // 当前时间（分钟）
    final times = (reminder['times'] as String?)?.split(',') ?? [];
    
    for (String timeStr in times) {
      try {
        final parts = timeStr.split(':');
        final hour = int.parse(parts[0]);
        final minute = int.parse(parts[1]);
        final medicationTime = hour * 60 + minute;
        
        // 检查是否在±10分钟范围内
        if ((currentTime - medicationTime).abs() <= 10) {
          return true;
        }
      } catch (e) {
        continue;
      }
    }
    return false;
  }

  // 记录服用
  Future<void> _recordMedicationTaken(Map<String, dynamic> reminder) async {
    try {
      final dbHelper = DatabaseHelper();
      final record = {
        'medicine_id': reminder['id'],
        'dose': reminder['dose'],
        'taken_at': DateTime.now().toIso8601String(),
      };
      
      await dbHelper.insertMedicineRecord(record);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('已记录${reminder['name']}的服用'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('记录失败: $e'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  // 初始化云同步服务
  Future<void> _initSyncService() async {
    try {
      await _syncService.login(
        name: UserInfo.userName,
        avatarUrl: UserInfo.userAvatar,
      );
      print('云同步服务初始化成功');
    } catch (e) {
      print('云同步服务初始化失败: $e');
    }
  }

  // 初始化药盒监控
  Future<void> _initializeBoxMonitoring() async {
    try {
      // 药盒监控功能已移除
      print('药盒监控功能已移除');
    } catch (e) {
      print('初始化药盒监控失败: $e');
    }
  }



  // 处理删除药品和相关提醒
  Future<void> _handleDeleteMedicine(Map<String, dynamic> reminder) async {
    final remindTypes = (reminder['remind_type'] as String?)?.split(',') ?? [];
    String warningMessage = '确定要删除该提醒吗？';
    
    // 如果包含日历提醒，添加特殊提示
    if (remindTypes.contains('日历')) {
      warningMessage += '\n\n注意：日历提醒需要您手动在手机日历中删除。';
    }
    
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认删除'),
        content: Text(warningMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    
    if (confirm == true) {
      try {
        final medicineId = reminder['id'] as int;
        
        // 取消应用提醒
        if (remindTypes.contains('应用')) {
          try {
            await _appAlert.cancelReminders(medicineId);
            print('已取消应用提醒');
          } catch (e) {
            print('取消应用提醒失败: $e');
          }
        }
        
        // 对于药盒提醒，不发送任何信息到云平台（按要求）
        if (remindTypes.contains('药盒')) {
          print('药盒提醒已忽略，不向云平台发送信息');
        }
        
        // 从数据库删除药品记录
        final dbHelper = DatabaseHelper();
        await dbHelper.deleteMedicine(medicineId);
        
        // 刷新页面
        await _loadMedicines();
        
        if (mounted) {
          String successMessage = '提醒已删除';
          if (remindTypes.contains('日历')) {
            successMessage += '，请手动删除手机日历中的相关提醒';
          }
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(successMessage),
              duration: const Duration(seconds: 3),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('删除失败: $e'),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    }
  }

  // 显示指定日期的提醒
  void _showDateReminders(DateTime date) {
    final reminders = _getDateReminders(date);
    final dateStr = '${date.month}月${date.day}日';
    
    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: Colors.white,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 标题
                Text(
                  '$dateStr 用药提醒',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 20),
                // 提醒列表
                if (reminders.isEmpty)
                  const Text(
                    '当日暂时无提醒',
                    style: TextStyle(fontSize: 16, color: Colors.grey),
                  )
                else
                  Container(
                    constraints: const BoxConstraints(maxHeight: 300),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: reminders.length,
                      itemBuilder: (context, index) {
                        final reminder = reminders[index];
                        final times = (reminder['times'] as String?)?.split(',') ?? [];
                        final timesCount = times.length;
                        final dose = reminder['dose'] ?? '';
                        
                        return Container(
                          margin: EdgeInsets.only(bottom: index < reminders.length - 1 ? 12 : 0),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.grey[50],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey.withOpacity(0.1)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: Colors.blue[50],
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(Icons.medication, size: 20, color: Colors.blue[400]),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      reminder['name'] ?? '',
                                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '一天${timesCount}次，一次$dose',
                                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                times.isNotEmpty ? times.join('、') : '未设置',
                                style: TextStyle(fontSize: 12, color: Colors.green[700]),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                const SizedBox(height: 20),
                // 关闭按钮
                SizedBox(
                  width: 100,
                  height: 40,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('关闭', style: TextStyle(color: Colors.white)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // 弹窗详情
  void _showReminderDetail(Map<String, dynamic> reminder) {
    final times = (reminder['times'] as String?)?.split(',') ?? [];
    final timesCount = times.length;
    final dose = reminder['dose'] ?? '';
    final isWithinTime = _isWithinMedicationTime(reminder);
    
    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          backgroundColor: Colors.white,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () async {
                        Navigator.of(context).pop();
                        await _handleDeleteMedicine(reminder);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                CircleAvatar(
                  radius: 32,
                  backgroundColor: Colors.blue[50],
                  child: Icon(Icons.medication, color: Colors.blue, size: 36),
                ),
                const SizedBox(height: 12),
                Text(reminder['name'] ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Icon(Icons.access_time, color: Colors.blue, size: 20),
                    const SizedBox(width: 6),
                    Expanded(child: Text('服用时间：${times.join('、')}', style: const TextStyle(fontSize: 16))),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.assignment_ind_outlined, color: Colors.blue, size: 20),
                    const SizedBox(width: 6),
                    Expanded(child: Text('一天${timesCount}次，一次$dose', style: const TextStyle(fontSize: 16))),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.inventory_2_outlined, color: Colors.blue, size: 20),
                    const SizedBox(width: 6),
                    Text('剩余${reminder['remain'] ?? '0'}片', style: const TextStyle(fontSize: 16)),
                  ],
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: 120,
                  height: 44,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isWithinTime ? Colors.blue : Colors.grey,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                    ),
                    icon: const Icon(Icons.check, color: Colors.white),
                    label: const Text('服用', style: TextStyle(fontSize: 18, color: Colors.white)),
                    onPressed: isWithinTime ? () async {
                      Navigator.of(context).pop();
                      await _recordMedicationTaken(reminder);
                    } : () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('手动设置服药，请在设定时间前后10分钟内服用'),
                          duration: Duration(seconds: 3),
                        ),
                      );
                    },
                  ),
                ),
                if (!isWithinTime)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      '请在设定时间前后10分钟内服用',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  // 日历单元格组件
  Widget _buildCalendarDay(String text, bool isToday, {bool isGrey = false, DateTime? date}) {
    return Expanded(
      child: GestureDetector(
        onTap: date != null ? () => _showDateReminders(date) : null,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 1, vertical: 4),
          decoration: isToday
              ? BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.blue[300]!, width: 2),
                )
              : null,
          alignment: Alignment.center,
          child: Text(
            text,
            style: TextStyle(
              fontSize: 16,
              color: isToday
                  ? Colors.blue[400]
                  : (isGrey ? Colors.grey[400] : Colors.grey[600]),
              fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }

     // 构建功能网格
   Widget _buildFunctionGrid(List<Map<String, dynamic>> functions) {
     return GridView.builder(
       physics: const NeverScrollableScrollPhysics(),
       padding: EdgeInsets.zero,
       gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
         crossAxisCount: 4,
         childAspectRatio: 0.9,
         crossAxisSpacing: 8,
         mainAxisSpacing: 8,
       ),
       itemCount: functions.length,
       itemBuilder: (context, index) {
         final function = functions[index];
         
         return InkWell(
           onTap: function['onTap'] ?? () {},
           borderRadius: BorderRadius.circular(12),
           child: Column(
             mainAxisAlignment: MainAxisAlignment.center,
             children: [
               Container(
                 width: 44,
                 height: 44,
                 decoration: BoxDecoration(
                   color: Colors.white,
                   borderRadius: BorderRadius.circular(12),
                   boxShadow: [
                     BoxShadow(
                       color: Colors.black.withOpacity(0.03),
                       blurRadius: 4,
                       offset: const Offset(0, 2),
                     ),
                   ],
                 ),
                 child: Center(
                   child: SvgPicture.asset(
                     function['icon'],
                     width: 28,
                     height: 28,
                   ),
                 ),
               ),
               const SizedBox(height: 6),
               Text(
                 function['label'],
                 style: TextStyle(
                   fontSize: 13,
                   color: Colors.grey[700],
                 ),
                 textAlign: TextAlign.center,
               ),
             ],
           ),
         );
       },
     );
   }

  // 构建页面指示器
  Widget _buildPageIndicator() {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (int i = 0; i < 2; i++)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: _currentFunctionPage == i ? 20 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: _currentFunctionPage == i 
                    ? Colors.blue[400] 
                    : Colors.grey[300],
                borderRadius: BorderRadius.circular(4),
              ),
            ),
        ],
      ),
    );
  }

  // 当日用药提醒列表
  Widget _buildTodayRemindersList() {
    final todayReminders = _getTodayReminders();
    if (todayReminders.isEmpty) {
      return const Center(
        child: Text(
          '今日没有用药提醒',
          style: TextStyle(fontSize: 16, color: Colors.grey),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: todayReminders.length,
      itemBuilder: (context, index) {
        final reminder = todayReminders[index];
        final times = (reminder['times'] as String?)?.split(',') ?? [];
        final timesCount = times.length;
        final dose = reminder['dose'] ?? '';
        final isWithinTime = _isWithinMedicationTime(reminder);

        return Container(
          margin: EdgeInsets.only(bottom: index < todayReminders.length - 1 ? 12 : 0),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey[50],
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.withOpacity(0.1)),
          ),
          child: Row(
            children: [
              // 药品图片
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.blue[50],
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.medication, size: 24, color: Colors.blue[400]),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: () => _showReminderDetail(reminder),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        reminder['name'] ?? '',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '一天${timesCount}次，一次$dose',
                        style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                      ),
                    ],
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 删除按钮
                      GestureDetector(
                        onTap: () => _handleDeleteMedicine(reminder),
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.red[50],
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(Icons.delete_outline, color: Colors.red[400], size: 18),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // 提醒图标
                      Icon(Icons.notifications_active_outlined, color: Colors.green[600], size: 20),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    times.isNotEmpty ? times.first : '未设置',
                    style: TextStyle(fontSize: 14, color: Colors.green[700], fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }


}
