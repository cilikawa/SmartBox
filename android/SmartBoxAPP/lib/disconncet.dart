import 'package:flutter/material.dart';
import 'http.dart';

class DisconnectPage extends StatefulWidget {
  final String? deviceStatus;
  final List<Map<String, dynamic>>? idValueList;
  
  const DisconnectPage({
    super.key, 
    this.deviceStatus, 
    this.idValueList,
  });

  @override
  State<DisconnectPage> createState() => _DisconnectPageState();
}

class _DisconnectPageState extends State<DisconnectPage> {
  bool _isCalibrating = false;

  Future<void> _calibrateData() async {
    if (widget.deviceStatus != 'ONLINE' || widget.idValueList == null) {
      return;
    }

    setState(() {
      _isCalibrating = true;
    });

    try {
      final client = AliyunIoTClient();
      
      // 将idValueList转换为Map格式
      final Map<String, dynamic> items = {};
      for (var item in widget.idValueList!) {
        final key = item['Identifier'] as String;
        final value = item['Value'];
        // 尝试将值转换为整数
        if (value is int) {
          items[key] = value;
        } else if (value is String) {
          final intValue = int.tryParse(value);
          if (intValue != null) {
            items[key] = intValue;
          } else {
            items[key] = value;
          }
        } else {
          items[key] = value;
        }
      }

      final success = await client.setDevicePropertiesV2(items);
      
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('校准数据发送成功'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('校准数据发送失败'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('校准数据发送出错: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() {
        _isCalibrating = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF222244)),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          '连接失败',
          style: TextStyle(
            color: Color(0xFF222244),
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Expanded(
            child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 40),
            // 图标
            Center(
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                        color: widget.deviceStatus == 'ONLINE' 
                            ? Colors.green.withValues(alpha: 0.1)
                            : Colors.red.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                      child: Icon(
                        widget.deviceStatus == 'ONLINE' 
                            ? Icons.wifi 
                            : Icons.wifi_off,
                  size: 60,
                        color: widget.deviceStatus == 'ONLINE' 
                            ? Colors.green 
                            : Colors.red,
                ),
              ),
            ),
            const SizedBox(height: 40),
            // 标题
                  Text(
                    widget.deviceStatus == 'ONLINE' ? '设备已连接' : '连接失败',
                    style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Color(0xFF222244),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            // 内容
                  Text(
                    widget.deviceStatus == 'ONLINE' 
                        ? '设备连接正常，可以进行数据校准操作。'
                        : '请检查网络连接是否成功，或将设备放置在网络良好的地方。',
                    style: const TextStyle(
                fontSize: 16,
                color: Color(0xFF666666),
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 40),
            // 提示卡片
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF43B883).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                              child: Icon(
                                widget.deviceStatus == 'ONLINE' 
                                    ? Icons.settings 
                                    : Icons.lightbulb_outline,
                                color: const Color(0xFF43B883),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                            Text(
                              widget.deviceStatus == 'ONLINE' ? '设备操作' : '解决建议',
                              style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF222244),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                        if (widget.deviceStatus == 'ONLINE') ...[
                          _buildSuggestionItem('• 点击下方按钮校准设备数据'),
                          _buildSuggestionItem('• 校准将同步当前所有设备属性'),
                          _buildSuggestionItem('• 确保数据与设备状态一致'),
                        ] else ...[
                  _buildSuggestionItem('1. 检查设备电源是否正常'),
                  _buildSuggestionItem('2. 确认设备在WiFi覆盖范围内'),
                  _buildSuggestionItem('3. 重启设备并重新连接'),
                  _buildSuggestionItem('4. 检查网络设置是否正确'),
                ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // 底部校准按钮
          if (widget.deviceStatus == 'ONLINE')
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24.0),
              child: ElevatedButton(
                onPressed: _isCalibrating ? null : _calibrateData,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF43B883),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 2,
                ),
                child: _isCalibrating
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          ),
                          SizedBox(width: 12),
                          Text(
                            '校准中...',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                          ),
                        ],
                      )
                    : const Text(
                        '校准数据',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                      ),
              ),
            ),
          ],
      ),
    );
  }

  Widget _buildSuggestionItem(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 14,
                color: Color(0xFF666666),
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
