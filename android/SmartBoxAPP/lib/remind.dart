import 'package:flutter/material.dart';
import 'package:smartBoxAPP/database/database_helper.dart';
import 'remind_detail.dart';

class RemindPage extends StatefulWidget {
  const RemindPage({super.key});

  @override
  State<RemindPage> createState() => _RemindPageState();
}

class _RemindPageState extends State<RemindPage> {
  DateTime _currentMonth = DateTime.now();
  List<Map<String, dynamic>> _medicines = [];
  Map<String, List<Map<String, dynamic>>> _dailyMedicines = {};

  @override
  void initState() {
    super.initState();
    _loadMedicines();
  }

  Future<void> _loadMedicines() async {
    final dbHelper = DatabaseHelper();
    final medicines = await dbHelper.getMedicines();
    
    // 只获取有提醒的药品
    final remindMedicines = medicines.where((medicine) {
      final hasReminder = medicine['times'] != null && 
                         (medicine['times'] as String).isNotEmpty &&
                         medicine['only_record'] != 1;
      return hasReminder;
    }).toList();

    setState(() {
      _medicines = remindMedicines;
      _buildDailyMedicines();
    });
  }

  void _buildDailyMedicines() {
    _dailyMedicines.clear();
    
    final year = _currentMonth.year;
    final month = _currentMonth.month;
    final daysInMonth = DateTime(year, month + 1, 0).day;
    
    for (int day = 1; day <= daysInMonth; day++) {
      final date = DateTime(year, month, day);
      final dateKey = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      
      final dayMedicines = _medicines.where((medicine) {
        // 检查是否在时间段内
        final startDateStr = medicine['start_date'] as String?;
        final endDateStr = medicine['end_date'] as String?;
        
        if (startDateStr != null && endDateStr != null) {
          try {
            final startDate = DateTime.parse(startDateStr);
            final endDate = DateTime.parse(endDateStr);
            
            if (date.isBefore(startDate) || date.isAfter(endDate)) {
              return false;
            }
          } catch (e) {
            // 日期解析失败，默认包含
          }
        }
        
        // 检查是否是服用日
        final weekday = date.weekday - 1; // 0 for Monday, 6 for Sunday
        final String freqDaysStr = medicine['freq_days'] as String? ?? '1,1,1,1,1,1,1';
        final List<bool> freqDays = freqDaysStr.split(',').map((e) => e == '1').toList();
        
        return freqDays[weekday];
      }).toList();
      
      if (dayMedicines.isNotEmpty) {
        _dailyMedicines[dateKey] = dayMedicines;
      }
    }
  }

  void _changeMonth(int delta) {
    setState(() {
      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month + delta);
      _buildDailyMedicines();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black87),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('用药提醒', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // 月份导航
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => _changeMonth(-1),
                ),
                Text(
                  '${_currentMonth.year}年${_currentMonth.month}月',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => _changeMonth(1),
                ),
              ],
            ),
          ),
          
          // 星期标题
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: ['一', '二', '三', '四', '五', '六', '日']
                  .map((day) => Expanded(
                        child: Center(
                          child: Text(
                            day,
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey[600],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ))
                  .toList(),
            ),
          ),
          
          const SizedBox(height: 8),
          
          // 日历网格
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _buildCalendarGrid(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCalendarGrid() {
    final year = _currentMonth.year;
    final month = _currentMonth.month;
    final firstDay = DateTime(year, month, 1);
    final lastDay = DateTime(year, month + 1, 0);
    final daysInMonth = lastDay.day;
    
    // 计算第一天是星期几 (0 = Monday, 6 = Sunday)
    final firstWeekday = firstDay.weekday - 1;
    
    // 计算需要显示的总天数（包括前一个月的尾部和下一个月的开头）
    final totalCells = ((daysInMonth + firstWeekday + 6) ~/ 7) * 7;
    
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        childAspectRatio: 1.0,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
      ),
      itemCount: totalCells,
      itemBuilder: (context, index) {
        final dayNumber = index - firstWeekday + 1;
        
        if (dayNumber < 1 || dayNumber > daysInMonth) {
          // 空白单元格
          return Container();
        }
        
        final date = DateTime(year, month, dayNumber);
        final dateKey = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
        final hasMedicines = _dailyMedicines.containsKey(dateKey);
        final isToday = _isToday(date);
        
        return GestureDetector(
          onTap: hasMedicines ? () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => RemindDetailPage(
                  date: date,
                  medicines: _dailyMedicines[dateKey] ?? [],
                ),
              ),
            );
          } : null,
          child: Container(
            decoration: BoxDecoration(
              color: hasMedicines 
                  ? (isToday ? Colors.blue[600] : Colors.blue[100])
                  : (isToday ? Colors.grey[300] : Colors.transparent),
              borderRadius: BorderRadius.circular(8),
              border: isToday && !hasMedicines 
                  ? Border.all(color: Colors.grey[400]!, width: 1)
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  dayNumber.toString(),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: hasMedicines 
                        ? (isToday ? Colors.white : Colors.blue[700])
                        : (isToday ? Colors.black : Colors.black87),
                  ),
                ),
                if (hasMedicines) ...[
                  const SizedBox(height: 2),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: isToday ? Colors.white : Colors.blue[600],
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  bool _isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year && 
           date.month == now.month && 
           date.day == now.day;
  }
} 