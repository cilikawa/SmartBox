import 'package:flutter/material.dart';
import 'package:smartBoxAPP/database/database_helper.dart';


class DrugLogPage extends StatefulWidget {
  const DrugLogPage({super.key});

  @override
  State<DrugLogPage> createState() => _DrugLogPageState();
}

class _DrugLogPageState extends State<DrugLogPage> {
  List<Map<String, dynamic>> _medicines = [];
  Map<int, List<Map<String, dynamic>>> _medicineRecords = {};
  Map<int, bool> _expandedStates = {};

  @override
  void initState() {
    super.initState();
    _loadMedicinesAndRecords();

  }

  Future<void> _loadMedicinesAndRecords() async {
    final dbHelper = DatabaseHelper();
    final medicines = await dbHelper.getMedicines();
    final Map<int, List<Map<String, dynamic>>> records = {};
    
    for (var medicine in medicines) {
      final medicineRecords = await dbHelper.getMedicineRecords(medicine['id']);
      records[medicine['id']] = medicineRecords;
    }
    
    setState(() {
      _medicines = medicines;
      _medicineRecords = records;
      _expandedStates = {for (var medicine in medicines) medicine['id']: false};
    });
  }

  String _formatDateTime(String dateTimeStr) {
    try {
      final dateTime = DateTime.parse(dateTimeStr);
      return '${dateTime.month.toString().padLeft(2, '0')}-${dateTime.day.toString().padLeft(2, '0')} ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return dateTimeStr;
    }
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
        title: const Text('用药记录', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
        centerTitle: true,
      ),
      backgroundColor: Colors.grey[50],
      body: _medicines.isEmpty
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.medication_outlined, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text('暂无用药记录', style: TextStyle(fontSize: 16, color: Colors.grey)),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _medicines.length,
              itemBuilder: (context, index) {
                final medicine = _medicines[index];
                final medicineId = medicine['id'];
                final records = _medicineRecords[medicineId] ?? [];
                final isExpanded = _expandedStates[medicineId] ?? false;

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: Column(
                    children: [
                      ListTile(
                        leading: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.blue[50],
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.medication, color: Colors.blue),
                        ),
                        title: Text(
                          medicine['name'] ?? '未知药品',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text('共 ${records.length} 次服用记录'),
                        trailing: IconButton(
                          icon: Icon(
                            isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                            color: Colors.grey,
                          ),
                          onPressed: () {
                            setState(() {
                              _expandedStates[medicineId] = !isExpanded;
                            });
                          },
                        ),
                      ),
                      if (isExpanded) ...[
                        const Divider(height: 1),
                        if (records.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(16),
                            child: Text(
                              '暂无用药记录',
                              style: TextStyle(color: Colors.grey),
                            ),
                          )
                        else
                          ...records.map((record) => ListTile(
                                dense: true,
                                leading: const Icon(Icons.check_circle, color: Colors.green, size: 20),
                                title: Text(
                                  '服用 ${record['dose'] ?? medicine['dose']}',
                                  style: const TextStyle(fontSize: 14),
                                ),
                                trailing: Text(
                                  _formatDateTime(record['taken_at']),
                                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                                ),
                              )),
                        const SizedBox(height: 8),
                      ],
                    ],
                  ),
                );
              },
            ),
    );
  }
} 