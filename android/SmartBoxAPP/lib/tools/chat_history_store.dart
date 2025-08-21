import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// 单轮对话页面的保存结构
class ConversationRecord {
  ConversationRecord({
    required this.id,
    required this.question,
    required this.answer,
    required this.createdAt,
    required this.followUps,
    required this.messages,
  });

  final String id; // UUID 或时间戳字符串
  final String question;
  final String answer;
  final DateTime createdAt;
  final List<String> followUps;
  final List<Map<String, String>> messages; // 包含完整多轮消息

  Map<String, dynamic> toJson() => {
        'id': id,
        'question': question,
        'answer': answer,
        'createdAt': createdAt.toIso8601String(),
        'followUps': followUps,
        'messages': messages,
      };

  static ConversationRecord fromJson(Map<String, dynamic> json) => ConversationRecord(
        id: json['id'] as String,
        question: json['question'] as String? ?? '',
        answer: json['answer'] as String? ?? '',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
        followUps: (json['followUps'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        messages: (json['messages'] as List?)?.map<Map<String, String>>((e) => (e as Map).map((k, v) => MapEntry(k.toString(), v.toString()))).toList() ?? const [],
      );
}

class ChatHistoryStore {
  static const _key = 'conversation_records_v1';

  /// 追加保存一条记录
  static Future<void> addRecord(ConversationRecord record) async {
    final prefs = await SharedPreferences.getInstance();
    final listStr = prefs.getStringList(_key) ?? <String>[];
    final newList = [jsonEncode(record.toJson()), ...listStr];
    await prefs.setStringList(_key, newList.take(100).toList()); // 最多保存100条
  }

  /// 新增或更新（若 id 已存在，则覆盖到列表首位）
  static Future<void> upsertRecord(ConversationRecord record) async {
    final prefs = await SharedPreferences.getInstance();
    final listStr = prefs.getStringList(_key) ?? <String>[];
    final List<Map<String, dynamic>> parsed = listStr.map((e) => json.decode(e) as Map<String, dynamic>).toList();
    final idx = parsed.indexWhere((e) => e['id'] == record.id);
    if (idx >= 0) {
      parsed.removeAt(idx);
    }
    parsed.insert(0, record.toJson());
    final newList = parsed.map((e) => jsonEncode(e)).take(100).toList();
    await prefs.setStringList(_key, newList);
  }

  /// 获取所有记录
  static Future<List<ConversationRecord>> getAll() async {
    final prefs = await SharedPreferences.getInstance();
    final listStr = prefs.getStringList(_key) ?? <String>[];
    return listStr
        .map((e) => ConversationRecord.fromJson(json.decode(e) as Map<String, dynamic>))
        .toList();
  }

  static Future<ConversationRecord?> getById(String id) async {
    final all = await getAll();
    try {
      return all.firstWhere((e) => e.id == id);
    } catch (_) {
      return null;
    }
  }

  /// 根据 ID 删除记录
  static Future<void> deleteById(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final listStr = prefs.getStringList(_key) ?? <String>[];
    final filtered = listStr.where((e) {
      try {
        final json = jsonDecode(e) as Map<String, dynamic>;
        return json['id'] != id;
      } catch (_) {
        return true; // 保留解析失败的项
      }
    }).toList();
    await prefs.setStringList(_key, filtered);
  }

  /// 清空
  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}


