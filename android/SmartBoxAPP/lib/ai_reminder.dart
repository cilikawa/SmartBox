import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:asr_plugin/asr_plugin.dart';
import 'dart:async';
import 'dart:convert';
import 'tools/deepseek_client.dart';
import 'config/api_config.dart';
import 'alert/alert_app.dart';
import 'alert/alert_calendar.dart';
import 'alert/alert_box.dart';
import 'database/database_helper.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'http.dart' as http;
import 'services/sync_service.dart';

class AIReminderPage extends StatefulWidget {
  const AIReminderPage({super.key});

  @override
  State<AIReminderPage> createState() => _AIReminderPageState();
}

class _AIReminderPageState extends State<AIReminderPage>
    with TickerProviderStateMixin {
  final DeepseekClient _client = DeepseekClient();
  final http.AliyunIoTClient _httpClient = http.AliyunIoTClient();
  final SyncService _syncService = SyncService();
  
  // 语音识别相关
  ASRController? _asrController;
  late ASRControllerConfig _asrConfig;
  StreamSubscription<ASRData>? _asrSubscription;
  bool _isRecognizing = false;
  late AnimationController _asrAnimController;
  late AnimationController _fireworksController;
  String _recognizedText = '';
  final TextEditingController _textController = TextEditingController();

  // 页面状态
  AIReminderState _currentState = AIReminderState.initial;
  
  // 提取的信息
  String? _medicineName;
  List<String> _reminderTimes = [];
  String? _reminderMethod;
  
  // 对话历史
  List<ChatMessage> _chatMessages = [];
  String _streamingAnswer = '';

  // 选择按钮相关
  List<String> _choiceOptions = [];

  // 动画相关
  late AnimationController _slideAnimationController;

    // 药盒数据
  List<Map<String, dynamic>> _boxData = [];

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _initASRConfig();
    _loadBoxDataAndAddWelcome();
  }

  Future<void> _loadBoxDataAndAddWelcome() async {
    await _loadBoxData();
    _addWelcomeMessage();
  }

  void _initAnimations() {
    _asrAnimController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    
    _fireworksController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    );

    _slideAnimationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
  }

  void _initASRConfig() {
    _asrConfig = ASRControllerConfig();
    _asrConfig.appID = ApiConfig.tencentAppId;
    _asrConfig.projectID = ApiConfig.tencentProjectId;
    _asrConfig.secretID = ApiConfig.tencentSecretId;
    _asrConfig.secretKey = ApiConfig.tencentSecretKey;
    _asrConfig.token = ApiConfig.tencentToken;
    _asrConfig.engine_model_type = '16k_zh';
    _asrConfig.convert_num_mode = 1;
    _asrConfig.filter_dirty = 0;
    _asrConfig.filter_modal = 0;
    _asrConfig.filter_punc = 0;
    _asrConfig.needvad = 1;
    _asrConfig.word_info = 0;
    _asrConfig.is_compress = true;
  }

  Future<void> _loadBoxData() async {
    try {
      final result = await _httpClient.QueryDevicePropertyStatus();
      final rawJson = result['raw'] as String;
      final Map<String, dynamic> rawMap = json.decode(rawJson);
      final List<dynamic> propertyList = rawMap['Data']?['List']?['PropertyStatusInfo'] ?? [];
      
      // 创建一个Map来存储药品数据
      final Map<String, Map<String, String>> medicineData = {};
      
      for (var item in propertyList) {
        final identifier = item['Identifier'] as String;
        final value = item['Value'].toString();
        
        // 提取药品编号（0-3）
        String? medicineIndex;
        String? dataType;
        
        if (identifier.startsWith('name') && identifier.length > 4) {
          medicineIndex = identifier.substring(4);
          dataType = 'name';
        } else if (identifier.startsWith('key') && identifier.length > 3) {
          medicineIndex = identifier.substring(3);
          dataType = 'key';
        } else if (identifier.startsWith('k') && identifier.length > 1) {
          medicineIndex = identifier.substring(1);
          dataType = 'k';
        }
        
        if (medicineIndex != null && dataType != null && value.isNotEmpty && value != '0') {
          if (!medicineData.containsKey(medicineIndex)) {
            medicineData[medicineIndex] = {};
          }
          medicineData[medicineIndex]![dataType] = value;
        }
      }
      
      // 转换为列表格式
      final List<Map<String, dynamic>> boxData = [];
      medicineData.forEach((index, data) {
        if (data.containsKey('name') && data['name']!.isNotEmpty) {
          boxData.add({
            'index': index,
            'name': data['name'] ?? '未知药品',
            'key': data['key'] ?? '0',
            'k': data['k'] ?? '0',
          });
        }
      });
      
      setState(() {
        _boxData = boxData;
      });
    } catch (e) {
      print('加载药盒数据失败: $e');
    }
  }

  void _addWelcomeMessage() {
    _chatMessages.add(ChatMessage(
      text: '**🎯 使用指南**\n\n请告诉我：\n**1️⃣ 设置什么药的提醒**\n**2️⃣ 提醒的时间是什么时候**\n**3️⃣ 提醒的方式是什么**\n\n这三个信息缺一不可哦！',
      isUser: false,
      timestamp: DateTime.now(),
      isGuide: true, // 标记为使用指南
    ));
    
    _chatMessages.add(ChatMessage(
      text: '您好！我是您的AI用药提醒助手。请告诉我您需要设置什么药品的提醒，我会帮您完成设置。',
      isUser: false,
      timestamp: DateTime.now(),
    ));

    // 如果有药盒数据，显示药盒信息
    if (_boxData.isNotEmpty) {
      String boxInfo = '**📦 当前药盒数据：**\n\n';
      for (var item in _boxData) {
        final name = item['name'] as String;
        final key = item['key'] as String;
        final k = item['k'] as String;
        boxInfo += '**$name**\n';
        boxInfo += '• 余量：$key份\n';
        boxInfo += '• 每日服用次数：$k次\n\n';
      }
      _chatMessages.add(ChatMessage(
        text: boxInfo,
        isUser: false,
        timestamp: DateTime.now(),
      ));
    }
  }

  @override
  void dispose() {
    _asrAnimController.dispose();
    _fireworksController.dispose();
    _slideAnimationController.dispose();
    _asrSubscription?.cancel();
    _asrController?.stop();
    _textController.dispose();
    super.dispose();
  }

  Future<bool> _ensureMicPermission() async {
    final status = await Permission.microphone.request();
    return status.isGranted;
  }

  Future<void> _startVoiceRecognition() async {
    if (ApiConfig.tencentAppId <= 0 ||
        ApiConfig.tencentSecretId.isEmpty ||
        ApiConfig.tencentSecretId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('语音识别配置不完整，请检查配置')),
      );
      return;
    }
    
    if (!await _ensureMicPermission()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('需要麦克风权限才能使用语音识别')),
      );
      return;
    }

    try {
      _asrController = await _asrConfig.build();
      
      _asrSubscription = _asrController!.recognize().listen((data) {
        if (data.type == ASRDataType.SLICE || data.type == ASRDataType.SEGMENT) {
            setState(() {
            _recognizedText = data.res ?? '';
            });
        } else if (data.type == ASRDataType.SUCCESS) {
            setState(() {
            _recognizedText = data.result ?? '';
              _isRecognizing = false;
            });
          _asrController?.stop();
          _processRecognizedText(_recognizedText);
        }
      });

        setState(() {
        _isRecognizing = true;
        _recognizedText = '';
        });

      _asrAnimController.repeat();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('语音识别启动失败: $e')),
      );
    }
  }

  Future<void> _stopVoiceRecognition() async {
    try {
      _asrController?.stop();
      _asrSubscription?.cancel();
    setState(() {
      _isRecognizing = false;
    });
    _asrAnimController.stop();
    
    if (_recognizedText.isNotEmpty) {
        _processRecognizedText(_recognizedText);
      }
    } catch (e) {
      print('停止语音识别失败: $e');
    }
  }

  void _processRecognizedText(String text) {
    if (text.trim().isNotEmpty) {
      _addUserMessage(text);
      _processUserInput(text);
    }
  }

  void _addUserMessage(String text) {
    setState(() {
      _chatMessages.add(ChatMessage(
        text: text,
        isUser: true,
        timestamp: DateTime.now(),
      ));
    });
  }

  void _addAIMessage(String text) {
    setState(() {
      _chatMessages.add(ChatMessage(
        text: text,
        isUser: false,
        timestamp: DateTime.now(),
      ));
    });
  }

  void _sendMessage() {
    final text = _textController.text.trim();
    if (text.isNotEmpty) {
      _addUserMessage(text);
      _processUserInput(text);
      _textController.clear();
    }
  }

  void _processUserInput(String userInput) async {
    if (_currentState == AIReminderState.initial) {
      // 初始状态：分析用户输入，提取药品信息，直接设置提醒
      await _analyzeMedicineInfo(userInput);
    } else {
      // 其他状态都重新开始
      await _handleClarification(userInput);
    }
  }

  Future<void> _analyzeMedicineInfo(String userInput) async {
    setState(() {
      _streamingAnswer = '';
    });

    try {
      // 构建可用药品列表
      String availableMedicines = '';
      if (_boxData.isNotEmpty) {
        availableMedicines = '\n\n**当前药盒中可设置提醒的药品：**\n';
        for (var item in _boxData) {
          availableMedicines += '- ${item['name']} (余量：${item['key']}份，每日${item['k']}次)\n';
        }
      }

      final prompt = '''
你是一个智能用药提醒设置助手。**重要限制：用户只能为药盒中已有的药品设置提醒！**

$availableMedicines

请仔细分析用户的语音输入，提取以下关键信息：

1. **药品名称**（必须）：只能从上述药盒中的药品选择
   - 必须完全匹配药盒中的药品名称
   - 如果用户说的药品不在药盒中，请提醒用户只能为药盒中的药品设置提醒

2. **服用时间**（必须）：识别时间表达，包括：
   - 具体时间：8点、8:00、早上8点、晚上8点
   - 时间描述：早上、中午、晚上、睡前、饭前、饭后
   - 频次：一天几次、每天几次

3. **提醒方式**（必须）：识别提醒类型：
   - 应用提醒、手机提醒、APP提醒
   - 日历提醒、日程提醒
   - 药盒提醒、智能药盒

用户输入：「$userInput」

请智能识别并转换时间格式，例如：
- "早上8点" → "08:00"
- "中午12点" → "12:00" 
- "晚上8点" → "20:00"
- "睡前" → "22:00"
- "一天三次" → ["08:00", "12:00", "18:00"]

如果药品在药盒中且信息完整，请返回JSON格式：
{
  "medicine_name": "药品名称",
  "times": ["08:00", "12:00", "18:00"],
  "remind_methods": ["应用提醒", "日历提醒"]
}

如果药品不在药盒中，请回复：
"抱歉，您只能为药盒中已有的药品设置提醒。当前药盒中的药品有：[列出药品名称]"

如果其他信息不完整，请友好地询问缺少的信息。
''';

      await for (final piece in _client.streamChat(messages: [{'role': 'user', 'content': prompt}])) {
        if (!mounted) return;
        setState(() {
          _streamingAnswer += piece;
        });
      }

      // 尝试解析AI回复
      try {
        final response = _streamingAnswer.trim();
        
        // 先尝试智能提取信息（不依赖JSON格式）
        _medicineName = _extractMedicineFromText(response);
        _reminderTimes = _extractTimesFromText(response);
        _reminderMethod = _extractMethodFromText(response);
        
        print('解析结果 - 药品: $_medicineName, 时间: $_reminderTimes, 方式: $_reminderMethod');
        
        // 如果智能提取失败，再尝试JSON解析
        if (_medicineName == null || _reminderTimes.isEmpty || _reminderMethod == null) {
          if (response.contains('{') && response.contains('}')) {
            final jsonStart = response.indexOf('{');
            final jsonEnd = response.lastIndexOf('}') + 1;
            final jsonStr = response.substring(jsonStart, jsonEnd);
            
            if (jsonStr.contains('"medicine_name"') && 
                jsonStr.contains('"times"') && 
                jsonStr.contains('"remind_methods"')) {
              
              // JSON提取信息
              _medicineName = _extractValue(jsonStr, 'medicine_name');
              final timesStr = _extractValue(jsonStr, 'times');
              _reminderTimes = timesStr.replaceAll('[', '').replaceAll(']', '').replaceAll('"', '').split(',').map((s) => s.trim()).toList();
              final methodsStr = _extractValue(jsonStr, 'remind_methods');
              _reminderMethod = methodsStr;
              
              print('JSON解析结果 - 药品: $_medicineName, 时间: $_reminderTimes, 方式: $_reminderMethod');
            }
          }
        }

        // 验证信息完整性
        if (_medicineName != null && _medicineName!.isNotEmpty && 
            _reminderTimes.isNotEmpty && _reminderMethod != null && _reminderMethod!.isNotEmpty) {
          
          // 验证药品是否在药盒中
          bool isValidMedicine = _boxData.any((item) => 
            item['name'].toString().toLowerCase().contains(_medicineName!.toLowerCase()) ||
            _medicineName!.toLowerCase().contains(item['name'].toString().toLowerCase()));
          
          if (!isValidMedicine) {
            String availableMedicines = _boxData.map((item) => item['name']).join('、');
            _addAIMessage('抱歉，您只能为药盒中已有的药品设置提醒。\n\n当前药盒中的药品有：$availableMedicines\n\n请重新选择药盒中的药品。');
            return;
          }
          
          // 找到匹配的药品名称
          final matchedMedicine = _boxData.firstWhere((item) => 
            item['name'].toString().toLowerCase().contains(_medicineName!.toLowerCase()) ||
            _medicineName!.toLowerCase().contains(item['name'].toString().toLowerCase())
          );
          _medicineName = matchedMedicine['name'];
          
          // 直接进入设置状态，不需要二次确认
          setState(() {
            _currentState = AIReminderState.setting;
          });

          _addAIMessage('正在为您设置$_medicineName的提醒...');

          try {
            await _createReminder();
            
        setState(() {
              _currentState = AIReminderState.success;
            });

            // 添加成功消息
            _addAIMessage('🎉 太棒了！设置成功👌');

            // 播放烟花动效
            _playFireworks();
            
            // 5秒后自动关闭
            Timer(const Duration(seconds: 5), () {
              if (mounted) {
                Navigator.pop(context, true);
              }
            });
          } catch (e) {
        setState(() {
              _currentState = AIReminderState.error;
            });
            _addAIMessage('设置提醒失败：$e');
          }
        } else {
          String availableMedicines = _boxData.isNotEmpty 
            ? '\n\n可选择的药品：${_boxData.map((item) => item['name']).join('、')}'
            : '';
          _addAIMessage('信息不完整，请重新描述。需要包含：药品名称（只能选择药盒中的药品）、服用时间、提醒方式。$availableMedicines');
      }
    } catch (e) {
        print('解析错误: $e');
        String availableMedicines = _boxData.isNotEmpty 
          ? '\n\n可选择的药品：${_boxData.map((item) => item['name']).join('、')}'
          : '';
        _addAIMessage('抱歉，处理您的请求时出现错误。请重新描述您的需求。$availableMedicines');
      }
    } catch (e) {
      _addAIMessage('抱歉，处理您的请求时出现错误，请重试。');
    } finally {
      setState(() {
        _streamingAnswer = '';
      });
    }
  }

  String _extractValue(String jsonStr, String key) {
    try {
      final pattern = RegExp('"$key":\\s*"([^"]*)"');
      final match = pattern.firstMatch(jsonStr);
      return match?.group(1) ?? '';
    } catch (e) {
      return '';
    }
  }

  // 智能提取药品名称
  String? _extractMedicineFromText(String text) {
    final lowerText = text.toLowerCase();
    
    // 检查是否包含药盒中的任何药品
    for (var item in _boxData) {
      final medicineName = item['name'].toString().toLowerCase();
      if (lowerText.contains(medicineName) || 
          lowerText.contains(medicineName.replaceAll(' ', ''))) {
        return item['name'];
      }
    }
    
    // 尝试从常见模式中提取
    final patterns = [
      RegExp(r'设置([^，,。\s]+)的?提醒'),
      RegExp(r'药品名称[：:]([^，,。\s]+)'),
      RegExp(r'([^，,。\s]+)(?:的?提醒|药品|药)'),
    ];
    
    for (var pattern in patterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        final extracted = match.group(1)?.trim();
        if (extracted != null && extracted.isNotEmpty) {
          // 检查提取的名称是否在药盒中
          for (var item in _boxData) {
            if (item['name'].toString().toLowerCase().contains(extracted.toLowerCase())) {
              return item['name'];
            }
          }
        }
      }
    }
    
    return null;
  }

  // 智能提取时间
  List<String> _extractTimesFromText(String text) {
    final List<String> times = [];
    
    // 时间模式匹配 - 按优先级排序，先匹配具体的上下文
      final timePatterns = [
      RegExp(r'今晚(\d{1,2})点?'), // 今晚8点 -> 20:00
      RegExp(r'今天晚上(\d{1,2})点?'), // 今天晚上8点 -> 20:00
      RegExp(r'晚上(\d{1,2})点?'), // 晚上8点 -> 20:00
      RegExp(r'早上(\d{1,2})点?'), // 早上8点 -> 08:00
      RegExp(r'上午(\d{1,2})点?'), // 上午8点 -> 08:00
      RegExp(r'中午(\d{1,2})点?'), // 中午12点 -> 12:00
      RegExp(r'下午(\d{1,2})点?'), // 下午2点 -> 14:00
      RegExp(r'(\d{1,2})[：:](\d{2})'), // 8:00, 20:30
      RegExp(r'(\d{1,2})点'), // 8点, 20点
    ];
    
    for (var pattern in timePatterns) {
      final matches = pattern.allMatches(text);
      for (var match in matches) {
        String timeStr = '';
        
        if (match.groupCount >= 2) {
          // HH:MM格式
          int hour = int.parse(match.group(1)!);
          int minute = int.parse(match.group(2)!);
          timeStr = '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
        } else if (match.groupCount >= 1) {
          // 只有小时
          int hour = int.parse(match.group(1)!);
          String patternText = pattern.pattern;
          
          // 根据匹配的模式和上下文调整时间
          if (patternText.contains('今晚') || patternText.contains('今天晚上') || patternText.contains('晚上')) {
            // 晚上时间：10点以下加12小时，10点以上保持不变
            if (hour < 12 && hour >= 6) {
              hour += 12;
            } else if (hour >= 20) {
              // 20点以上保持不变
            } else if (hour < 6) {
              // 1-5点认为是凌晨，加12小时变成下午
              hour += 12;
            }
            timeStr = '${hour.toString().padLeft(2, '0')}:00';
          } else if (patternText.contains('早上') || patternText.contains('上午')) {
            // 早上/上午时间
            if (hour >= 6 && hour <= 12) {
              timeStr = '${hour.toString().padLeft(2, '0')}:00';
            }
          } else if (patternText.contains('中午')) {
            // 中午时间
            timeStr = '${hour.toString().padLeft(2, '0')}:00';
          } else if (patternText.contains('下午')) {
            // 下午时间
            if (hour <= 12 && hour != 12) {
              hour += 12;
            }
            timeStr = '${hour.toString().padLeft(2, '0')}:00';
          } else {
            // 没有明确上下文的情况，保持原样
            timeStr = '${hour.toString().padLeft(2, '0')}:00';
          }
        }
        
        if (timeStr.isNotEmpty && !times.contains(timeStr)) {
          times.add(timeStr);
          print('提取时间: ${match.group(0)} -> $timeStr');
        }
      }
    }
    
    return times;
  }

  // 智能提取提醒方式
  String? _extractMethodFromText(String text) {
    final lowerText = text.toLowerCase();
    
    if (lowerText.contains('应用') || lowerText.contains('app') || lowerText.contains('手机')) {
      return '应用提醒';
    }
    if (lowerText.contains('日历') || lowerText.contains('日程')) {
      return '日历提醒';
    }
    if (lowerText.contains('药盒') || lowerText.contains('智能药盒')) {
      return '药盒提醒';
    }
    
    // 默认使用应用提醒
    return '应用提醒';
  }

  // 这些方法已经不需要了，因为我们简化了确认流程
  Future<void> _handleClarification(String userInput) async {
    // 重新开始设置流程
    setState(() {
      _currentState = AIReminderState.initial;
      _medicineName = null;
      _reminderTimes.clear();
      _reminderMethod = null;
      _choiceOptions.clear();
    });

    _addAIMessage('好的，请重新描述您的需求，我会重新为您设置。');
  }



  Future<void> _createReminder() async {
    // 根据提醒方式创建相应的提醒
    if (_reminderMethod?.contains('应用提醒') == true) {
          final appAlert = AppAlert();
      await appAlert.initialize();
      await appAlert.requestPermissions();
      
      final reminderDates = _generateReminderDates();
          await appAlert.scheduleReminders(
            dates: reminderDates,
        medicineId: 1,
            title: '用药提醒',
            message: '该服用 $_medicineName 了',
            advanceMinutes: 0,
          );
    }

    if (_reminderMethod?.contains('日历提醒') == true) {
          final calendarAlert = CalendarAlert();
      final reminderDates = _generateReminderDates();
          await calendarAlert.scheduleReminders(
            dates: reminderDates,
            title: '用药提醒 - $_medicineName',
            description: '该服用 $_medicineName 了',
            advanceMinutes: 0,
          );
    }

    if (_reminderMethod?.contains('药盒提醒') == true) {
          final boxAlert = BoxAlert();
      final reminderDates = _generateReminderDates();
          await boxAlert.scheduleReminders(
            dates: reminderDates,
            advanceMinutes: 0,
          );
    }

    // 保存到数据库
    final dbHelper = DatabaseHelper();
    await dbHelper.insertMedicine({
      'name': _medicineName,
      'times': _reminderTimes.join(','),
      'remind_type': _reminderMethod,
      'dose': '1片',
      'freq_days': '1,1,1,1,1,1,1',
      'start_date': DateTime.now().toIso8601String(),
      'end_date': DateTime.now().add(const Duration(days: 30)).toIso8601String(),
      'only_record': 0,
      'created_at': DateTime.now().toIso8601String(),
    });

    // 云同步
    try {
      await _syncService.autoSync();
      print('提醒已同步到云端');
    } catch (e) {
      print('云同步失败: $e');
    }
  }

  List<DateTime> _generateReminderDates() {
    final List<DateTime> dates = [];
    final now = DateTime.now();
    
    for (final timeStr in _reminderTimes) {
      try {
        final parts = timeStr.split(':');
        final hour = int.parse(parts[0]);
        final minute = int.parse(parts[1]);
        
        // 先添加今天的时间（如果还没过的话）
        final todayDate = DateTime(now.year, now.month, now.day, hour, minute);
        if (todayDate.isAfter(now)) {
          dates.add(todayDate);
          print('添加今天的提醒时间: $todayDate');
        } else {
          // 如果今天的时间已经过了，添加明天的
          final tomorrowDate = DateTime(now.year, now.month, now.day + 1, hour, minute);
          dates.add(tomorrowDate);
          print('今天时间已过，添加明天的提醒时间: $tomorrowDate');
        }
        
        // 继续为接下来的29天生成提醒
        for (int i = 1; i < 30; i++) {
          final date = DateTime(now.year, now.month, now.day + i, hour, minute);
            dates.add(date);
        }
      } catch (e) {
        print('解析时间失败: $timeStr');
      }
    }
    
    return dates;
  }

  void _playFireworks() {
    _fireworksController.forward();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.9,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
      ),
          child: Column(
          children: [
          // 顶部标题栏
        Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
            ),
            child: const Text(
              'AI提醒',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
          ),
          const Divider(height: 1),
          
          // 对话内容区域
        Expanded(
          child: Container(
              color: Colors.white,
              child: ListView.builder(
            padding: const EdgeInsets.all(16),
                    itemCount: _chatMessages.length,
                    itemBuilder: (context, index) {
                      final message = _chatMessages[index];
    if (message.isUser) {
                    // 用户消息
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            message.text,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: Colors.black87,
              height: 1.35,
            ),
          ),
        ),
      );
    } else {
                     // AI消息
                     if (message.isGuide) {
                       // 使用指南：居中显示，不显示"回答"标签
                       return Padding(
                         padding: const EdgeInsets.only(bottom: 16),
                         child: Column(
                           children: [
                             Container(
                               width: double.infinity,
                               padding: const EdgeInsets.all(16),
                               decoration: BoxDecoration(
                                 color: const Color(0xFFF8F9FA),
                                 borderRadius: BorderRadius.circular(16),
                                 border: Border.all(color: const Color(0xFFE9ECEF)),
                               ),
                                                                child: MarkdownBody(
                                   data: message.text,
                                   selectable: true,
                                   styleSheet: MarkdownStyleSheet(
                                   p: const TextStyle(
                                     fontSize: 16,
                                     color: Colors.black87,
                                     height: 1.6,
                                   ),
                                   strong: const TextStyle(
                                     fontWeight: FontWeight.bold,
                                   ),
                                 ),
                               ),
                             ),
                           ],
                         ),
                       );
                     } else {
                       // 普通AI消息：显示"回答"标签
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                Icon(Icons.smart_toy_outlined, color: Color(0xFF6366F1), size: 18),
                SizedBox(width: 6),
                Text('回答', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.w600)),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(0),
              child: MarkdownBody(
                                 data: message.text,
                selectable: true,
                styleSheet: MarkdownStyleSheet(
                  p: const TextStyle(
                    fontSize: 15,
                    color: Colors.black87,
                    height: 1.6,
                  ),
                                   strong: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                  ),
                  ),
                ),
                             // 选择按钮
                             if (_choiceOptions.isNotEmpty && index == _chatMessages.length - 1)
                               _buildChoiceButtons(),
          ],
        ),
      );
    }
  }
                },
              ),
            ),
          ),
          
          // 底部输入区域
        Container(
            color: Colors.white,
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
                // 输入框和按钮
              Row(
                children: [
                    // 语音按钮
                    GestureDetector(
                      onTap: _isRecognizing ? _stopVoiceRecognition : _startVoiceRecognition,
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: _isRecognizing ? const Color(0xFFEEF2FF) : const Color(0xFFF5F5F5),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Icon(
                          _isRecognizing ? Icons.stop_circle_outlined : Icons.mic_none,
                          color: _isRecognizing ? const Color(0xFFEF4444) : Colors.grey[600],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // 文字输入框
                    Expanded(
                      child: TextField(
                        controller: _textController,
                        onSubmitted: (text) => _sendMessage(),
                        decoration: InputDecoration(
                          hintText: '输入文字...',
                          hintStyle: TextStyle(color: Colors.grey[400], fontSize: 14),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide(color: Colors.grey[300]!),
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        ),
                      ),
                    ),
                  const SizedBox(width: 8),
                     // 发送按钮
                     GestureDetector(
                       onTap: _sendMessage,
                       child: Container(
                         width: 48,
                         height: 48,
                         decoration: BoxDecoration(
                           color: const Color(0xFF6366F1),
                           borderRadius: BorderRadius.circular(24),
                         ),
                         child: const Icon(
                           Icons.send,
                           color: Colors.white,
                           size: 20,
                         ),
                       ),
                     ),
                  ],
                ),
                
                // 语音识别状态
                if (_isRecognizing) ...[
                  const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
                      color: const Color(0xFFEEF2FF),
                      borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
                        _buildRecognizingBars(),
                        const SizedBox(width: 12),
                        Expanded(
                child: Text(
                            _recognizedText.isEmpty ? '正在识别...' : '识别结果：$_recognizedText',
                            style: const TextStyle(color: Color(0xFF6366F1)),
                ),
              ),
            ],
          ),
        ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChoiceButtons() {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Row(
        children: _choiceOptions.map((option) {
          return Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              child: ElevatedButton(
                onPressed: () {
                  _processUserInput(option);
                  setState(() {
                    _choiceOptions.clear();
                  });
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6366F1),
                  foregroundColor: Colors.white,
                  elevation: 2,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                child: Text(
                  option,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildRecognizingBars() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(4, (index) {
        return AnimatedBuilder(
          animation: _asrAnimController,
          builder: (context, child) {
            final height = 20 + 10 * (0.5 + 0.5 * 
              ((_asrAnimController.value + index * 0.25) % 1.0).abs());
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 2),
              width: 4,
              height: height,
              decoration: BoxDecoration(
                color: const Color(0xFF6366F1),
                borderRadius: BorderRadius.circular(2),
              ),
            );
          },
        );
      }),
    );
  }
}

enum AIReminderState {
  initial,
  clarification,
  confirmation,
  setting,
  success,
  error,
}

class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final bool isGuide;

  ChatMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.isGuide = false,
  });
}
