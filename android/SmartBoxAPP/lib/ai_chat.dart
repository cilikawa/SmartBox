import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:math';
import 'package:permission_handler/permission_handler.dart';
import 'package:asr_plugin/asr_plugin.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'config/api_config.dart';
import 'tools/chat_history_store.dart';
import 'tools/deepseek_client.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:share_plus/share_plus.dart';

class AIChatPage extends StatefulWidget {
  const AIChatPage({Key? key}) : super(key: key);

  @override
  State<AIChatPage> createState() => _AIChatPageState();
}

class _AIChatPageState extends State<AIChatPage>
    with TickerProviderStateMixin {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();
  final DeepseekClient _client = DeepseekClient();

  // 动画控制器
  late AnimationController _wordAnimationController;
  late AnimationController _slideAnimationController;
  late Animation<Offset> _topSlideAnimation;
  late Animation<Offset> _bottomSlideAnimation;

  // 切换文字相关
  final List<String> _switchWords = [
    '药品',
    '病症',
    '处方',
    '医嘱',
    '用量',
    '用法',
    '禁忌',
    '生活'
  ];

  final List<Color> _wordColors = [
    const Color(0xFF4ECDC4),
    const Color(0xFF45B7D1),
    const Color(0xFF96CEB4),
    const Color(0xFFDDA0DD),
    const Color(0xFF98D8C8),
    const Color(0xFF4ECDC4),
    const Color(0xFF45B7D1),
    const Color(0xFF96CEB4),
  ];

  int _currentWordIndex = 0;
  Timer? _wordTimer;
  bool _isDeepThinking = false;

  // 预制问题列表
  final List<String> _presetQuestions = [
    '阿莫西林',
    '布洛芬小孩能吃吗',
    '蒙脱石散',
    '皮炎平',
    '夏日防暑',
    '立秋吃点啥',
    '养胃注意啥',
    '怀孕可以喝咖啡吗',
    '处方药和非处方药',
    '抗生素可以多吃吗',
    '药效不好可以换药吗',
    '药的剂量可以自行调整吗',
  ];

  // 对话消息列表
  final List<ChatMessage> _messages = [];
  bool _isInChatMode = false;
  String _streamingAnswer = '';
  String? _currentConversationId;
  final Map<int, List<String>> _followUpsMap = {};
  String _currentDisplayWord = '';

  // 历史记录（旧字段保留以兼容，但不再使用）
  // final List<HistoryRecord> _historyRecords = [];

  // ===== ASR 相关 =====
  ASRController? _asrController;
  late ASRControllerConfig _asrConfig;
  StreamSubscription<ASRData>? _asrSubscription;
  List<String> _asrSentences = [];
  bool _isRecognizing = false;
  late AnimationController _asrAnimController; // 识别中动画
  bool _isEnglish = false; // 语言选择：false 中文，true 英文

  // ===== TTS 相关 =====
  FlutterTts? _flutterTts;
  bool _isSpeaking = false;
  int? _currentSpeakingIndex; // 当前正在朗读的消息索引

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _startWordSwitching();
    _initASRConfig();
    _initTTS();
  }

  void _initAnimations() {
    _wordAnimationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );

    _slideAnimationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );



    _topSlideAnimation = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(0, -2),
    ).animate(CurvedAnimation(
      parent: _slideAnimationController,
      curve: Curves.easeInOut,
    ));

    _bottomSlideAnimation = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(0, 2),
    ).animate(CurvedAnimation(
      parent: _slideAnimationController,
      curve: Curves.easeInOut,
    ));
    _asrAnimController = AnimationController(
      duration: const Duration(milliseconds: 900),
      vsync: this,
    );
  }

  void _startWordSwitching() {
    _startTypewriter();
  }

  void _startTypewriter() {
    if (!mounted || _isInChatMode) return;
    
    final currentWord = _switchWords[_currentWordIndex];
    String displayText = '';
    int charIndex = 0;
    
    // 打字机效果 - 逐字显示
    Timer.periodic(const Duration(milliseconds: 150), (timer) {
      if (!mounted || _isInChatMode) {
        timer.cancel();
        return;
      }
      
      if (charIndex < currentWord.length) {
        displayText += currentWord[charIndex];
        charIndex++;
          setState(() {
          _currentDisplayWord = displayText;
        });
      } else {
        timer.cancel();
        // 停留1秒后开始删除
        Timer(const Duration(milliseconds: 1000), () {
          _startErasing(displayText);
        });
      }
    });
  }

  void _startErasing(String word) {
    if (!mounted || _isInChatMode) return;
    
    String displayText = word;
    
    // 删除效果 - 逐字删除
    Timer.periodic(const Duration(milliseconds: 100), (timer) {
      if (!mounted || _isInChatMode) {
        timer.cancel();
        return;
      }
      
      if (displayText.isNotEmpty) {
        displayText = displayText.substring(0, displayText.length - 1);
        setState(() {
          _currentDisplayWord = displayText;
        });
      } else {
        timer.cancel();
        // 切换到下一个词
        _currentWordIndex = (_currentWordIndex + 1) % _switchWords.length;
        // 短暂停留后开始下一个词
        Timer(const Duration(milliseconds: 300), () {
          _startTypewriter();
        });
      }
    });
  }

  // 初始化腾讯云 ASR 配置
  void _initASRConfig() {
    _asrConfig = ASRControllerConfig();
    _asrConfig.appID = ApiConfig.tencentAppId;
    _asrConfig.projectID = ApiConfig.tencentProjectId;
    _asrConfig.secretID = ApiConfig.tencentSecretId;
    _asrConfig.secretKey = ApiConfig.tencentSecretKey;
    _asrConfig.token = ApiConfig.tencentToken;
    _asrConfig.engine_model_type = '16k_zh';
    _asrConfig.convert_num_mode = 1;
    _asrConfig.filter_dirty = 0;
    _asrConfig.filter_modal = 0;
    _asrConfig.filter_punc = 0;
    _asrConfig.needvad = 1;
    _asrConfig.word_info = 0;
    _asrConfig.is_compress = true;
  }

  // 初始化 TTS 配置
  void _initTTS() async {
    _flutterTts = FlutterTts();
    
    // 设置语言
    await _flutterTts!.setLanguage("zh-CN");
    
    // 设置语速、音调、音量
    await _flutterTts!.setSpeechRate(0.5); // 语速：0.0-1.0
    await _flutterTts!.setPitch(1.0); // 音调：0.5-2.0
    await _flutterTts!.setVolume(0.8); // 音量：0.0-1.0
    
    // 设置TTS事件监听
    _flutterTts!.setStartHandler(() {
      setState(() {
        _isSpeaking = true;
      });
    });
    
    _flutterTts!.setCompletionHandler(() {
      setState(() {
        _isSpeaking = false;
        _currentSpeakingIndex = null;
      });
    });
    
    _flutterTts!.setErrorHandler((msg) {
      setState(() {
        _isSpeaking = false;
        _currentSpeakingIndex = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('语音播放错误: $msg')),
      );
    });
  }

  // 开始/停止朗读
  Future<void> _speakText(String text, int messageIndex) async {
    if (_flutterTts == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('语音功能初始化失败')),
      );
      return;
    }

    // 如果正在朗读同一条消息，停止朗读
    if (_isSpeaking && _currentSpeakingIndex == messageIndex) {
      await _flutterTts!.stop();
      setState(() {
        _isSpeaking = false;
        _currentSpeakingIndex = null;
      });
      return;
    }

    // 如果正在朗读其他消息，先停止再开始新的朗读
    if (_isSpeaking) {
      await _flutterTts!.stop();
    }

    setState(() {
      _currentSpeakingIndex = messageIndex;
    });

    // 检测文本语言并设置TTS语言
    final isEnglish = _detectEnglish(text);
    await _flutterTts!.setLanguage(isEnglish ? "en-US" : "zh-CN");
    
    // 去除Markdown格式的文本进行朗读
    final cleanText = _cleanMarkdownText(text);
    await _flutterTts!.speak(cleanText);
  }

  // 检测文本是否主要为英文
  bool _detectEnglish(String text) {
    final englishRegex = RegExp(r'[a-zA-Z]');
    final chineseRegex = RegExp(r'[\u4e00-\u9fff]');
    
    final englishMatches = englishRegex.allMatches(text).length;
    final chineseMatches = chineseRegex.allMatches(text).length;
    
    // 如果英文字符比中文字符多，认为是英文
    return englishMatches > chineseMatches;
  }

  // 清理Markdown格式，保留纯文本用于朗读
  String _cleanMarkdownText(String text) {
    String cleanText = text;
    
    // 移除Markdown标记
    cleanText = cleanText.replaceAll(RegExp(r'\*\*(.*?)\*\*'), r'$1'); // 粗体
    cleanText = cleanText.replaceAll(RegExp(r'\*(.*?)\*'), r'$1'); // 斜体
    cleanText = cleanText.replaceAll(RegExp(r'`(.*?)`'), r'$1'); // 代码
    cleanText = cleanText.replaceAll(RegExp(r'#{1,6}\s*'), ''); // 标题
    cleanText = cleanText.replaceAll(RegExp(r'^\s*[-*+]\s+', multiLine: true), ''); // 列表
    cleanText = cleanText.replaceAll(RegExp(r'^\s*\d+\.\s+', multiLine: true), ''); // 有序列表
    cleanText = cleanText.replaceAll(RegExp(r'\[([^\]]+)\]\([^)]+\)'), r'$1'); // 链接
    
    // 移除多余的空白字符
    cleanText = cleanText.replaceAll(RegExp(r'\s+'), ' ').trim();
    
    return cleanText;
  }

  void _handleSend() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    if (!_isInChatMode) {
      await _slideAnimationController.forward();
        if (!mounted) return;
      setState(() => _isInChatMode = true);
    }
        setState(() {
      _messages.add(ChatMessage(text: text, isUser: true, timestamp: DateTime.now()));
      // 清除之前的相关提问，为新的回答做准备
      _followUpsMap.clear();
    });
    _textController.clear();
    await _startStreaming(text);
  }

  Future<void> _startStreaming(String question) async {
    const banned = [
      '色情', '性', '黄色', '成人', 'A片','同性恋','操','艹','淫秽','淫乱','淫荡',
      '反动', '颠覆', '推翻政权', '恐怖组织', '恐怖主义','共产党','中国共产党','共产党人','中共','中央',
      '政治', '时政黑', '煽动', '仇恨',
    ];
    final lower = question.toLowerCase();
    for (final k in banned) {
      if (lower.contains(k.toLowerCase())) {
    setState(() {
          _messages.add(ChatMessage(text: '抱歉，您的问题我不理解，暂时还不能解答。', isUser: false, timestamp: DateTime.now()));
        });
        await _saveHistory();
        _scrollToBottom();
        return;
      }
    }

    final history = _toOpenAIMessages();
    _streamingAnswer = '';
        setState(() {
      _messages.add(ChatMessage(text: '', isUser: false, timestamp: DateTime.now()));
    });
    final int aiIndex = _messages.length - 1;

    bool streamingSuccess = false;
    try {
      await for (final piece in _client.streamChat(messages: history)) {
        if (!mounted) return;
        _streamingAnswer += piece;
        setState(() {
          _messages[aiIndex] = ChatMessage(
            text: _streamingAnswer,
            isUser: false,
            timestamp: _messages[aiIndex].timestamp,
          );
        });
        _scrollToBottom();
      }
      streamingSuccess = true;
    } catch (e) {
      setState(() {
        _messages[aiIndex] = ChatMessage(
          text: '❌ 回答失败：$e\n\n请检查网络连接或稍后重试',
          isUser: false,
          timestamp: _messages[aiIndex].timestamp,
        );
      });
    }

    // 只有在流式回答成功完成后才请求并显示相关提问
    if (streamingSuccess && _streamingAnswer.isNotEmpty) {
      try {
        final tips = await _client.generateFollowUps(question: question, answer: _streamingAnswer);
        if (mounted) {
          setState(() {
            _followUpsMap[aiIndex] = tips;
          });
        }
      } catch (_) {
        // 相关提问失败不影响主回答
      }
    }

    await _saveHistory();
  }

  List<Map<String, String>> _toOpenAIMessages() {
    final List<Map<String, String>> msgs = [];
    for (final m in _messages) {
      msgs.add({'role': m.isUser ? 'user' : 'assistant', 'content': m.text});
    }
    return msgs;
  }

  Future<void> _saveHistory() async {
    final id = _currentConversationId ??= DateTime.now().millisecondsSinceEpoch.toString();
    final firstUser = _messages.firstWhere((m) => m.isUser, orElse: () => ChatMessage(text: '', isUser: true, timestamp: DateTime.now())).text;
    final lastAi = _messages.lastWhere((m) => !m.isUser, orElse: () => ChatMessage(text: '', isUser: false, timestamp: DateTime.now())).text;
    final record = ConversationRecord(
      id: id,
      question: firstUser,
      answer: lastAi,
      createdAt: DateTime.now(),
      followUps: const [],
      messages: _toOpenAIMessages(),
    );
    await ChatHistoryStore.upsertRecord(record);
  }

  // 已废弃：保留旧的本地模拟回答，现由新页面承载真实AI对话
  // 兼容旧实现：不再使用
  // 占位以避免对旧引用报错（未使用）
  // ignore: unused_element
  String _generateAIResponse(String question) => '';

  // ignore: unused_element
  void _addToHistory(String question) {}

  void _handlePresetQuestion(String question) {
    _textController.text = question;
    _textController.selection = TextSelection.fromPosition(
      TextPosition(offset: _textController.text.length),
    );
    _focusNode.requestFocus();
  }

  void _showHistoryDialog() async {
    final records = await ChatHistoryStore.getAll();
    if (!mounted) return;
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'history',
      barrierColor: Colors.black12,
      pageBuilder: (_, __, ___) => const SizedBox.shrink(),
      transitionBuilder: (ctx, anim, __, ___) {
        final width = MediaQuery.of(ctx).size.width * 0.82;
        return Transform.translate(
          offset: Offset(-width * (1 - Curves.easeOut.transform(anim.value)), 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Material(
              color: Colors.white,
              child: SizedBox(
                width: width,
                height: MediaQuery.of(ctx).size.height,
          child: Column(
            children: [
              Container(
                      height: 56,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      margin: const EdgeInsets.only(top: 40), // 为系统状态栏留白
                      alignment: Alignment.centerLeft,
                child: Row(
                  children: [
                    const Icon(Icons.history, color: Colors.black87),
                    const SizedBox(width: 8),
                          const Text('历史提问记录', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close),
                            onPressed: () => Navigator.pop(ctx),
                          )
                  ],
                ),
              ),
              const Divider(height: 1),
                    Expanded(
                      child: records.isEmpty
                          ? const Center(child: Text('暂无历史记录', style: TextStyle(color: Colors.grey)))
                    : ListView.builder(
                              itemCount: records.length,
                        itemBuilder: (context, index) {
                                final record = records[index];
                                return Dismissible(
                                  key: ValueKey(record.id),
                                  direction: DismissDirection.endToStart,
                                  background: Container(
                                    color: const Color(0xFFEF4444),
                                    alignment: Alignment.centerRight,
                                    padding: const EdgeInsets.symmetric(horizontal: 16),
                                    child: const Icon(Icons.delete, color: Colors.white),
                                  ),
                                  confirmDismiss: (_) async {
                                    await ChatHistoryStore.deleteById(record.id);
                                    return true;
                                  },
                                  onDismissed: (_) {
                                    Navigator.pop(ctx);
                                    _showHistoryDialog();
                                  },
                                  child: ListTile(
                            leading: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF6366F1).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                                      child: const Icon(Icons.question_answer, color: Color(0xFF6366F1), size: 20),
                                    ),
                                    title: Text(record.question, maxLines: 2, overflow: TextOverflow.ellipsis),
                                    subtitle: Text(record.createdAt.toLocal().toString().substring(0, 16), style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                            onTap: () {
                                      Navigator.pop(ctx);
                                      setState(() {
                                        _isInChatMode = true;
                                        _messages
                                          ..clear()
                                          ..addAll(record.messages.map((e) => ChatMessage(
                                                text: e['content'] ?? '',
                                                isUser: (e['role'] ?? 'user') == 'user',
                                                timestamp: DateTime.now(),
                                              )));
                                        _currentConversationId = record.id;
                                      });
                                      _scrollToBottom();
                                    },
                                  ),
                          );
                        },
                      ),
              ),
            ],
                ),
              ),
            ),
          ),
        );
      },
      transitionDuration: const Duration(milliseconds: 280),
    );
  }

  void _resetToWelcome() {
    setState(() {
      _isInChatMode = false;
      _messages.clear();
      _textController.clear();
      _currentConversationId = null;
      _followUpsMap.clear();
      _currentDisplayWord = '';
      _currentWordIndex = 0;
    });
    _slideAnimationController.reverse();
    // 重新启动打字机效果
    _startTypewriter();
  }

  Future<bool> _ensureMicPermission() async {
    final status = await Permission.microphone.request();
    return status.isGranted;
  }

  Future<void> _startASR() async {
    // 根据选择切换引擎
    _asrConfig.engine_model_type = _isEnglish ? '16k_en' : '16k_zh';
    if (ApiConfig.tencentAppId <= 0 ||
        ApiConfig.tencentSecretId.isEmpty ||
        ApiConfig.tencentSecretKey.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先在 ApiConfig 中配置腾讯云 ASR 凭证')),
      );
      return;
    }
    if (!await _ensureMicPermission()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('未授予麦克风权限')),
      );
      return;
    }
    try {
      setState(() {
        _isRecognizing = true;
        _asrSentences = [];
      });
      _asrAnimController.repeat();
      if (_asrController != null) {
        await _asrController!.release();
      }
      _asrController = await _asrConfig.build();
      _asrSubscription = _asrController!.recognize().listen((val) {
        switch (val.type) {
          case ASRDataType.SLICE:
          case ASRDataType.SEGMENT:
            final id = val.id ?? 0;
            final res = val.res ?? '';
            if (id >= _asrSentences.length) {
              for (int i = _asrSentences.length; i <= id; i++) {
                _asrSentences.add('');
              }
            }
            _asrSentences[id] = res;
            final merged = _asrSentences.join('');
            _textController.text = merged;
            _textController.selection = TextSelection.fromPosition(
              TextPosition(offset: _textController.text.length),
            );
            setState(() {});
            break;
          case ASRDataType.SUCCESS:
            final result = val.result ?? '';
            _textController.text = result;
            _textController.selection = TextSelection.fromPosition(
              TextPosition(offset: _textController.text.length),
            );
            setState(() {
              _isRecognizing = false;
              _asrSentences = [];
            });
            _asrAnimController.stop();
            break;
          case ASRDataType.NOTIFY:
            break;
        }
      }, onError: (e) {
        if (!mounted) return;
        setState(() {
          _isRecognizing = false;
        });
        _asrAnimController.stop();
        String msg = '识别失败';
        if (e is ASRError) {
          msg = '错误码:${e.code} 错误:${e.message}';
        } else if (e != null) {
          msg = e.toString();
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
      }, onDone: () {
        if (!mounted) return;
        setState(() {
          _isRecognizing = false;
        });
        _asrAnimController.stop();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isRecognizing = false;
      });
      _asrAnimController.stop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('识别启动失败: ${e.toString()}')),
      );
    }
  }

  Future<void> _stopASR() async {
    try {
      await _asrController?.stop();
    } catch (_) {}
    await _asrSubscription?.cancel();
    if (!mounted) return;
    setState(() {
      _isRecognizing = false;
    });
    _asrAnimController.stop();
  }

  Widget _buildRecognizingBars() {
    return SizedBox(
      width: 120,
      height: 18,
      child: AnimatedBuilder(
        animation: _asrAnimController,
        builder: (context, _) {
          final t = _asrAnimController.value; // 0..1
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(5, (i) {
              final phase = (i / 5.0) * 6.28318; // 2*pi
              final h = 6 + 8 * (0.5 + 0.5 * sin(2 * 3.14159 * t + phase));
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: 6,
                height: h,
                decoration: BoxDecoration(
                  color: const Color(0xFF6366F1),
                  borderRadius: BorderRadius.circular(3),
                ),
              );
            }),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _wordTimer?.cancel();
    _wordAnimationController.dispose();
    _slideAnimationController.dispose();
    _asrAnimController.dispose();
    _asrSubscription?.cancel();
    _asrController?.stop();
    _flutterTts?.stop(); // 停止TTS
    _textController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            // 顶部标题栏
            Container(
              height: 50,
              color: Colors.white,
              child: Row(
                children: [
                  // 左侧菜单
                  Container(
                    margin: const EdgeInsets.only(left: 20),
                    child: IconButton(
                      icon: const Icon(
                        Icons.menu,
                        size: 24,
                        color: Colors.black87,
                      ),
                      onPressed: _showHistoryDialog,
                    ),
                  ),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'D',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF6366F1),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '知道',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w500,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // 右侧加号
                  Container(
                    margin: const EdgeInsets.only(right: 20),
                    child: IconButton(
                      icon: const Icon(
                        Icons.add,
                        size: 24,
                        color: Colors.black87,
                      ),
                      onPressed: _resetToWelcome,
                    ),
                  ),
                ],
              ),
            ),

            // 主要内容区域
            Expanded(
              child: _isInChatMode ? _buildChatMode() : _buildInitialMode(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInitialMode() {
    return Column(
      children: [
        // 主标题区域
        SlideTransition(
          position: _topSlideAnimation,
          child: Container(
            margin: const EdgeInsets.only(top: 60, bottom: 40),
            child: Column(
              children: [
                Text(
                  '您的专属医药AI助手',
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '我可以解答',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    Container(
                      width: 80, // 固定宽度防止布局跳动
                      alignment: Alignment.center, // 居中对齐
                            child: Text(
                        _currentDisplayWord,
                              style: TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.bold,
                                color: _wordColors[_currentWordIndex],
                              ),
                            ),
                          ),
                    Text(
                      '问题',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        // 输入区域
        Container(
          width: MediaQuery.of(context).size.width * 0.9,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: const Color(0xFFA68EFF),
              width: 2,
            ),
          ),
          child: Column(
            children: [
              // 输入框
              TextField(
                controller: _textController,
                focusNode: _focusNode,
                decoration: InputDecoration(
                  hintText: '输入提问内容...',
                  hintStyle: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 16,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                ),
                style: const TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 8),
              // 深度思考和发送按钮
              Row(
                children: [
                  Row(
                    children: [
                      Text(
                        '深度思考',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[600],
                        ),
                      ),
                      const SizedBox(width: 4),
                      Transform.scale(
                        scale: 0.8,
                        child: Switch(
                          value: _isDeepThinking,
                          onChanged: (value) {
                            setState(() {
                              _isDeepThinking = value;
                            });
                          },
                          activeColor: const Color(0xFF7C4DFF),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  // 发送按钮
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5F5F5),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: IconButton(
                      icon: Image.asset(
                        'assets/ai/send_icon.png',
                        width: 20,
                        height: 20,
                        color: _textController.text.trim().isNotEmpty
                            ? const Color(0xFF6366F1)
                            : Colors.grey,
                      ),
                      onPressed: _handleSend,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // 语音输入按钮（点击开始/结束，底部有识别动画）
        SlideTransition(
          position: _bottomSlideAnimation,
          child: GestureDetector(
            onTap: () {
              if (_isRecognizing) {
                _stopASR();
              } else {
                _startASR();
              }
            },
            child: Container(
              width: MediaQuery.of(context).size.width * 0.9,
              height: 56,
              decoration: BoxDecoration(
                color: _isRecognizing ? const Color(0xFFEEF2FF) : Colors.white,
                border: Border.all(color: const Color(0xFFE0E0E0)),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _isRecognizing ? Icons.stop_circle_outlined : Icons.mic_none,
                        size: 20,
                        color: _isRecognizing
                            ? const Color(0xFFEF4444)
                            : Colors.grey[600],
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _isRecognizing ? '正在识别，点击结束' : '点击进行语音输入',
                        style: TextStyle(
                          fontSize: 14,
                          color: _isRecognizing
                              ? const Color(0xFFEF4444)
                              : Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                  if (_isRecognizing)
                    Positioned(
                      bottom: 6,
                      child: _buildRecognizingBars(),
                    ),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(height: 24),

        // AI助手提示
        SlideTransition(
          position: _bottomSlideAnimation,
          child: Container(
            width: MediaQuery.of(context).size.width * 0.9,
            margin: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Image.asset(
                  'assets/ai/bubble_icon.png',
                  width: 20,
                  height: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  '您可以试试这样问我',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
        ),

        // 预制问题列表
        SlideTransition(
          position: _bottomSlideAnimation,
          child: Container(
            height: 120,
            width: MediaQuery.of(context).size.width * 0.9,
            margin: const EdgeInsets.symmetric(horizontal: 20),
            color: Colors.white,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (int row = 0; row < 3; row++)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          for (int col = 0; col < 4; col++)
                            if (row * 4 + col < _presetQuestions.length)
                              GestureDetector(
                                onTap: () => _handlePresetQuestion(
                                  _presetQuestions[row * 4 + col],
                                ),
                                child: Container(
                                  margin: const EdgeInsets.only(right: 8),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF5F5F5),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        _presetQuestions[row * 4 + col],
                                        style: const TextStyle(
                                          fontSize: 14,
                                          color: Color(0xFF333333),
                                        ),
                                      ),
                                      const SizedBox(width: 2),
                                      Icon(
                                        Icons.add,
                                        size: 14,
                                        color: Colors.grey[600],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildChatMode() {
    return Column(
      children: [
        Expanded(
          child: Container(
            color: Colors.white,
            child: ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final message = _messages[index];
                if (message.isUser) {
                  // 1. 用户问题（大号加粗，左对齐）
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        message.text,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: Colors.black87,
                          height: 1.35,
                        ),
                      ),
                    ),
                  );
                } else {
                  // 2. 回答图标与标题 + 2.2 AI 内容（Markdown 渲染）
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: const [
                            Icon(Icons.smart_toy_outlined, color: Color(0xFF6366F1), size: 18),
                            SizedBox(width: 6),
                            Text('回答', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.w600)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(0),
                          child: MarkdownBody(
                            data: message.text.isEmpty ? '思考中…' : message.text,
                            selectable: true,
                            styleSheet: MarkdownStyleSheet(
                              p: const TextStyle(
                                fontSize: 15,
                                color: Colors.black87,
                                height: 1.6,
                              ),
                              h1: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                              h2: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                              listBullet: const TextStyle(
                                fontSize: 15,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                        ),
                        // 2.3 相关问题标题（在回答之后，仅当 tips 存在时显示）
                        if (_followUpsMap[index]?.isNotEmpty == true) ...[
                          const SizedBox(height: 18),
                          Row(children: const [Icon(Icons.search, size: 18), SizedBox(width: 6), Text('相关提问', style: TextStyle(fontWeight: FontWeight.w600))]),
                          const SizedBox(height: 12),
                          _buildFollowUps(_followUpsMap[index]!, index),
                        ],
                        const SizedBox(height: 10),
                        // 2.4 四个功能图标（显示在每次回答的末尾）
                        _buildActionButtons(message.text, index),
                      ],
                    ),
                  );
                }
                    },
                  ),
          ),
        ),
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _textController,
                  focusNode: _focusNode,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _handleSend(),
                  decoration: InputDecoration(
                    hintText: '输入提问内容...',
                    hintStyle: TextStyle(color: Colors.grey[400], fontSize: 14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide(color: Colors.grey[300]!),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: Image.asset('assets/ai/send_icon.png', width: 24, height: 24, color: const Color(0xFF6366F1)),
                onPressed: _handleSend,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // 旧气泡样式已不使用

  // 旧渲染函数已不使用

  // 旧的 Markdown 解析未使用，移除
  Widget _buildActionButtons(String answerText, int aiIndex) {
    final isCurrentlySpeaking = _isSpeaking && _currentSpeakingIndex == aiIndex;
    
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
        children: [
        // TTS 朗读按钮
        IconButton(
          icon: Icon(
            isCurrentlySpeaking ? Icons.volume_off : Icons.volume_up,
            size: 20,
            color: isCurrentlySpeaking ? Colors.red : Colors.grey[600],
          ),
          onPressed: answerText.trim().isNotEmpty 
              ? () => _speakText(answerText, aiIndex)
              : null,
          tooltip: isCurrentlySpeaking ? '停止朗读' : '朗读回答',
        ),
        IconButton(
          icon: const Icon(Icons.ios_share, size: 20),
          onPressed: () {
            final q = _messages.firstWhere((m) => m.isUser, orElse: () => ChatMessage(text: '', isUser: true, timestamp: DateTime.now())).text;
            Share.share('Q: ' + q + '\n\nA: ' + answerText);
          },
        ),
        IconButton(
          icon: const Icon(Icons.edit, size: 20),
          onPressed: () {
            _textController.text = _messages.lastWhere((m) => m.isUser, orElse: () => ChatMessage(text: '', isUser: true, timestamp: DateTime.now())).text;
            _focusNode.requestFocus();
          },
        ),
        IconButton(
          icon: const Icon(Icons.copy_rounded, size: 20),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: answerText));
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已复制')));
          },
        ),
        IconButton(
          icon: const Icon(Icons.refresh, size: 20),
          onPressed: () async {
            final lastQ = _messages.lastWhere((m) => m.isUser, orElse: () => ChatMessage(text: '', isUser: true, timestamp: DateTime.now())).text;
            await _startStreaming(lastQ);
          },
        ),
      ],
    );
  }

  Widget _buildFollowUps(List<String> tips, int aiIndex) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: tips
          .map((e) => GestureDetector(
                onTap: () async {
                  setState(() {
                    _messages.add(ChatMessage(text: e, isUser: true, timestamp: DateTime.now()));
                  });
                  await _startStreaming(e);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(color: const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(24)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [Text(e), const Icon(Icons.chevron_right, size: 18)]),
                ),
              ))
          .toList(),
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }
}

class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;

  ChatMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
  });
}

class HistoryRecord {
  final String question;
  final DateTime timestamp;

  HistoryRecord({
    required this.question,
    required this.timestamp,
  });
}

