import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter/rendering.dart';

import 'tools/deepseek_client.dart';
import 'tools/chat_history_store.dart';

/// 对话详情页面（单轮起始 + 多轮追问）
class InConversation extends StatefulWidget {
  const InConversation({super.key, required this.initialQuestion, this.initialMessages});

  final String initialQuestion;
  final List<Map<String, String>>? initialMessages; // 可选的历史消息

  @override
  State<InConversation> createState() => _InConversationState();
}

class _InConversationState extends State<InConversation> {
  final GlobalKey _captureKey = GlobalKey();
  final DeepseekClient _client = DeepseekClient();

  // 多轮消息（OpenAI 兼容）
  late List<Map<String, String>> _messages;
  String _streamingAnswer = '';
  bool _loading = false;
  List<String> _followUps = [];

  // 违规关键词（本地简单过滤）
  static const List<String> _bannedKeywords = [
    '色情', '性', '黄色', '成人', 'A片','同性恋','操','艹','淫秽','淫乱','淫荡',
    '反动', '颠覆', '推翻政权', '恐怖组织', '恐怖主义','共产党','中国共产党','共产党人','中共','中央',
    '政治', '时政黑', '煽动', '仇恨',
  ];

  @override
  void initState() {
    super.initState();
    _messages = List<Map<String, String>>.from(widget.initialMessages ?? const []);
    if (_messages.isEmpty) {
      _messages.add({'role': 'user', 'content': widget.initialQuestion});
    }
    _startStreaming();
  }

  bool _isSafe(String text) {
    final lower = text.toLowerCase();
    for (final k in _bannedKeywords) {
      if (lower.contains(k.toLowerCase())) return false;
    }
    return true;
  }

  Future<void> _startStreaming() async {
    final question = _messages.lastWhere((m) => m['role'] == 'user')['content'] ?? '';
    setState(() {
      _streamingAnswer = '';
      _followUps = [];
      _loading = true;
    });

    if (!_isSafe(question)) {
      setState(() {
        _streamingAnswer = '抱歉，您的问题我不理解，暂时还不能解答。';
        _loading = false;
      });
      _saveHistory();
      return;
    }

    try {
      await for (final piece in _client.streamChat(messages: _messages)) {
        if (!mounted) return;
        setState(() {
          _streamingAnswer += piece;
        });
      }
    } catch (_) {}

    setState(() {
      _loading = false;
    });

    // 把完整回答加入消息，便于多轮
    if (_streamingAnswer.isNotEmpty) {
      _messages.add({'role': 'assistant', 'content': _streamingAnswer});
    }

    // 后台请求相关提问
    unawaited(_genFollowUps(question, _streamingAnswer));

    // 保存历史
    await _saveHistory();
  }

  Future<void> _genFollowUps(String q, String a) async {
    try {
      final tips = await _client.generateFollowUps(question: q, answer: a);
      if (!mounted) return;
      setState(() => _followUps = tips);
    } catch (_) {}
  }

  Future<void> _onRegenerate() async {
    // 移除上一条 assistant 内容重新生成
    _messages.removeWhere((m) => m['role'] == 'assistant');
    await _startStreaming();
  }

  Future<void> _onCopy() async {
    final text = 'Q: ${widget.initialQuestion}\n\n${_streamingAnswer.isEmpty ? '' : 'A: $_streamingAnswer'}';
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已复制到剪贴板')));
  }

  Future<void> _onShare() async {
    try {
      final boundary = _captureKey.currentContext!.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final ByteData? byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final Uint8List pngBytes = byteData!.buffer.asUint8List();

      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (ctx) {
          return AlertDialog(
            backgroundColor: Colors.white,
            contentPadding: const EdgeInsets.all(8),
            content: SizedBox(
              width: MediaQuery.of(ctx).size.width * 0.8,
              child: Image.memory(pngBytes, fit: BoxFit.contain),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('取消'),
              ),
              // 兼容方案：暂不直接保存到相册，提示用户使用系统分享保存
              TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('请使用系统分享进行保存')));
                  }
                },
                child: const Text('保存'),
              ),
            ],
          );
        },
      );
    } catch (_) {}
  }

  Future<void> _onEditQuestion() async {
    final controller = TextEditingController(text: widget.initialQuestion);
    final newText = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('修改提问'),
        content: TextField(controller: controller, maxLines: 3),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          TextButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('确定')),
        ],
      ),
    );
    if (newText == null || newText.isEmpty) return;
    setState(() {
      _messages.add({'role': 'user', 'content': newText});
    });
    await _startStreaming();
  }

  Future<void> _saveHistory() async {
    final record = ConversationRecord(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      question: widget.initialQuestion,
      answer: _streamingAnswer,
      createdAt: DateTime.now(),
      followUps: _followUps,
      messages: _messages,
    );
    await ChatHistoryStore.addRecord(record);
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.initialQuestion;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Stack(
          children: [
            RepaintBoundary(
              key: _captureKey,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                children: [
                  // 1. 用户问题（大号加粗）
                  Text(
                    q,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.black87),
                  ),
                  const SizedBox(height: 20),
                  // 2. 回答图标
                  Row(
                    children: const [
                      Icon(Icons.smart_toy, color: Color(0xFF6366F1)),
                      SizedBox(width: 6),
                      Text('回答', style: TextStyle(color: Colors.black87)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // 3. AI 回答（流式 + Markdown）
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                    ),
                    padding: const EdgeInsets.all(14),
                    child: _loading && _streamingAnswer.isEmpty
                        ? Row(children: const [SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)), SizedBox(width: 10), Text('思考中…')])
                        : MarkdownBody(
                            data: _streamingAnswer.isEmpty ? '抱歉，您的问题我不理解，暂时还不能解答。' : _streamingAnswer,
                            selectable: true,
                          ),
                  ),
                  const SizedBox(height: 20),
                  // 4. 相关提问
                  Row(children: const [Icon(Icons.search, size: 18), SizedBox(width: 6), Text('相关提问', style: TextStyle(fontWeight: FontWeight.w600))]),
                  const SizedBox(height: 12),
                  if (_followUps.isEmpty)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), decoration: BoxDecoration(color: const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(20)), child: const Text('生成中…')),
                      ],
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _followUps
                          .map((e) => GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _messages.add({'role': 'user', 'content': e});
                                  });
                                  _startStreaming();
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                  decoration: BoxDecoration(color: const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(24)),
                                  child: Row(mainAxisSize: MainAxisSize.min, children: [Text(e), const Icon(Icons.chevron_right, size: 18)]),
                                ),
                              ))
                          .toList(),
                    ),
                  const SizedBox(height: 80),
                ],
              ),
            ),
            // 右下角功能按钮
            Positioned(
              right: 16,
              bottom: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _ActionButton(icon: Icons.ios_share, label: '分享', onTap: _onShare),
                  const SizedBox(height: 10),
                  _ActionButton(icon: Icons.edit, label: '修改提问', onTap: _onEditQuestion),
                  const SizedBox(height: 10),
                  _ActionButton(icon: Icons.copy_rounded, label: '复制', onTap: _onCopy),
                  const SizedBox(height: 10),
                  _ActionButton(icon: Icons.refresh, label: '重新回答', onTap: _onRegenerate),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(30),
      elevation: 2,
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [Icon(icon, size: 18, color: Colors.black87), const SizedBox(width: 6), Text(label)],
          ),
        ),
      ),
    );
  }
}


