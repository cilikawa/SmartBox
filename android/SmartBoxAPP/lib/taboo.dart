import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class TabooPage extends StatefulWidget {
  const TabooPage({super.key});

  @override
  State<TabooPage> createState() => _TabooPageState();
}

class _TabooPageState extends State<TabooPage> {
  final TextEditingController _searchController = TextEditingController();
  List<TabooItem> _allTaboos = [];
  List<TabooItem> _filteredTaboos = [];

  @override
  void initState() {
    super.initState();
    _loadTabooData();
    _searchController.addListener(() {
      setState(() {}); // 更新清除按钮显示状态
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadTabooData() async {
    try {
      String content = await rootBundle.loadString('assets/data/pp.txt');
      List<String> lines = content.split('\n');
      
      List<TabooItem> taboos = [];
      for (String line in lines) {
        if (line.trim().isNotEmpty) {
          TabooItem? item = _parseTabooLine(line);
          if (item != null) {
            taboos.add(item);
          }
        }
      }
      
      setState(() {
        _allTaboos = taboos;
        _filteredTaboos = taboos;
      });
    } catch (e) {
      print('加载配伍禁忌数据失败: $e');
    }
  }

  TabooItem? _parseTabooLine(String line) {
    try {
      // 解析格式：序号. 药品A-药品B，原因：详细说明
      RegExp regex = RegExp(r'^\d+\.\s*(.+?)-(.+?)，原因：(.+)$');
      Match? match = regex.firstMatch(line.trim());
      
      if (match != null) {
        String drugA = match.group(1)?.trim() ?? '';
        String drugB = match.group(2)?.trim() ?? '';
        String reason = match.group(3)?.trim() ?? '';
        
        return TabooItem(
          drugA: drugA,
          drugB: drugB,
          reason: reason,
        );
      }
    } catch (e) {
      print('解析行失败: $line - $e');
    }
    return null;
  }

  void _filterTaboos(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredTaboos = _allTaboos;
      } else {
        _filteredTaboos = _allTaboos.where((taboo) {
          return taboo.drugA.contains(query) || 
                 taboo.drugB.contains(query) ||
                 taboo.reason.contains(query);
        }).toList();
      }
    });
  }

  void _clearSearch() {
    _searchController.clear();
    _filterTaboos('');
  }

  void _showTabooDetail(TabooItem taboo) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          '${taboo.drugA} - ${taboo.drugB}',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '配伍禁忌原因：',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.red,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                taboo.reason,
                style: const TextStyle(fontSize: 16, height: 1.5),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          '药品搭配',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.black,
            fontSize: 18,
          ),
        ),
        backgroundColor: Colors.white,
        centerTitle: true,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Column(
        children: [
          // 搜索框
          Container(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              onChanged: _filterTaboos,
              decoration: InputDecoration(
                hintText: '搜索药品名称或禁忌原因...',
                hintStyle: TextStyle(color: Colors.grey[500]),
                prefixIcon: Icon(Icons.search, color: Colors.grey[500]),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, color: Colors.grey),
                        onPressed: _clearSearch,
                      )
                    : null,
                filled: true,
                fillColor: Colors.grey[100],
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(25),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
              ),
            ),
          ),
          
          // 配伍禁忌标题
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            alignment: Alignment.centerLeft,
            child: const Text(
              '配伍禁忌',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
          ),
          
          // 卡片列表
          Expanded(
            child: _filteredTaboos.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.search_off,
                          size: 64,
                          color: Colors.grey[400],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _searchController.text.isNotEmpty
                              ? '未找到相关配伍禁忌'
                              : '正在加载配伍禁忌数据...',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 1.2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                    ),
                    itemCount: _filteredTaboos.length,
                    itemBuilder: (context, index) {
                      return _buildTabooCard(_filteredTaboos[index]);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabooCard(TabooItem taboo) {
    return GestureDetector(
      onTap: () => _showTabooDetail(taboo),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.red.withOpacity(0.2)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 药品搭配
              Text(
                '${taboo.drugA} - ${taboo.drugB}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.red,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              
              // 原因标签
              const Text(
                '原因：',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 4),
              
              // 原因内容
              Expanded(
                child: Text(
                  taboo.reason,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[700],
                    height: 1.3,
                  ),
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              
              // 查看更多提示
              Container(
                margin: const EdgeInsets.only(top: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      '点击查看详情',
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.blue[600],
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios,
                      size: 10,
                      color: Colors.blue[600],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TabooItem {
  final String drugA;
  final String drugB;
  final String reason;

  TabooItem({
    required this.drugA,
    required this.drugB,
    required this.reason,
  });
} 