import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CustomWidgetConfigPage extends StatefulWidget {
  const CustomWidgetConfigPage({Key? key}) : super(key: key);

  @override
  State<CustomWidgetConfigPage> createState() => _CustomWidgetConfigPageState();
}

class _CustomWidgetConfigPageState extends State<CustomWidgetConfigPage> {
  // 可定制的模块列表
  final List<_ModuleItem> allModules = [
    _ModuleItem('药盒连接状态', 'status'),
    _ModuleItem('寻找药盒', 'findBox'),
    _ModuleItem('药盒可视化', 'visualization'),
    _ModuleItem('设备属性状态', 'iotStatus'),
  ];

  List<_ModuleItem> selectedModules = [];

  @override
  void initState() {
    super.initState();
    _loadConfig();
  }

  Future<void> _loadConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final List<String>? savedKeys = prefs.getStringList('custom_box_modules');
    if (savedKeys != null && savedKeys.isNotEmpty) {
      setState(() {
        selectedModules = savedKeys
            .map((key) => allModules.firstWhere((m) => m.key == key, orElse: () => allModules[0]))
            .where((m) => allModules.any((am) => am.key == m.key))
            .toList();
      });
    } else {
      setState(() {
        selectedModules = List.from(allModules);
      });
    }
  }

  Future<void> _saveConfig() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('custom_box_modules', selectedModules.map((m) => m.key).toList());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 1,
        title: const Text('定制小组件', style: TextStyle(color: Colors.black)),
        iconTheme: const IconThemeData(color: Colors.black),
        actions: [
          IconButton(
            icon: const Icon(Icons.save, color: Colors.black),
            onPressed: () async {
              await _saveConfig();
              if (mounted) Navigator.pop(context, true);
            },
          ),
        ],
      ),
      body: ReorderableListView(
        onReorder: (oldIndex, newIndex) {
          setState(() {
            if (newIndex > oldIndex) newIndex--;
            final item = selectedModules.removeAt(oldIndex);
            selectedModules.insert(newIndex, item);
          });
          _saveConfig();
        },
        children: [
          for (final module in allModules)
            CheckboxListTile(
              key: ValueKey(module.key),
              value: selectedModules.any((m) => m.key == module.key),
              title: Text(module.title),
              onChanged: (checked) {
                setState(() {
                  if (checked == true) {
                    if (!selectedModules.any((m) => m.key == module.key)) {
                      selectedModules.add(module);
                    }
                  } else {
                    selectedModules.removeWhere((m) => m.key == module.key);
                  }
                });
                _saveConfig();
              },
              secondary: const Icon(Icons.drag_handle),
            ),
        ],
      ),
    );
  }
}

class _ModuleItem {
  final String title;
  final String key;
  _ModuleItem(this.title, this.key);
} 