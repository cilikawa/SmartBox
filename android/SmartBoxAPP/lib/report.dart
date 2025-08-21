import 'package:flutter/material.dart';
import 'package:smartBoxAPP/database/database_helper.dart';


class HealthReportPage extends StatefulWidget {
  const HealthReportPage({super.key});

  @override
  State<HealthReportPage> createState() => _HealthReportPageState();
}

class _HealthReportPageState extends State<HealthReportPage> {
  List<Map<String, dynamic>> _todayMedicines = [];
  List<Map<String, dynamic>> _todayRecords = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTodayData();
  }

  Future<void> _loadTodayData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final dbHelper = DatabaseHelper();
      final today = DateTime.now();
      final todayStart = DateTime(today.year, today.month, today.day);
      final todayEnd = todayStart.add(const Duration(days: 1));

      // 获取今天应该服用的药品
      final allMedicines = await dbHelper.getMedicines();
      final todayWeekday = today.weekday - 1; // 0 for Monday, 6 for Sunday

      _todayMedicines = allMedicines.where((medicine) {
        // 检查是否设置了提醒且不是仅记录模式
        final hasReminder = medicine['times'] != null && 
                           (medicine['times'] as String).isNotEmpty &&
                           medicine['only_record'] != 1;
        
        if (!hasReminder) return false;
        
        // 检查今天是否在时间段内
        final startDateStr = medicine['start_date'] as String?;
        final endDateStr = medicine['end_date'] as String?;
        
        if (startDateStr != null && endDateStr != null) {
          try {
            final startDate = DateTime.parse(startDateStr);
            final endDate = DateTime.parse(endDateStr);
            final todayStart = DateTime(today.year, today.month, today.day);
            
            // 检查今天是否在时间段内
            if (todayStart.isBefore(startDate) || todayStart.isAfter(endDate)) {
              return false;
            }
          } catch (e) {
            // 如果日期解析失败，默认包含今天
          }
        }
        
        // 检查今天是否是服用日
        final String freqDaysStr = medicine['freq_days'] as String? ?? '1,1,1,1,1,1,1';
        final List<bool> freqDays = freqDaysStr.split(',').map((e) => e == '1').toList();
        
        return freqDays[todayWeekday];
      }).toList();

      // 获取今天的用药记录
      final allRecords = await dbHelper.getAllMedicineRecords();
      _todayRecords = allRecords.where((record) {
        final takenAt = DateTime.parse(record['taken_at']);
        return takenAt.isAfter(todayStart) && takenAt.isBefore(todayEnd);
      }).toList();

      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      print('加载今日数据失败: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }



  // 检查药品今天是否已完成所有服用
  bool _isMedicineCompleted(Map<String, dynamic> medicine) {
    final times = (medicine['times'] as String?)?.split(',') ?? [];
    final medicineId = medicine['id'];
    
    // 计算今天这个药品的服用记录数
    final todayRecordsForMedicine = _todayRecords.where((record) => 
      record['medicine_id'] == medicineId
    ).length;
    
    return todayRecordsForMedicine >= times.length;
  }

  // 获取下一个服用时间
  String? _getNextMedicationTime(Map<String, dynamic> medicine) {
    final times = (medicine['times'] as String?)?.split(',') ?? [];
    final now = DateTime.now();
    final currentTime = now.hour * 60 + now.minute;
    
    for (String timeStr in times) {
      try {
        final parts = timeStr.split(':');
        final hour = int.parse(parts[0]);
        final minute = int.parse(parts[1]);
        final medicationTime = hour * 60 + minute;
        
        if (medicationTime > currentTime) {
          return timeStr;
        }
      } catch (e) {
        continue;
      }
    }
    
    return null; // 今天没有更多服用时间
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black87),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('健康报告', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
        centerTitle: true,
      ),
      backgroundColor: Colors.grey[50],
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 日期标题
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.blue[400]!, Colors.blue[600]!],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '今日用药报告',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${DateTime.now().month}月${DateTime.now().day}日',
                          style: const TextStyle(
                            fontSize: 16,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  
                  // 总结卡片
                  _buildSummaryCard(),
                  const SizedBox(height: 24),
                  
                  // 未完成的药品列表
                  if (_getUncompletedMedicines().isNotEmpty) ...[
                    const Text(
                      '今天还有以下药没有服用',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ..._getUncompletedMedicines().map((medicine) => _buildMedicineCard(medicine)),
                  ],
                  
                  // 已完成的药品列表
                  if (_getCompletedMedicines().isNotEmpty) ...[
                    const SizedBox(height: 24),
                    const Text(
                      '今天已完成的药品',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ..._getCompletedMedicines().map((medicine) => _buildCompletedMedicineCard(medicine)),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _buildSummaryCard() {
    final completedMedicines = _getCompletedMedicines();
    final uncompletedMedicines = _getUncompletedMedicines();
    final allCompleted = uncompletedMedicines.isEmpty && _todayMedicines.isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: allCompleted ? Colors.green[50] : Colors.orange[50],
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: allCompleted ? Colors.green[200]! : Colors.orange[200]!,
          width: 1,
        ),
      ),
      child: Column(
        children: [
          Icon(
            allCompleted ? Icons.check_circle : Icons.schedule,
            size: 48,
            color: allCompleted ? Colors.green[600] : Colors.orange[600],
          ),
          const SizedBox(height: 12),
          Text(
            allCompleted 
                ? '很棒，今天的药都服用完了！'
                : '今天还有${uncompletedMedicines.length}种药没有服用',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: allCompleted ? Colors.green[700] : Colors.orange[700],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            '已完成 ${completedMedicines.length}/${_todayMedicines.length}',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMedicineCard(Map<String, dynamic> medicine) {
    final times = (medicine['times'] as String?)?.split(',') ?? [];
    final nextTime = _getNextMedicationTime(medicine);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // 药品图片
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: Colors.orange[50],
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.medication, size: 24, color: Colors.orange[400]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  medicine['name'] ?? '',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '服用时间：${times.join('、')}',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[600],
                  ),
                ),
                if (nextTime != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    '下次服用：$nextTime',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.orange[600],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Icon(
            Icons.schedule,
            color: Colors.orange[400],
            size: 20,
          ),
        ],
      ),
    );
  }

  Widget _buildCompletedMedicineCard(Map<String, dynamic> medicine) {
    final times = (medicine['times'] as String?)?.split(',') ?? [];

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // 药品图片
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: Colors.green[50],
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.medication, size: 24, color: Colors.green[400]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  medicine['name'] ?? '',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '已完成 ${times.length} 次服用',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.check_circle,
            color: Colors.green[400],
            size: 20,
          ),
        ],
      ),
    );
  }

  List<Map<String, dynamic>> _getCompletedMedicines() {
    return _todayMedicines.where((medicine) => _isMedicineCompleted(medicine)).toList();
  }

  List<Map<String, dynamic>> _getUncompletedMedicines() {
    return _todayMedicines.where((medicine) => !_isMedicineCompleted(medicine)).toList();
  }
} 