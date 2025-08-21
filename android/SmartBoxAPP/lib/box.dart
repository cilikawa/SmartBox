import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:image_picker/image_picker.dart';
import 'home.dart';
import 'http.dart' as http;
import 'GetStatus.dart' as getstatus;
import 'customWidget.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'database/database_helper.dart';
import 'calculator.dart';
import 'disconncet.dart';

class BoxPage extends StatefulWidget {
  const BoxPage({super.key});

  @override
  State<BoxPage> createState() => _BoxPageState();
}

class _BoxPageState extends State<BoxPage> with TickerProviderStateMixin, WidgetsBindingObserver {
  bool boxFinderOn = false;
  int _selectedIndex = 1;
  bool _isPageVisible = true; // 页面是否可见

  List<Map<String, dynamic>> idValueList = [];
  Timer? _timer;

  String selectedKey = 'key0';
  final List<String> keyOptions = ['key0', 'key1', 'key2', 'key3', 'key4', 'key5'];
  final TextEditingController valueController = TextEditingController();
  bool isSubmitting = false;
  String deviceStatus = 'UNKNOWN';
  String lastDeviceStatus = 'UNKNOWN';

  // 新增加载状态
  bool isLoading = false;
  int loadingPage = 0;
  BuildContext? _loadingDialogContext;
  final http.AliyunIoTClient client = http.AliyunIoTClient();
  final MedicineCalculator _calculator = MedicineCalculator();

  List<String> customModules = [];
  Map<String, File?> keyImages = {};
  final String imagePathPrefix = 'box_image_';
  Map<String, bool> isShaking = {};
  Map<String, AnimationController> shakeControllers = {};
  Map<String, GlobalKey> imageKeys = {};
  bool isInDeleteMode = false;  // 新增：是否处于删除模式
  
  // 药品剂量设置相关状态
  Map<String, int> currentDoses = {};  // 每个药品的当前剂量次数
  Map<String, bool> isModifyingDoses = {};  // 每个药品是否正在修改剂量
  Map<String, bool> isDoseModifying = {};  // 每个药品是否正在修改中

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // 初始化所有可能的key的GlobalKey
    for (String key in ['key0', 'key1', 'key2', 'key3', 'key4', 'key5']) {
      imageKeys[key] = GlobalKey();
      // 初始化抖动控制器
      shakeControllers[key] = AnimationController(
        duration: const Duration(milliseconds: 50),  // 更快的抖动周期
        vsync: this,
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadSavedImages();
      _fetchAndCache();
      _startAutoFetch();
    });
    _syncAlertStatusFromCloud();
    _loadCustomModules();
    _calculator.initialize();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    setState(() {
      _isPageVisible = state == AppLifecycleState.resumed;
    });
    
    if (_isPageVisible) {
      // 页面变为可见时，立即获取一次数据
      _fetchAndCache(showLoading: false);
      _startAutoFetch();
    } else {
      // 页面不可见时，停止自动获取
      _timer?.cancel();
    }
  }

  void _startAutoFetch() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (_isPageVisible) {
        _fetchAndCache(showLoading: false);
      }
    });
  }

  Future<void> _fetchAndCache({bool showLoading = false}) async {
    setState(() {
      isLoading = true;
      loadingPage = 0;
    });
    // 只有在手动刷新时才弹窗
    if (showLoading && mounted) {
      _showLoadingDialog();
    }

    try {
      final result = await client.QueryDevicePropertyStatus(
        onProgress: (currentPage, totalPage) {
          if (mounted) {
            setState(() {
              loadingPage = currentPage;
            });
          }
        },
      );
      final rawJson = result['raw'] as String;
      final Map<String, dynamic> rawMap = json.decode(rawJson);
      final list = (rawMap['Data']?['List']?['PropertyStatusInfo'] as List<dynamic>? ?? [])
          .map((e) => e as Map<String, dynamic>)
          .toList();
      
      // 更新剂量数据从云平台
      await _updateDoseDataFromCloud(list);
      
      String status = 'UNKNOWN';
      try {
        final statusClient = getstatus.AliyunIoTClient();
        status = await statusClient.getDeviceStatusValue();
      } catch (_) {}
      if (lastDeviceStatus == 'OFFLINE' && status == 'ONLINE') {
        final httpClient = http.AliyunIoTClient();
        final success = await httpClient.initializeDeviceProperties();
        await _writeLog('Status changed OFFLINE -> ONLINE, initializeDeviceProperties: ' + success.toString());
      } else if (lastDeviceStatus != status) {
        await _writeLog('Status changed $lastDeviceStatus -> $status');
      }
      lastDeviceStatus = status;
      if (!mounted) return;
      setState(() {
        idValueList = list;
        deviceStatus = status;
        isLoading = false;
      });

      if (rawJson.isNotEmpty) {
        final dir = await getApplicationDocumentsDirectory();
        final cacheDir = Directory('${dir.path}/cache');
        if (!await cacheDir.exists()) {
          await cacheDir.create(recursive: true);
        }
        final now = DateTime.now();
        final fileName = '${now.toIso8601String().replaceAll(':', '-')}.json';
        final file = File('${cacheDir.path}/$fileName');
        await file.writeAsString(rawJson);
      }
    } finally {
      // 关闭加载框
      if (_loadingDialogContext != null && Navigator.of(_loadingDialogContext!).canPop()) {
        Navigator.of(_loadingDialogContext!).pop();
      }
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // 从云平台更新剂量数据
  Future<void> _updateDoseDataFromCloud(List<Map<String, dynamic>> idValueList) async {
    try {
      // 提取k0-k3的剂量数据
      for (int i = 0; i < 4; i++) {
        final keyId = 'k$i';
        final doseItem = idValueList.firstWhere(
          (item) => item['Identifier'] == keyId,
          orElse: () => {'Value': '1'},
        );
        
        final doseValue = int.tryParse(doseItem['Value'].toString()) ?? 1;
        print('从云平台更新剂量: $keyId = $doseValue');
        
        setState(() {
          currentDoses[keyId] = doseValue;
        });
      }
    } catch (e) {
      print('更新剂量数据失败: $e');
    }
  }

  // 构建状态指示器
  Widget _buildStatusIndicator(Map<String, dynamic> idMap) {
    final key4Value = int.tryParse(idMap['key4']?.toString() ?? '0') ?? 0;
    final key5Value = int.tryParse(idMap['key5']?.toString() ?? '0') ?? 0;
    
    String statusText = '';
    if (key4Value == 1) {
      statusText = '用药';
    } else if (key5Value == 1) {
      statusText = '放药';
    }
    
    if (statusText.isEmpty) {
      return const SizedBox.shrink(); // 如果没有状态，不显示指示器
    }
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF43B883),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        statusText,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Future<void> _syncAlertStatusFromCloud() async {
    setState(() { isLoading = true; });
    try {
      final result = await client.QueryDevicePropertyStatus();
      final rawJson = result['raw'] as String;
      final Map<String, dynamic> rawMap = json.decode(rawJson);
      final List<dynamic> idValueList = rawMap['Data']?['List']?['PropertyStatusInfo'] ?? [];
      final alertItem = idValueList.firstWhere(
        (item) => item['Identifier'] == 'alert',
        orElse: () => null,
      );
      if (alertItem != null) {
        setState(() {
          boxFinderOn = alertItem['Value'].toString() == '1';
        });
      }
    } catch (e) {
      print('云端获取alert失败: $e');
    }
    setState(() { isLoading = false; });
  }

  Future<void> _toggleAlertStatus() async {
    if (isLoading) return;
    
    setState(() { isLoading = true; });
    
    // 显示中央加载动画
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return WillPopScope(
          onWillPop: () async => false,
          child: Center(
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF43B883)),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    boxFinderOn ? '关闭报警...' : '发送报警...',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    
    try {
      // 发送报警信号
    final newValue = boxFinderOn ? 0 : 1;
    final success = await client.setDeviceProperty(key: 'alert', value: newValue);
      
      // 关闭加载对话框
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      }
      
    if (success) {
        // 直接更新本地状态，不等待轮询
        setState(() {
          boxFinderOn = !boxFinderOn;
          isLoading = false;
        });
        
        // 显示成功提示
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(boxFinderOn ? '报警信号发送成功！' : '报警已关闭'),
            backgroundColor: const Color(0xFF43B883),
            duration: const Duration(seconds: 2),
          ),
        );
    } else {
        // 发送失败
      setState(() { isLoading = false; });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(boxFinderOn ? '关闭报警失败，请重试' : '报警信号发送失败，请重试'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      // 关闭加载对话框
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      }
      
      setState(() { isLoading = false; });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('操作失败: $e'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _showLoadingDialog() {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        _loadingDialogContext = context; // 保存对话框的BuildContext
        return WillPopScope(
          onWillPop: () async => false, // 阻止返回按钮关闭
          child: Center(
            child: Stack(
              alignment: Alignment.topRight,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 32),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 16,
                      ),
                    ],
                  ),
                  child: const Text(
                    '正在查询中',
                    style: TextStyle(fontSize: 22, color: Color(0xFF222244), fontWeight: FontWeight.w500),
                  ),
                ),
                Positioned(
                  top: 0,
                  right: 0,
                  child: IconButton(
                    icon: const Icon(Icons.close, color: Colors.grey),
                    onPressed: () {
                      Navigator.of(context).pop(); // 关闭对话框
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ).then((_) {
      _loadingDialogContext = null; // 对话框关闭时清除BuildContext
    });
  }

  Future<void> _writeLog(String content) async {
    final dir = await getApplicationDocumentsDirectory();
    final cacheDir = Directory('${dir.path}/cache');
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }
    final logFile = File('${cacheDir.path}/status_log.txt');
    final now = DateTime.now().toIso8601String();
    await logFile.writeAsString('[' + now + '] ' + content + '\n', mode: FileMode.append);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _calculator.dispose();
    for (var controller in shakeControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _onNavTapped(int index) {
    if (index == _selectedIndex) return;
    setState(() {
      _selectedIndex = index;
    });
    if (index == 0) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const HomeScreen()),
      );
    } else if (index == 1) {
      // 当前页面
    } else {
      // 其它页面可根据实际情况跳转
      // ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('功能开发中')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) {
        if (isInDeleteMode) {
          _stopAllShaking();
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF7F8FA),
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 18),
                const Text(
                  '控制中心',
                  style: TextStyle(
                    color: Color(0xFF222244),
                    fontWeight: FontWeight.bold,
                    fontSize: 32,
                  ),
                  textAlign: TextAlign.left,
                ),
                const SizedBox(height: 18),
                ..._buildCustomModules(),
                Center(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF43B883),
                      elevation: 0,
                      side: const BorderSide(color: Color(0xFF43B883), width: 1.5),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 10),
                    ),
                    icon: const Icon(Icons.add, size: 22),
                    label: const Text('定制小组件', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
                    onPressed: () async {
                      final result = await Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => const CustomWidgetConfigPage()),
                      );
                      if (result == true) {
                        await _loadCustomModules();
                        setState(() {});
                      }
                    },
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildCustomModules() {
    final List<Widget> widgets = [];
    for (final key in customModules) {
      switch (key) {
        case 'status':
          widgets.add(_statusCard());
          widgets.add(const SizedBox(height: 18));
          break;
        case 'findBox':
          widgets.add(_findBoxCard());
          widgets.add(const SizedBox(height: 16));
          break;
        case 'visualization':
          widgets.add(_boxVisualizationCard());
          widgets.add(const SizedBox(height: 18));
          break;
        case 'iotStatus':
          widgets.add(_iotStatusCard());
          widgets.add(const SizedBox(height: 16));
          break;
      }
    }
    return widgets;
  }

  Widget _statusCard() {
    return Card(
      elevation: 4,
      color: Colors.white,
      shadowColor: Colors.black.withValues(alpha: 0.2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                Icon(Icons.link, color: Color(0xFF43B883)),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '药盒连接状态',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  Icons.circle,
                  color: deviceStatus == 'ONLINE' ? Colors.green : Colors.red,
                  size: 16,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    deviceStatus == 'ONLINE' ? '已连接' : '未连接',
                    style: const TextStyle(fontSize: 15, color: Colors.black87),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Spacer(),
                GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => DisconnectPage(
                          deviceStatus: deviceStatus,
                          idValueList: idValueList,
                        ),
                      ),
                    );
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Text(
                        '连接失败？查看解决方案',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      SizedBox(width: 4),
                      Icon(Icons.arrow_forward_ios, color: Colors.grey, size: 12),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _findBoxCard() {
    return Card(
      elevation: 4,
      color: Colors.white,
      shadowColor: Colors.black.withOpacity(0.2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                Icon(Icons.notifications_active_outlined, color: Color(0xFF43B883)),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '寻找药盒',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Center(
              child: GestureDetector(
                onTap: isLoading ? null : _toggleAlertStatus,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: Colors.transparent,
                  ),
              child: Column(
                children: [
                      Icon(
                        boxFinderOn ? Icons.power_settings_new_outlined : Icons.power_settings_new,
                        size: 38,
                        color: boxFinderOn ? Colors.red : Colors.green,
                    ),
                      const SizedBox(height: 8),
                  Text(
                        boxFinderOn ? '关' : '开',
                    style: TextStyle(
                      fontSize: 16,
                          color: boxFinderOn ? Colors.red : Colors.green,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _iotStatusCard() {
    return Card(
      elevation: 4,
      color: Colors.white,
      shadowColor: Colors.black.withValues(alpha: 0.2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                Icon(Icons.memory, color: Color(0xFF43B883)),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '设备属性状态',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...idValueList.map((item) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(
                '${item['Identifier']}: ${item['Value']}',
                style: const TextStyle(fontSize: 15, color: Colors.black87),
              ),
            )),
          ],
        ),
      ),
    );
  }

  Widget _boxVisualizationCard() {
    final List<String> keyIds = ['key0', 'key1', 'key2', 'key3', 'key4', 'key5'];
    final Map<String, dynamic> idMap = { for (var item in idValueList) item['Identifier']: item['Value'] };
    return Card(
      elevation: 4,
      color: Colors.white,
      shadowColor: Colors.black.withValues(alpha: 0.2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      margin: const EdgeInsets.all(8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.add_circle, color: Color(0xFF43B883)),
                const SizedBox(width: 8),
                const Text('药盒可视化', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF222244))),
                const Spacer(),
                // 状态指示器
                _buildStatusIndicator(idMap),
                const SizedBox(width: 8),
                // 刷新按钮
                IconButton(
                  icon: const Icon(Icons.refresh, color: Color(0xFF43B883), size: 22),
                  tooltip: '刷新',
                  onPressed: isLoading ? null : () => _fetchAndCache(showLoading: true),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: keyIds
                    .where((keyId) => !keyId.contains('key4') && !keyId.contains('key5')) // 隐藏key4和key5
                    .map((keyId) {
                  final nameId = 'name${keyId.substring(3)}';
                  final keyValue = idMap[keyId]?.toString() ?? '';
                  final nameValue = idMap[nameId]?.toString() ?? '';
                  return _keyCard(keyId, keyValue, nameValue);
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _initShakeController(String keyId) {
    if (!shakeControllers.containsKey(keyId)) {
      shakeControllers[keyId] = AnimationController(
        duration: const Duration(milliseconds: 50),
        vsync: this,
      );
    }
  }

  Widget _keyCard(String keyId, String keyValue, String nameValue) {
    _initShakeController(keyId);
    final shakeAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 0.0, end: 0.8)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25.0,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.8, end: -0.8)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50.0,
      ),
      TweenSequenceItem(
        tween: Tween(begin: -0.8, end: 0.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25.0,
      ),
    ]).animate(shakeControllers[keyId]!);

    // 根据keyId获取药盒编号
    final int boxNumber = int.parse(keyId.substring(3)) + 1;

    return Container(
      width: 150,
      margin: const EdgeInsets.only(right: 16),
      child: Card(
        color: Colors.white,
        shadowColor: Colors.black.withValues(alpha: 0.2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        elevation: 4,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 药盒编号
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF43B883),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '药盒$boxNumber',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              GestureDetector(
                onTapDown: (details) async {
                  if (keyImages[keyId] == null && !isInDeleteMode) {
                    final RenderBox? imageBox = imageKeys[keyId]?.currentContext?.findRenderObject() as RenderBox?;
                    if (imageBox != null) {
                      final position = imageBox.localToGlobal(Offset.zero);
                      final size = imageBox.size;
                      
                      await showImagePickerMenu(
                        context,
                        position,
                        size,
                        (File? image) {
                          if (image != null) {
                            _saveImage(keyId, image);
                          }
                        },
                      );
                    }
                  }
                },
                onLongPressStart: (_) {
                  _startShaking(keyId);
                },
                child: Stack(
                  children: [
                    AnimatedBuilder(
                      animation: shakeAnimation,
                      builder: (context, child) {
                        return Transform.rotate(
                          angle: (isShaking[keyId] == true) ? shakeAnimation.value * 0.05 : 0,
                          child: child,
                        );
                      },
                      child: Container(
                        key: imageKeys[keyId],
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          color: Colors.grey[300],
                          borderRadius: BorderRadius.circular(16),
                          image: keyImages[keyId] != null
                              ? DecorationImage(
                                  image: FileImage(keyImages[keyId]!),
                                  fit: BoxFit.cover,
                                )
                              : null,
                        ),
                        alignment: Alignment.center,
                        child: keyImages[keyId] == null
                            ? const Text('图片', style: TextStyle(fontSize: 20, color: Colors.black54))
                            : null,
                      ),
                    ),
                    if (isShaking[keyId] == true && keyImages[keyId] != null)
                      Positioned(
                        top: -8,
                        right: -8,
                        child: GestureDetector(
                          onTap: () {
                            showDialog(
                              context: context,
                              builder: (context) => AlertDialog(
                                backgroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                title: const Text('删除图片'),
                                content: const Text('确定要删除这张图片吗？'),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(context),
                                    child: const Text('取消'),
                                  ),
                                  TextButton(
                                    onPressed: () {
                                      Navigator.pop(context);
                                      _deleteImage(keyId);
                                    },
                                    child: const Text(
                                      '删除',
                                      style: TextStyle(color: Colors.red),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: Colors.red,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                nameValue,
                style: const TextStyle(fontSize: 18, color: Color(0xFF43B883), fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 4),
              Text(
                keyValue,
                style: const TextStyle(fontSize: 16, color: Color(0xFF43B883)),
              ),
              const SizedBox(height: 8),
              // 药品剂量设置组件（集成名称和数值修改功能）
              _buildDoseSettingCard(keyId, keyValue, nameValue),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  void _showEditDialogForKeyAndName(String keyId, String keyValue, String nameValue) {
    final keyController = TextEditingController(text: keyValue);
    final nameController = TextEditingController(text: nameValue);
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('修改 $keyId'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: '名称'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: keyController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: '数值(0-100)'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            ElevatedButton(
              onPressed: () async {
                final newName = nameController.text;
                final newValue = int.tryParse(keyController.text);
                if (newValue == null || newValue < 0 || newValue > 100) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('输入0-100之间的数字')),
                  );
                  return;
                }
                // 检查变化
                final bool valueChanged = newValue.toString() != keyValue;
                final bool nameChanged = newName != nameValue;
                if (!valueChanged && !nameChanged) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('未做任何修改')),
                  );
                  return;
                }
                Navigator.pop(context);
                setState(() => isSubmitting = true);
                final client = http.AliyunIoTClient();
                bool success = false;
                if (valueChanged && nameChanged) {
                  // 两个都变了
                  success = await client.setDevicePropertiesV2({
                    keyId: newValue,
                    'name${keyId.substring(3)}': newName,
                  });
                } else if (valueChanged) {
                  // 只变数值
                  success = await client.setDeviceProperty(key: keyId, value: newValue);
                } else if (nameChanged) {
                  // 只变名称
                  success = await client.setDeviceProperty(key: 'name${keyId.substring(3)}', value: newName);
                }
                setState(() => isSubmitting = false);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(success ? '修改成功' : '修改失败')),
                );
                // 修改后刷新
                await _fetchAndCache();
                // 如果修改的是药量（key值），重新计算
                if (valueChanged) {
                  await _calculator.recalculate();
                }
              },
              child: const Text('提交'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _loadCustomModules() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final List<String>? savedKeys = prefs.getStringList('custom_box_modules');
      setState(() {
        customModules = savedKeys ?? ['status', 'findBox', 'visualization', 'iotStatus'];
      });
    } catch (_) {
      setState(() {
        customModules = ['status', 'findBox', 'visualization', 'iotStatus'];
      });
    }
  }

  //加载图片
  Future<void> _loadSavedImages() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final dir = await getApplicationDocumentsDirectory();
      
      // 遍历所有可能的key
      for (String key in ['key0', 'key1', 'key2', 'key3', 'key4', 'key5']) {
        final imagePath = prefs.getString('${imagePathPrefix}$key');
        if (imagePath != null) {
          final file = File('${dir.path}/$imagePath');
          if (await file.exists()) {
            setState(() {
              keyImages[key] = file;
            });
          }
        }
      }
    } catch (e) {
      print('加载图片失败: $e');
    }
  }

  //保存图片
  Future<void> _saveImage(String keyId, File imageFile) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
      final savedImage = await imageFile.copy('${dir.path}/$fileName');
      
      // 保存图片路径到 SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('${imagePathPrefix}$keyId', fileName);
      
      setState(() {
        keyImages[keyId] = savedImage;
      });
    } catch (e) {
      print('保存图片失败: $e');
    }
  }

  void _startShaking(String keyId) {
    if (!isInDeleteMode && keyImages[keyId] != null) {
      setState(() {
        isInDeleteMode = true;
        isShaking[keyId] = true;
      });
      // 启动抖动动画
      shakeControllers[keyId]?.repeat(reverse: true);
      
      // 2秒后开始所有图片的抖动
      Future.delayed(const Duration(seconds: 2), () {
        if (isShaking[keyId] == true) {
          _startAllShaking();
        }
      });
    }
  }

  void _startAllShaking() {
    setState(() {
      for (String key in keyImages.keys) {
        if (keyImages[key] != null) {
          isShaking[key] = true;
          shakeControllers[key]?.repeat(reverse: true);
        }
      }
    });
  }

  void _stopAllShaking() {
    setState(() {
      isInDeleteMode = false;
      isShaking.clear();
      for (var controller in shakeControllers.values) {
        controller.stop();
      }
    });
  }

  Future<void> _deleteImage(String keyId) async {
    _stopAllShaking();
    try {
      final prefs = await SharedPreferences.getInstance();
      final imagePath = prefs.getString('${imagePathPrefix}$keyId');
      
      if (imagePath != null) {
        final dir = await getApplicationDocumentsDirectory();
        final file = File('${dir.path}/$imagePath');
        if (await file.exists()) {
          await file.delete();
        }
        await prefs.remove('${imagePathPrefix}$keyId');
      }
      
      setState(() {
        keyImages[keyId] = null;
      });
    } catch (e) {
      print('删除图片失败: $e');
    }
  }

  Future<void> showImagePickerMenu(
    BuildContext context,
    Offset position,
    Size size,
    Function(File?) onImageSelected,
  ) async {
    final RenderBox overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    
    await showMenu(
      context: context,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: Colors.white,
      elevation: 8,
      position: RelativeRect.fromRect(
        Rect.fromPoints(
          position,
          position.translate(size.width, size.height),
        ),
        Offset.zero & overlay.size,
      ),
      items: [
        PopupMenuItem(
          height: 40,
          padding: EdgeInsets.zero,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            minLeadingWidth: 24,
            leading: const Icon(Icons.camera_alt, color: Color(0xFF43B883), size: 20),  // 图标大小
            title: const Text('拍照', style: TextStyle(fontSize: 14)),
            onTap: () async {
              Navigator.pop(context);
              final XFile? image = await ImagePicker().pickImage(source: ImageSource.camera);
              if (image != null) {
                onImageSelected(File(image.path));
              }
            },
          ),
        ),
        const PopupMenuItem(
          height: 1,
          padding: EdgeInsets.zero,
          child: Divider(height: 1),
        ),
        PopupMenuItem(
          height: 40,
          padding: EdgeInsets.zero,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            minLeadingWidth: 24,  // 图标占用空间
            leading: const Icon(Icons.photo_library, color: Color(0xFF43B883), size: 20),  // 减小图标大小
            title: const Text('从相册选择', style: TextStyle(fontSize: 14)),
            onTap: () async {
              Navigator.pop(context);
              final XFile? image = await ImagePicker().pickImage(source: ImageSource.gallery);
              if (image != null) {
                onImageSelected(File(image.path));
              }
            },
          ),
        ),
      ],
    );
  }

  // 构建药品剂量设置卡片（集成名称和数值修改功能）
  Widget _buildDoseSettingCard(String keyId, String keyValue, String nameValue) {
    final currentDose = currentDoses[keyId] ?? 1;
    final isModifyingDose = isModifyingDoses[keyId] ?? false;
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF43B883),
          width: 2,
        ),
        gradient: const LinearGradient(
          colors: [Color(0xFF43B883), Color(0xFF2E8B57)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF43B883).withValues(alpha: 0.3),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            '1次',
            style: TextStyle(
              fontSize: 14,
              color: Colors.white,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            '${currentDose}片',
            style: const TextStyle(
              fontSize: 14,
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: isModifyingDose ? null : () => _showBottomSheetDialog(keyId, keyValue, nameValue),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                '修改',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 显示剂量修改对话框
  void _showDoseModifyDialog(String keyId) {
    int tempDose = currentDoses[keyId] ?? 1;
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('修改服药次数'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('请选择每日服药次数：'),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: List.generate(5, (index) {
                      final dose = index + 1;
                      return GestureDetector(
                        onTap: () {
                          tempDose = dose;
                          setDialogState(() {});
                        },
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: tempDose == dose ? const Color(0xFF43B883) : Colors.grey[300],
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Center(
                            child: Text(
                              '$dose',
                              style: TextStyle(
                                color: tempDose == dose ? Colors.white : Colors.black,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('取消'),
                ),
                ElevatedButton(
                  onPressed: () {
                    // 检查是否与当前值相同
                    final currentDose = currentDoses[keyId] ?? 1;
                    if (tempDose == currentDose) {
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('修改值与当前值相同，无需修改'),
                          backgroundColor: Colors.orange,
                        ),
                      );
                      return;
                    }
                    
                    Navigator.pop(context);
                    _submitDoseModification(tempDose, keyId);
                  },
                  child: const Text('提交'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // 提交剂量修改
  Future<void> _submitDoseModification(int newDose, String keyId) async {
    setState(() {
      isDoseModifying[keyId] = true;
    });

    // 显示加载动画
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return WillPopScope(
          onWillPop: () async => false,
          child: Center(
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF43B883)),
                  ),
                  SizedBox(height: 16),
                  Text(
                    '正在修改中...',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    try {
      // 从keyId提取药品索引 (例如: key0 -> 0, key1 -> 1)
      final medicineIndex = int.parse(keyId.substring(3));
      
      // 发送剂量数据到云平台
      final client = http.AliyunIoTClient();
      final success = await client.uploadMedicineDose(newDose, medicineIndex);
      
      if (success) {
        // 每秒查询5次，最多5秒
        bool doseSet = false;
        for (int i = 0; i < 5; i++) {
          await Future.delayed(const Duration(seconds: 1));
          final currentDose = await client.queryMedicineDose(medicineIndex);
          if (currentDose == newDose) {
            doseSet = true;
            break;
          }
        }

        // 关闭加载对话框
        if (Navigator.canPop(context)) {
          Navigator.pop(context);
        }

        if (doseSet) {
          // 修改成功
          setState(() {
            currentDoses[keyId] = newDose;
            isDoseModifying[keyId] = false;
          });

          // 保存到本地数据库
          await _saveDoseToDatabase(newDose, keyId);
          
          // 重新计算药量
          await _calculator.recalculate();

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('修改成功！'),
              backgroundColor: Color(0xFF43B883),
            ),
          );
        } else {
          // 修改失败
          setState(() {
            isDoseModifying[keyId] = false;
          });

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('修改失败，请重试'),
              backgroundColor: Colors.red,
            ),
          );
        }
      } else {
        // 关闭加载对话框
        if (Navigator.canPop(context)) {
          Navigator.pop(context);
        }

        setState(() {
          isDoseModifying[keyId] = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('发送失败，请重试'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      // 关闭加载对话框
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      }

      setState(() {
        isDoseModifying[keyId] = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('发生错误: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // 显示底部弹出窗口（集成剂量、名称、数值修改）
  void _showBottomSheetDialog(String keyId, String keyValue, String nameValue) {
    int tempDose = currentDoses[keyId] ?? 1;
    String tempName = nameValue;
    String tempKeyValue = keyValue;
    
    // 获取当前药盒状态
    final Map<String, dynamic> idMap = { for (var item in idValueList) item['Identifier']: item['Value'] };
    final key4Value = int.tryParse(idMap['key4']?.toString() ?? '0') ?? 0;
    final key5Value = int.tryParse(idMap['key5']?.toString() ?? '0') ?? 0;
    
    // 判断是否为用药模式
    final bool isMedicationMode = key4Value == 1;
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setBottomSheetState) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.7,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
              ),
              child: Column(
                children: [
                  // 拖拽指示器
                  Container(
                    margin: const EdgeInsets.only(top: 12),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey[300]!,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 20),
                  
                  // 标题
                  Text(
                    isMedicationMode ? '修改服用剂量' : '修改药品信息',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF222244),
                    ),
                  ),
                  if (isMedicationMode) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      margin: const EdgeInsets.symmetric(horizontal: 20),
                      decoration: BoxDecoration(
                        color: const Color(0xFF43B883).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        '当前为用药模式，仅可修改服用剂量',
                        style: TextStyle(
                          fontSize: 14,
                          color: Color(0xFF43B883),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 30),
                  
                  // 内容区域
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 药品名称（仅在非用药模式下显示）
                          if (!isMedicationMode) ...[
                            const Text(
                              '药品名称',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF222244),
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: TextEditingController(text: tempName),
                              decoration: InputDecoration(
                                hintText: '请输入药品名称',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              ),
                              onChanged: (value) {
                                tempName = value;
                              },
                            ),
                            const SizedBox(height: 20),
                          ],
                          
                          // 药品数量（仅在非用药模式下显示）
                          if (!isMedicationMode) ...[
                            const Text(
                              '药品数量',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF222244),
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: TextEditingController(text: tempKeyValue),
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                hintText: '请输入药品数量',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              ),
                              onChanged: (value) {
                                tempKeyValue = value;
                              },
                            ),
                            const SizedBox(height: 20),
                          ],
                          
                          // 服用次数（始终显示）
                          Text(
                            isMedicationMode ? '每次服用剂量' : '每日服用次数',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF222244),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: List.generate(5, (index) {
                              final dose = index + 1;
                              return GestureDetector(
                                onTap: () {
                                  tempDose = dose;
                                  setBottomSheetState(() {});
                                },
                                child: Container(
                                  width: 50,
                                  height: 50,
                                  decoration: BoxDecoration(
                                    color: tempDose == dose ? const Color(0xFF43B883) : Colors.grey[200]!,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: tempDose == dose ? const Color(0xFF43B883) : Colors.grey[300]!,
                                      width: 2,
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      '$dose',
                                      style: TextStyle(
                                        color: tempDose == dose ? Colors.white : Colors.black87,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 18,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                          const SizedBox(height: 30),
                        ],
                      ),
                    ),
                  ),
                  
                  // 底部按钮
                  Container(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              side: const BorderSide(color: Color(0xFF43B883)),
                            ),
                            child: const Text(
                              '取消',
                              style: TextStyle(
                                color: Color(0xFF43B883),
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () async {
                              Navigator.pop(context);
                              // 根据模式决定传递的参数
                              if (isMedicationMode) {
                                // 用药模式：只修改剂量，保持原有名称和数量
                                await _submitDoseModification(tempDose, keyId);
                              } else {
                                // 放药模式：修改所有信息
                                await _submitAllModifications(keyId, tempName, tempKeyValue, tempDose);
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF43B883),
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              '确定',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // 提交所有修改（名称、数值、剂量）
  Future<void> _submitAllModifications(String keyId, String newName, String newKeyValue, int newDose) async {
    setState(() {
      isDoseModifying[keyId] = true;
    });

    // 显示加载动画
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return WillPopScope(
          onWillPop: () async => false,
          child: Center(
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF43B883)),
                  ),
                  SizedBox(height: 16),
                  Text(
                    '正在修改中...',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    try {
      final client = http.AliyunIoTClient();
      
      // 构建一次性发送的数据
      final Map<String, dynamic> items = {};
      
      // 添加数值修改
      if (newKeyValue.isNotEmpty) {
        items[keyId] = int.tryParse(newKeyValue) ?? 0;
      }
      
      // 添加名称修改
      if (newName.isNotEmpty) {
        items['name${keyId.substring(3)}'] = newName;
      }

      // 添加剂量修改
      final medicineIndex = int.parse(keyId.substring(3));
      items['k$medicineIndex'] = newDose;
      
      // 一次性发送所有数据
      final success = await client.setDevicePropertiesV2(items);

      // 关闭加载对话框
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      }

      if (success) {
        // 修改成功
        setState(() {
          currentDoses[keyId] = newDose;
          isDoseModifying[keyId] = false;
        });

        // 保存到本地数据库
        await _saveDoseToDatabase(newDose, keyId);
        
        // 重新计算药量
        await _calculator.recalculate();

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('修改成功！'),
            backgroundColor: Color(0xFF43B883),
          ),
        );
      } else {
        // 修改失败
        setState(() {
          isDoseModifying[keyId] = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('修改失败，请重试'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      // 关闭加载对话框
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      }

      setState(() {
        isDoseModifying[keyId] = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('发生错误: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // 保存剂量到本地数据库
  Future<void> _saveDoseToDatabase(int dose, String keyId) async {
    try {
      final dbHelper = DatabaseHelper();
      
      // 获取药品名称（从keyId映射）
      String medicineName = '';
      switch (keyId) {
        case 'k0':
          medicineName = '药品1';
          break;
        case 'k1':
          medicineName = '药品2';
          break;
        case 'k2':
          medicineName = '药品3';
          break;
        case 'k3':
          medicineName = '药品4';
          break;
        default:
          medicineName = '未知药品';
      }
      
      // 检查是否已存在该药品记录
      final existingMedicine = await dbHelper.getMedicineDoseByName(medicineName);
      
      if (existingMedicine != null) {
        // 更新现有记录
        await dbHelper.updateMedicineDose(medicineName, dose);
        print('更新剂量到数据库: $medicineName, 剂量: $dose');
      } else {
        // 创建新记录
        await dbHelper.insertMedicine({
          'name': medicineName,
          'dose': '1片', // 默认剂量
          'times': List.generate(dose, (index) => '${index + 1}').join(','),
          'person': '用户',
          'remark': '',
          'freq_days': '1',
          'auto_check': 1,
          'remind_type': 'daily',
          'start_date': DateTime.now().toIso8601String(),
          'end_date': DateTime.now().add(const Duration(days: 30)).toIso8601String(),
          'expire_date': DateTime.now().add(const Duration(days: 365)).toIso8601String(),
          'only_record': 0,
          'remain': '0',
          'created_at': DateTime.now().toIso8601String(),
        });
        print('创建新剂量记录: $medicineName, 剂量: $dose');
      }
    } catch (e) {
      print('保存剂量到数据库失败: $e');
    }
  }
}
