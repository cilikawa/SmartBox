import 'dart:async';
import 'dart:convert';
import 'database/database_helper.dart';
import 'http.dart' as http;
import 'alert/alert_app.dart';
import 'alert/alert_box.dart';

class MedicineCalculator {
  final http.AliyunIoTClient _client = http.AliyunIoTClient();
  final AppAlert _appAlert = AppAlert();
  final BoxAlert _boxAlert = BoxAlert();
  
  Timer? _monitoringTimer;
  Map<String, int> _currentKeyValues = {}; // 当前云平台的key值
  Map<String, int> _calculatedRemaining = {}; // 计算得出的理论剩余量
  Map<String, List<Map<String, dynamic>>> _medicineReminders = {}; // 药品提醒信息
  
  // 初始化计算器
  Future<void> initialize() async {
    await _appAlert.initialize();
    await _loadMedicineReminders();
    await _startMonitoring();
  }
  
  // 加载药品提醒信息
  Future<void> _loadMedicineReminders() async {
    try {
      final dbHelper = DatabaseHelper();
      final medicines = await dbHelper.getMedicines();
      
      _medicineReminders.clear();
      for (var medicine in medicines) {
        final name = medicine['name'] as String;
        final times = (medicine['times'] as String?)?.split(',') ?? [];
        final dose = medicine['dose'] as String;
        final freqDays = (medicine['freq_days'] as String?)?.split(',') ?? [];
        final startDate = DateTime.tryParse(medicine['start_date'] ?? '') ?? DateTime.now();
        final endDate = DateTime.tryParse(medicine['end_date'] ?? '') ?? DateTime.now().add(const Duration(days: 30));
        
        // 解析剂量信息
        final doseMatch = RegExp(r'(\d+)片').firstMatch(dose);
        final dosePerTime = doseMatch != null ? int.parse(doseMatch.group(1)!) : 1;
        
        // 生成提醒时间列表
        final List<Map<String, dynamic>> reminders = [];
        DateTime currentDate = startDate;
        
        while (currentDate.isBefore(endDate) || currentDate.isAtSameMomentAs(endDate)) {
          final weekday = currentDate.weekday - 1;
          if (freqDays.length > weekday && freqDays[weekday] == '1') {
            for (String timeStr in times) {
              final timeParts = timeStr.split(':');
              if (timeParts.length == 2) {
                final hour = int.parse(timeParts[0]);
                final minute = int.parse(timeParts[1]);
                final reminderTime = DateTime(
                  currentDate.year,
                  currentDate.month,
                  currentDate.day,
                  hour,
                  minute,
                );
                
                if (reminderTime.isAfter(DateTime.now())) {
                  reminders.add({
                    'time': reminderTime,
                    'dose': dosePerTime,
                    'times_count': times.length,
                  });
                }
              }
            }
          }
          currentDate = currentDate.add(const Duration(days: 1));
        }
        
        if (reminders.isNotEmpty) {
          _medicineReminders[name] = reminders;
        }
      }
      
      print('加载了 ${_medicineReminders.length} 个药品的提醒信息');
    } catch (e) {
      print('加载药品提醒信息失败: $e');
    }
  }
  
  // 开始监控
  Future<void> _startMonitoring() async {
    _monitoringTimer?.cancel();
    _monitoringTimer = Timer.periodic(const Duration(minutes: 1), (timer) {
      _checkMedicineStatus();
    });
  }
  
  // 检查药品状态
  Future<void> _checkMedicineStatus() async {
    try {
      // 获取云平台当前key值
      await _updateCurrentKeyValues();
      
      // 计算理论剩余量
      await _calculateTheoreticalRemaining();
      
      // 检查每个药品的服药情况
      for (String medicineName in _medicineReminders.keys) {
        await _checkSingleMedicine(medicineName);
      }
    } catch (e) {
      print('检查药品状态失败: $e');
    }
  }
  
  // 更新当前云平台key值
  Future<void> _updateCurrentKeyValues() async {
    try {
      final result = await _client.QueryDevicePropertyStatus();
      final rawJson = result['raw'] as String;
      final Map<String, dynamic> rawMap = json.decode(rawJson);
      final List<dynamic> propertyList = rawMap['Data']?['List']?['PropertyStatusInfo'] ?? [];
      
      _currentKeyValues.clear();
      for (var item in propertyList) {
        final identifier = item['Identifier'] as String;
        if (identifier.startsWith('key') && identifier != 'key4' && identifier != 'key5') {
          final value = int.tryParse(item['Value'].toString()) ?? 0;
          _currentKeyValues[identifier] = value;
        }
      }
      
      print('当前云平台key值: $_currentKeyValues');
    } catch (e) {
      print('更新云平台key值失败: $e');
    }
  }
  
  // 计算理论剩余量
  Future<void> _calculateTheoreticalRemaining() async {
    _calculatedRemaining.clear();
    
    for (String medicineName in _medicineReminders.keys) {
      final reminders = _medicineReminders[medicineName]!;
      final now = DateTime.now();
      
      // 获取药品的初始药量（从云平台key值）
      int initialAmount = 0;
      String keyId = '';
      
      // 根据药品名称找到对应的key
      for (int i = 0; i < 4; i++) {
        final nameKey = 'name$i';
        try {
          final result = await _client.QueryDevicePropertyStatus();
          final rawJson = result['raw'] as String;
          final Map<String, dynamic> rawMap = json.decode(rawJson);
          final List<dynamic> propertyList = rawMap['Data']?['List']?['PropertyStatusInfo'] ?? [];
          
          final nameItem = propertyList.firstWhere(
            (item) => item['Identifier'] == nameKey,
            orElse: () => null,
          );
          
          if (nameItem != null && nameItem['Value'] == medicineName) {
            keyId = 'key$i';
            initialAmount = _currentKeyValues[keyId] ?? 0;
            break;
          }
        } catch (e) {
          print('查找药品key失败: $e');
        }
      }
      
      if (keyId.isNotEmpty && initialAmount > 0) {
        // 计算已服用的药量
        int consumedAmount = 0;
        for (var reminder in reminders) {
          final reminderTime = reminder['time'] as DateTime;
          final dosePerTime = reminder['dose'] as int;
          
          // 如果提醒时间已过，说明应该已经服药
          if (reminderTime.isBefore(now)) {
            consumedAmount += dosePerTime;
          }
        }
        
        // 计算理论剩余量
        final theoreticalRemaining = initialAmount - consumedAmount;
        _calculatedRemaining[keyId] = theoreticalRemaining;
        
        print('药品 $medicineName ($keyId): 初始量=$initialAmount, 已服用=$consumedAmount, 理论剩余=$theoreticalRemaining');
      }
    }
  }
  
  // 检查单个药品的服药情况
  Future<void> _checkSingleMedicine(String medicineName) async {
    try {
      // 找到对应的key
      String keyId = '';
      for (int i = 0; i < 4; i++) {
        final nameKey = 'name$i';
        final result = await _client.QueryDevicePropertyStatus();
        final rawJson = result['raw'] as String;
        final Map<String, dynamic> rawMap = json.decode(rawJson);
        final List<dynamic> propertyList = rawMap['Data']?['List']?['PropertyStatusInfo'] ?? [];
        
        final nameItem = propertyList.firstWhere(
          (item) => item['Identifier'] == nameKey,
          orElse: () => null,
        );
        
        if (nameItem != null && nameItem['Value'] == medicineName) {
          keyId = 'key$i';
          break;
        }
      }
      
      if (keyId.isEmpty) return;
      
      final currentAmount = _currentKeyValues[keyId] ?? 0;
      final theoreticalAmount = _calculatedRemaining[keyId] ?? 0;
      
      print('检查 $medicineName: 当前=$currentAmount, 理论=$theoreticalAmount');
      
      // 如果当前量大于理论量，说明还未服药
      if (currentAmount > theoreticalAmount) {
        await _sendReminders(medicineName);
      }
    } catch (e) {
      print('检查药品 $medicineName 失败: $e');
    }
  }
  
  // 发送提醒
  Future<void> _sendReminders(String medicineName) async {
    try {
      final reminders = _medicineReminders[medicineName];
      if (reminders == null) return;
      
      final now = DateTime.now();
      
      for (var reminder in reminders) {
        final reminderTime = reminder['time'] as DateTime;
        final dose = reminder['dose'] as int;
        
        // 检查是否在提醒时间后的3分钟内
        final timeDiff = now.difference(reminderTime).inMinutes;
        if (timeDiff >= 0 && timeDiff <= 3) {
          // 发送应用提醒
          await _appAlert.scheduleReminders(
            dates: [now],
            medicineId: 1, // 临时ID
            title: '服药提醒',
            message: '该服用$medicineName了，剂量：${dose}片',
            advanceMinutes: 0,
          );
          
          // 发送药盒提醒
          await _boxAlert.scheduleReminders(
            dates: [now],
            advanceMinutes: 0,
            nonBlocking: false,
          );
          
          print('已发送 $medicineName 的提醒');
        }
      }
    } catch (e) {
      print('发送提醒失败: $e');
    }
  }
  
  // 重新计算（当用户修改药盒中药量时调用）
  Future<void> recalculate() async {
    await _loadMedicineReminders();
    await _checkMedicineStatus();
  }
  
  // 停止监控
  void dispose() {
    _monitoringTimer?.cancel();
  }
  
  // 获取当前状态信息（用于调试）
  Map<String, dynamic> getStatusInfo() {
    return {
      'currentKeyValues': _currentKeyValues,
      'calculatedRemaining': _calculatedRemaining,
      'medicineReminders': _medicineReminders.length,
    };
  }
} 