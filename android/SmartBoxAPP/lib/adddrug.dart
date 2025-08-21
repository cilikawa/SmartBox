import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:smartBoxAPP/database/database_helper.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'alert/alert_app.dart';
import 'alert/alert_box.dart';
import 'alert/alert_calendar.dart';
import 'http.dart' as http;

class AddDrugPage extends StatefulWidget {
  const AddDrugPage({super.key});

  @override
  State<AddDrugPage> createState() => _AddDrugPageState();
}

class _AddDrugPageState extends State<AddDrugPage> {
  // 药盒相关
  List<Map<String, dynamic>> availableMedicines = [];
  Map<String, dynamic>? selectedMedicine;
  bool isLoadingMedicines = false;
  
  // 时间相关
  String timeMode = '今天'; // '今天' 或 '定时'
  DateTime? startDate;
  DateTime? endDate;
  List<String> reminderTimes = ['08:30']; // 默认提醒时间
  
  // 提醒方式
  Set<String> selectedAlertTypes = {'应用'}; // 默认选择应用提醒
  
  final AppAlert _appAlert = AppAlert();
  final BoxAlert _boxAlert = BoxAlert();
  final CalendarAlert _calendarAlert = CalendarAlert();

  @override
  void initState() {
    super.initState();
    startDate = DateTime.now();
    endDate = DateTime.now();
    _loadMedicines();
    _initializeNotifications();
    tz.initializeTimeZones();
  }

  Future<void> _initializeNotifications() async {
    await _appAlert.initialize();
  }

  // 加载药盒中的药品
  Future<void> _loadMedicines() async {
    setState(() {
      isLoadingMedicines = true;
    });

    try {
      print('开始加载药盒中的药品...');
      final result = await _boxAlert.queryDeviceData();
      final List<dynamic> idValueList = result['idValueList'] ?? [];
      
      // 处理药品数据，找出name0-3的值
      final Map<String, String> medicineNames = {};
      final Map<String, String> medicineValues = {};
      
      for (var item in idValueList) {
        final String identifier = item['Identifier'];
        final String value = item['Value'].toString();
        
        if (identifier.startsWith('name') && value.isNotEmpty) {
          // 这是药品名称
          medicineNames[identifier] = value;
        } else if (identifier.startsWith('key') && value != '0') {
          // 这是药品数量，只显示有药的药盒
          medicineValues[identifier] = value;
        }
      }
      
      // 构建可用药品列表
      final List<Map<String, dynamic>> medicines = [];
      for (int i = 0; i < 4; i++) {
        final nameKey = 'name$i';
        final valueKey = 'key$i';
        
        if (medicineNames.containsKey(nameKey) && 
            medicineNames[nameKey]!.isNotEmpty &&
            medicineValues.containsKey(valueKey) &&
            medicineValues[valueKey] != '0') {
          medicines.add({
            'index': i,
            'name': medicineNames[nameKey]!,
            'value': medicineValues[valueKey]!,
            'boxName': '药盒${i + 1}',
          });
        }
      }
      
      setState(() {
        availableMedicines = medicines;
        isLoadingMedicines = false;
      });
      
      print('加载完成，找到 ${medicines.length} 种可用药品');
    } catch (e) {
      print('加载药品失败: $e');
      setState(() {
        isLoadingMedicines = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      onPopInvoked: (didPop) {
        if (!didPop) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios, color: Colors.black87),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: const Text(
            '添加药品提醒', 
            style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)
          ),
          centerTitle: true,
        ),
        backgroundColor: Colors.white,
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 步骤1：选择药盒
              _buildStepTitle('1', '选择药品'),
              const SizedBox(height: 12),
              _buildMedicineSelector(),
              const SizedBox(height: 30),
              
              // 步骤2：选择时间
              _buildStepTitle('2', '选择提醒时间'),
              const SizedBox(height: 12),
              _buildTimeSelector(),
              const SizedBox(height: 30),
              
              // 步骤3：选择提醒方式
              _buildStepTitle('3', '选择提醒方式'),
              const SizedBox(height: 12),
              _buildAlertTypeSelector(),
              
              const Spacer(),
              
              // 确定按钮
              _buildConfirmButton(),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  // 步骤标题
  Widget _buildStepTitle(String stepNumber, String title) {
    return Row(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: const BoxDecoration(
            color: Colors.blue,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              stepNumber,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
      ],
    );
  }

  // 药品选择器
  Widget _buildMedicineSelector() {
    return GestureDetector(
      onTap: _showMedicineBottomSheet,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.blue.shade200),
          borderRadius: BorderRadius.circular(12),
          color: Colors.blue.shade50,
        ),
        child: Row(
          children: [
            Icon(Icons.medical_services, color: Colors.blue.shade600, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    selectedMedicine != null 
                        ? selectedMedicine!['boxName'] 
                        : '请选择药盒',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: selectedMedicine != null ? Colors.black87 : Colors.grey.shade600,
                    ),
                  ),
                  if (selectedMedicine != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      '${selectedMedicine!['name']} (余量: ${selectedMedicine!['value']})',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios, color: Colors.blue.shade400, size: 16),
          ],
        ),
      ),
    );
  }

  // 时间选择器
  Widget _buildTimeSelector() {
    return Column(
      children: [
        // 今天/定时选择
        Row(
          children: [
            Expanded(
              child: _buildTimeOptionButton('今天', timeMode == '今天'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildTimeOptionButton('定时', timeMode == '定时'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        
        // 时间显示
        GestureDetector(
          onTap: _showTimeBottomSheet,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.blue.shade200),
              borderRadius: BorderRadius.circular(12),
              color: Colors.blue.shade50,
            ),
            child: Row(
              children: [
                Icon(Icons.schedule, color: Colors.blue.shade600, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _getTimeDisplayText(),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: Colors.black87,
                        ),
                      ),
                      Text(
                        '提醒时间: ${reminderTimes.join(', ')}',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.arrow_forward_ios, color: Colors.blue.shade400, size: 16),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // 时间选项按钮
  Widget _buildTimeOptionButton(String text, bool isSelected) {
    return GestureDetector(
      onTap: () {
        setState(() {
          timeMode = text;
          if (text == '今天') {
            startDate = DateTime.now();
            endDate = DateTime.now();
          }
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? Colors.blue : Colors.blue.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? Colors.blue : Colors.blue.shade200,
          ),
        ),
        child: Center(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: isSelected ? Colors.white : Colors.blue.shade700,
            ),
          ),
        ),
      ),
    );
  }

  // 提醒方式选择器
  Widget _buildAlertTypeSelector() {
    return GestureDetector(
      onTap: _showAlertTypeBottomSheet,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.blue.shade200),
          borderRadius: BorderRadius.circular(12),
          color: Colors.blue.shade50,
        ),
        child: Row(
          children: [
            Icon(Icons.notifications, color: Colors.blue.shade600, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '提醒方式',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    selectedAlertTypes.isEmpty ? '请选择提醒方式' : selectedAlertTypes.join(', '),
                    style: TextStyle(
                      fontSize: 14,
                      color: selectedAlertTypes.isEmpty ? Colors.grey.shade600 : Colors.grey.shade700,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios, color: Colors.blue.shade400, size: 16),
          ],
        ),
      ),
    );
  }

  // 确定按钮
  Widget _buildConfirmButton() {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.blue,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        onPressed: _canConfirm() ? _confirm : null,
        child: const Text(
          '确定添加',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  // 判断是否可以确认
  bool _canConfirm() {
    return selectedMedicine != null && selectedAlertTypes.isNotEmpty;
  }

  // 获取时间显示文本
  String _getTimeDisplayText() {
    if (timeMode == '今天') {
      return '今天';
    } else {
      if (startDate != null && endDate != null) {
        return '${_formatDate(startDate!)} 至 ${_formatDate(endDate!)}';
      } else {
        return '请选择时间范围';
      }
    }
  }

  // 格式化日期
  String _formatDate(DateTime date) {
    return '${date.month}月${date.day}日';
  }

  // 显示药品选择底部弹窗
  void _showMedicineBottomSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.6,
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
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              
              // 标题和刷新按钮
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      '选择药盒',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    IconButton(
                      onPressed: _loadMedicines,
                      icon: const Icon(Icons.refresh, color: Colors.blue),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              
              // 药品列表
              Expanded(
                child: isLoadingMedicines
                    ? const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircularProgressIndicator(),
                            SizedBox(height: 16),
                            Text('正在加载药品...'),
                          ],
                        ),
                      )
                    : availableMedicines.isEmpty
                        ? const Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.warning, size: 48, color: Colors.orange),
                                SizedBox(height: 16),
                                Text('暂无可用药品'),
                                SizedBox(height: 8),
                                Text('请检查药盒是否有药品或点击刷新重试', style: TextStyle(color: Colors.grey)),
                              ],
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            itemCount: availableMedicines.length,
                            itemBuilder: (context, index) {
                              final medicine = availableMedicines[index];
                              final isSelected = selectedMedicine != null && 
                                  selectedMedicine!['index'] == medicine['index'];
                              
                              return GestureDetector(
                                onTap: () {
                                  setState(() {
                                    selectedMedicine = medicine;
                                  });
                                  Navigator.pop(context);
                                },
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: isSelected ? Colors.blue.shade50 : Colors.grey.shade50,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isSelected ? Colors.blue : Colors.grey.shade300,
                                      width: isSelected ? 2 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 50,
                                        height: 50,
                                        decoration: BoxDecoration(
                                          color: isSelected ? Colors.blue : Colors.grey.shade400,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Center(
                                          child: Text(
                                            '${medicine['index'] + 1}',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 18,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              medicine['boxName'],
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.black87,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              medicine['name'],
                                              style: const TextStyle(
                                                fontSize: 14,
                                                color: Colors.black54,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              '余量: ${medicine['value']}',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey.shade600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (isSelected)
                                        const Icon(Icons.check_circle, color: Colors.blue, size: 24),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
              ),
              
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  // 显示时间选择底部弹窗
  void _showTimeBottomSheet() {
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
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 20),
                  
                  // 标题
                  const Text(
                    '设置提醒时间',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 30),
                  
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (timeMode == '定时') ...[
                            // 日期范围选择
                            const Text(
                              '选择日期范围：',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                            ),
                            const SizedBox(height: 16),
                            _buildDateRangeSelector(setBottomSheetState),
                            const SizedBox(height: 30),
                          ],
                          
                          // 提醒时间设置
                          const Text(
                            '设置提醒时间：',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                          ),
                          const SizedBox(height: 16),
                          _buildReminderTimesEditor(setBottomSheetState),
                        ],
                      ),
                    ),
                  ),
                  
                  // 底部按钮
                  Padding(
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
                              side: const BorderSide(color: Colors.blue),
                            ),
                            child: const Text(
                              '取消',
                              style: TextStyle(
                                color: Colors.blue,
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              setState(() {});
                              Navigator.pop(context);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue,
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

  // 日期范围选择器
  Widget _buildDateRangeSelector(StateSetter setBottomSheetState) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.shade200),
      ),
      child: Column(
        children: [
          GestureDetector(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: startDate ?? DateTime.now(),
                firstDate: DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 60)),
                locale: const Locale('zh'),
              );
              if (picked != null) {
                setBottomSheetState(() {
                  startDate = picked;
                  if (endDate == null || endDate!.isBefore(picked)) {
                    endDate = picked;
                  }
                });
              }
            },
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue.shade300),
              ),
              child: Row(
                children: [
                  const Icon(Icons.calendar_today, color: Colors.blue, size: 20),
                  const SizedBox(width: 8),
                  const Text('开始日期：', style: TextStyle(fontWeight: FontWeight.w500)),
                  Text(
                    startDate != null ? _formatDate(startDate!) : '选择日期',
                    style: const TextStyle(color: Colors.blue),
                  ),
                  const Spacer(),
                  const Icon(Icons.arrow_drop_down, color: Colors.blue),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: endDate ?? startDate ?? DateTime.now(),
                firstDate: startDate ?? DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 60)),
                locale: const Locale('zh'),
              );
              if (picked != null) {
                setBottomSheetState(() {
                  endDate = picked;
                });
              }
            },
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue.shade300),
              ),
              child: Row(
                children: [
                  const Icon(Icons.calendar_today, color: Colors.blue, size: 20),
                  const SizedBox(width: 8),
                  const Text('结束日期：', style: TextStyle(fontWeight: FontWeight.w500)),
                  Text(
                    endDate != null ? _formatDate(endDate!) : '选择日期',
                    style: const TextStyle(color: Colors.blue),
                  ),
                  const Spacer(),
                  const Icon(Icons.arrow_drop_down, color: Colors.blue),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 提醒时间编辑器
  Widget _buildReminderTimesEditor(StateSetter setBottomSheetState) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('每日提醒时间', style: TextStyle(fontWeight: FontWeight.w500)),
              TextButton.icon(
                onPressed: () {
                  setBottomSheetState(() {
                    reminderTimes.add('08:30');
                  });
                },
                icon: const Icon(Icons.add, size: 18),
                label: const Text('添加'),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.blue,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...reminderTimes.asMap().entries.map((entry) {
            final index = entry.key;
            final time = entry.value;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue.shade300),
              ),
              child: Row(
                children: [
                  const Icon(Icons.access_time, color: Colors.blue, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GestureDetector(
                      onTap: () async {
                        final timeParts = time.split(':');
                        final initialTime = TimeOfDay(
                          hour: int.parse(timeParts[0]),
                          minute: int.parse(timeParts[1]),
                        );
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: initialTime,
                        );
                        if (picked != null) {
                          setBottomSheetState(() {
                            reminderTimes[index] = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
                          });
                        }
                      },
                      child: Text(
                        time,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: Colors.blue,
                        ),
                      ),
                    ),
                  ),
                  if (reminderTimes.length > 1)
                    IconButton(
                      onPressed: () {
                        setBottomSheetState(() {
                          reminderTimes.removeAt(index);
                        });
                      },
                      icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                ],
              ),
            );
          }).toList(),
        ],
      ),
    );
  }

  // 显示提醒方式选择底部弹窗
  void _showAlertTypeBottomSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setBottomSheetState) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.5,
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
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 20),
                  
                  // 标题
                  const Text(
                    '选择提醒方式',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 30),
                  
                  // 提醒方式列表
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        children: [
                          _buildAlertTypeItem('日历', Icons.calendar_today, '添加到系统日历', setBottomSheetState),
                          const SizedBox(height: 16),
                          _buildAlertTypeItem('应用', Icons.notifications, '应用内推送通知', setBottomSheetState),
                          const SizedBox(height: 16),
                          _buildAlertTypeItem('药盒', Icons.medical_services, '药盒声光提醒', setBottomSheetState),
                        ],
                      ),
                    ),
                  ),
                  
                  // 底部按钮
                  Padding(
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
                              side: const BorderSide(color: Colors.blue),
                            ),
                            child: const Text(
                              '取消',
                              style: TextStyle(
                                color: Colors.blue,
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              setState(() {});
                              Navigator.pop(context);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue,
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

  // 提醒方式选项
  Widget _buildAlertTypeItem(String type, IconData icon, String description, StateSetter setBottomSheetState) {
    final isSelected = selectedAlertTypes.contains(type);
    
    return GestureDetector(
      onTap: () {
        setBottomSheetState(() {
          if (isSelected) {
            selectedAlertTypes.remove(type);
          } else {
            selectedAlertTypes.add(type);
          }
        });
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? Colors.blue.shade50 : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? Colors.blue : Colors.grey.shade300,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: isSelected ? Colors.blue : Colors.grey.shade400,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                icon,
                color: Colors.white,
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    type,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              const Icon(Icons.check_circle, color: Colors.blue, size: 24),
          ],
        ),
      ),
    );
  }

  // 确认添加
  Future<void> _confirm() async {
    if (!_canConfirm()) return;

    // 显示加载状态
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      // 生成提醒日期列表
      final List<DateTime> reminderDates = _generateReminderDates();
      
      if (reminderDates.isEmpty) {
        throw Exception('没有有效的提醒日期');
      }

      // 保存到数据库
      final dbHelper = DatabaseHelper();
      final medicine = {
        'name': selectedMedicine!['name'],
        'person': '本人',
        'dose': '1片', // 默认剂量
        'times': reminderTimes.join(','),
        'remark': '',
        'freq_days': '1,1,1,1,1,1,1', // 每天
        'remind_type': selectedAlertTypes.join(','),
        'start_date': _formatDateForDB(timeMode == '今天' ? DateTime.now() : startDate!),
        'end_date': _formatDateForDB(timeMode == '今天' ? DateTime.now() : endDate!),
        'remain': selectedMedicine!['value'],
        'created_at': DateTime.now().toIso8601String(),
        'auto_check': 0,
        'only_record': 0,
      };
      
      final medicineId = await dbHelper.insertMedicine(medicine);
      
      // 设置提醒
      await _scheduleReminders(medicineId, reminderDates);
      
      if (!mounted) return;
      Navigator.pop(context); // 关闭加载对话框
      Navigator.pop(context, medicine); // 返回结果
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('药品提醒添加成功，提醒方式：${selectedAlertTypes.join('、')}'),
          duration: const Duration(seconds: 3),
        ),
      );
      
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context); // 关闭加载对话框
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('添加失败: $e'),
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  // 生成提醒日期列表
  List<DateTime> _generateReminderDates() {
    final List<DateTime> dates = [];
    final now = DateTime.now();
    
    if (timeMode == '今天') {
      // 今天的提醒
      for (String time in reminderTimes) {
        final parts = time.split(':');
        final hour = int.parse(parts[0]);
        final minute = int.parse(parts[1]);
        final reminderTime = DateTime(now.year, now.month, now.day, hour, minute);
        if (reminderTime.isAfter(now)) {
          dates.add(reminderTime);
        }
      }
    } else {
      // 定时范围内的提醒
      if (startDate != null && endDate != null) {
        DateTime currentDate = startDate!;
        while (currentDate.isBefore(endDate!) || currentDate.isAtSameMomentAs(endDate!)) {
          for (String time in reminderTimes) {
            final parts = time.split(':');
            final hour = int.parse(parts[0]);
            final minute = int.parse(parts[1]);
            final reminderTime = DateTime(
              currentDate.year,
              currentDate.month,
              currentDate.day,
              hour,
              minute,
            );
            if (reminderTime.isAfter(now)) {
              dates.add(reminderTime);
            }
          }
          currentDate = currentDate.add(const Duration(days: 1));
        }
      }
    }
    
    return dates;
  }

  // 安排提醒
  Future<void> _scheduleReminders(int medicineId, List<DateTime> dates) async {
    List<String> errors = [];
    List<Future> tasks = [];
    
    for (String type in selectedAlertTypes) {
      switch (type) {
        case '日历':
          tasks.add(_calendarAlert.scheduleReminders(
            dates: dates,
            title: '服药提醒：${selectedMedicine!['name']}',
            description: '请按时服用药品',
            advanceMinutes: 0,
          ).catchError((e) => errors.add('日历提醒失败')));
          break;
        case '应用':
          tasks.add(_appAlert.scheduleReminders(
            dates: dates,
            medicineId: medicineId,
            title: '服药提醒',
            message: '该服用${selectedMedicine!['name']}了',
            advanceMinutes: 0,
          ).catchError((e) => errors.add('应用提醒失败')));
          break;
        case '药盒':
          tasks.add(_boxAlert.scheduleReminders(
            dates: dates,
            advanceMinutes: 0,
            nonBlocking: true,
          ).catchError((e) => errors.add('药盒提醒失败')));
          break;
      }
    }
    
    await Future.wait(tasks);
    
    if (errors.length == selectedAlertTypes.length) {
      throw Exception(errors.join('，'));
    }
  }

  // 格式化日期用于数据库
  String _formatDateForDB(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }
}

