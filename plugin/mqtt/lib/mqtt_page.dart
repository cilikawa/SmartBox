import 'package:flutter/material.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'mqtt_demo.dart';
import 'dart:convert';
import 'package:typed_data/typed_buffers.dart';

class MqttPage extends StatefulWidget {
  const MqttPage({super.key});

  @override
  _MqttPageState createState() => _MqttPageState();
}

class _MqttPageState extends State<MqttPage> {
  MqttClient? client;
  bool isConnected = false;
  final TextEditingController _messageController = TextEditingController();
  final List<String> _messages = [];
  final ScrollController _scrollController = ScrollController();

  Future<void> _connectToMqtt() async {
    try {
      client = await connect(
        onMessageReceived: (String message) {
          setState(() {
            _messages.add('收到消息: $message');
            // 自动滚动到底部
            _scrollController.animateTo(
              _scrollController.position.maxScrollExtent,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
            );
          });
        },
      );
      setState(() {
        isConnected = true;
        _messages.add('已连接到 MQTT 服务器');
      });
    } catch (e) {
      setState(() {
        _messages.add('连接失败: $e');
      });
    }
  }

  void _disconnect() {
    client?.disconnect();
    setState(() {
      isConnected = false;
      _messages.add('已断开连接');
    });
  }

  void _publishMessage() {
    if (client != null && _messageController.text.isNotEmpty) {
      final builder = MqttClientPayloadBuilder();
      final bytes = Utf8Encoder().convert(_messageController.text);
      final buffer = Uint8Buffer()..addAll(bytes);
      builder.addBuffer(buffer);
      client?.publishMessage(
        '/sys/a1eZzrUI8im/smart/thing/event/property/post',
        MqttQos.atLeastOnce,
        builder.payload!,
      );
      setState(() {
        _messages.add('发送: ${_messageController.text}');
        _messageController.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('MQTT 设备端'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ElevatedButton(
                  onPressed: isConnected ? null : _connectToMqtt,
                  child: const Text('连接'),
                ),
                ElevatedButton(
                  onPressed: isConnected ? _disconnect : null,
                  child: const Text('断开'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ListView.builder(
                  controller: _scrollController,
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(_messages[index]),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    decoration: const InputDecoration(
                      hintText: '输入消息',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: isConnected ? _publishMessage : null,
                  child: const Text('发送'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    client?.disconnect();
    super.dispose();
  }
} 