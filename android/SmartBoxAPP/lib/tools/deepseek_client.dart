import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import '../config/api_config.dart';

/// DeepSeek Chat 客户端，支持 OpenAI 兼容的多轮对话与流式增量输出
/// 现在使用腾讯云的DeepSeek服务以获得更好的访问速度
class DeepseekClient {
  DeepseekClient({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;

  /// 获取腾讯云DeepSeek API Key
  /// 根据腾讯云知识引擎原子能力文档，OpenAI兼容接口使用专用的API Key
  String _getTencentApiKey() {
    // 参考：https://cloud.tencent.com/document/product/1772/115963
    return ApiConfig.tencentDeepSeekApiKey;
  }

  /// 发送流式聊天请求
  /// [messages] 需包含历史轮次，形如：[{role:'user', content:'...'}, {role:'assistant', content:'...'}, ...]
  /// 返回一个 Stream<String>，每次发出追加的内容片段
  Stream<String> streamChat({required List<Map<String, String>> messages, double temperature = 0.7}) async* {
    final requestBody = {
      'model': ApiConfig.deepseekModel,
      'messages': [
        {
          'role': 'system',
          'content': '你是一个专业的医药AI助手。请遵循以下规则：\n1. 回答限制在600字以内\n2. 不回答色情、反动、政治相关问题\n3. 如遇到敏感内容，请回复"抱歉，我不能回答这类问题"\n4. 专注于医药健康相关的专业建议'
        },
        ...messages
      ],
      'temperature': temperature,
      'stream': true,
      'max_tokens': 1000, // 限制最大字数
    };

    try {
      final response = await _dio.post(
        ApiConfig.deepseekApiUrl,
        data: jsonEncode(requestBody),
        options: Options(
          headers: {
            'Authorization': 'Bearer ${_getTencentApiKey()}',
            'Content-Type': 'application/json',
          },
          responseType: ResponseType.stream,
        ),
      );
      
      if (response.statusCode != 200) {
        throw Exception('API请求失败: ${response.statusCode} ${response.statusMessage}');
      }

    final stream = response.data.stream as Stream<List<int>>;
    // DeepSeek 采用 SSE：以 "data: {json}" 为一条增量，末尾会发送 data: [DONE]
    final controller = StreamController<String>();

    // 将字节流拆成按行处理
    String buffer = '';
    stream.listen((chunk) {
      buffer += utf8.decode(chunk, allowMalformed: true);
      // SSE 行以 \n 分割
      final lines = buffer.split('\n');
      // 保留最后一行（可能不完整）
      buffer = lines.removeLast();
      for (final raw in lines) {
        final line = raw.trim();
        if (line.isEmpty) continue;
        if (!line.startsWith('data:')) continue;
        final data = line.substring(5).trim();
        if (data == '[DONE]') {
          controller.close();
          break;
        }
        try {
          final jsonMap = json.decode(data) as Map<String, dynamic>;
          final choices = jsonMap['choices'] as List?;
          if (choices != null && choices.isNotEmpty) {
            final delta = choices.first['delta'] ?? choices.first['message'];
            if (delta is Map && delta['content'] != null) {
              controller.add(delta['content'] as String);
            }
          }
        } catch (_) {
          // 忽略解析失败的数据片段
        }
      }
    }, onError: (e) {
      controller.addError(e);
      controller.close();
    }, onDone: () {
      if (!controller.isClosed) controller.close();
    });

      yield* controller.stream;
    } catch (e) {
      throw Exception('DeepSeek API调用失败: $e');
    }
  }

  /// 生成相关提问（1-4 条，<=15字），返回精简字符串列表
  Future<List<String>> generateFollowUps({required String question, required String answer}) async {
    final messages = <Map<String, String>>[
      {
        'role': 'system',
        'content': '你是一个简洁的问答建议生成器。基于用户问题与回答，返回1-4个中文追问建议，每条不超过15字，只返回项目符号列表或用\n分行，不要编号与解释。',
      },
      {
        'role': 'user',
        'content': '问题：$question\n回答：$answer',
      }
    ];

    final requestBody = {
      'model': ApiConfig.deepseekModel,
      'messages': messages,
      'temperature': 0.3,
      'stream': false,
    };

    try {
      final resp = await _dio.post(
        ApiConfig.deepseekApiUrl,
        data: jsonEncode(requestBody),
        options: Options(
          headers: {
            'Authorization': 'Bearer ${_getTencentApiKey()}',
            'Content-Type': 'application/json',
          },
        ),
      );
      
      if (resp.statusCode != 200) {
        throw Exception('API请求失败: ${resp.statusCode} ${resp.statusMessage}');
      }

    final data = resp.data is String ? json.decode(resp.data) : resp.data;
    final content = (data['choices']?[0]?['message']?['content'] ?? '').toString();
    final lines = content
        .split(RegExp(r'\r?\n'))
        .map((e) => e.replaceAll(RegExp(r'^[-•\d\.)\s]+'), '').trim())
        .where((e) => e.isNotEmpty)
        .take(4)
        .map((e) => e.length > 15 ? e.substring(0, 15) : e)
        .toList();
      return lines;
    } catch (e) {
      throw Exception('生成相关提问失败: $e');
    }
  }
}


