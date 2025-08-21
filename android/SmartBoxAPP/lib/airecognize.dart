import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'config/api_config.dart';
import 'ai_chat.dart';
import 'http.dart';

class AIRecognizePage extends StatefulWidget {
  const AIRecognizePage({Key? key}) : super(key: key);

  @override
  State<AIRecognizePage> createState() => _AIRecognizePageState();
}

class _AIRecognizePageState extends State<AIRecognizePage>
    with TickerProviderStateMixin {
  final ImagePicker _picker = ImagePicker();
  File? _imageFile;
  bool _isLoading = false;
  String _ocrResult = '';
  String _aiSummary = '';
  bool _isStreamingAI = false;
  bool _isOcrExpanded = false;
  bool _showQuestionPrompt = false;
  
  // 流式接收的内容
  String _streamingContent = '';
  
  // 历史记录
  List<Map<String, String>> _historyRecords = [];
  
  // 药盒识药相关状态
  bool _isDrugBoxLoading = false;
  List<String> _detectedDrugs = [];
  String _drugManualContent = '';
  String _drugManualStreamingContent = '';
  bool _hasDetected = false;
  final AliyunIoTClient _iotClient = AliyunIoTClient();
  
  // 模块折叠状态
  bool _isPhotoModuleCollapsed = false;
  bool _isDrugBoxModuleCollapsed = false;
  
  // 药品名称翻译映射
  final Map<String, String> _drugNameTranslations = {
    'Ganmaozhike Granules': '感冒止咳颗粒',
    'Fenghanganmao Granules': '风寒感冒颗粒',
    'Xiaochaihu Granules': '小柴胡颗粒',
  };
  
  // ML Kit Text Recognizer
  late final TextRecognizer _textRecognizer;
  
  // 动画控制器
  late AnimationController _fadeAnimationController;
  late AnimationController _scaleAnimationController;
  late AnimationController _slideAnimationController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _initAnimations();
    // 初始化文字识别器，支持中文
    _textRecognizer = TextRecognizer(script: TextRecognitionScript.chinese);
    _loadHistoryRecords();
  }

  void _initAnimations() {
    // 淡入动画
    _fadeAnimationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeAnimationController,
      curve: Curves.easeIn,
    );

    // 缩放动画
    _scaleAnimationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _scaleAnimation = CurvedAnimation(
      parent: _scaleAnimationController,
      curve: Curves.elasticOut,
    );

    // 滑动动画
    _slideAnimationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _slideAnimationController,
      curve: Curves.easeOutCubic,
    ));
  }

  @override
  void dispose() {
    _fadeAnimationController.dispose();
    _scaleAnimationController.dispose();
    _slideAnimationController.dispose();
    _textRecognizer.close();
    super.dispose();
  }

  // 拍照或从相册选择
  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: source,
        maxWidth: 1800,
        maxHeight: 1800,
      );

      if (pickedFile != null) {
        setState(() {
          _imageFile = File(pickedFile.path);
          _ocrResult = '';
          _aiSummary = '';
        });
        
        // 重置并播放动画
        _fadeAnimationController.reset();
        _fadeAnimationController.forward();
        
        // 自动进行OCR识别
        await _performOCR();
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '获取图片失败：$e');
    }
  }

  // 执行OCR识别
  Future<void> _performOCR() async {
    if (_imageFile == null) return;

    setState(() {
      _isLoading = true;
      _ocrResult = '';
    });

    try {
      // 使用ML Kit进行文字识别
      final inputImage = InputImage.fromFile(_imageFile!);
      final recognizedText = await _textRecognizer.processImage(inputImage);
      
      // 提取识别的文字
      String extractedText = recognizedText.text;
      
      if (extractedText.isEmpty) {
        setState(() {
          _ocrResult = '未能识别到文字内容，请确保图片清晰且包含文字';
        });
      } else {
        setState(() {
          _ocrResult = extractedText;
        });
        
        // 触发滑动动画
        _slideAnimationController.reset();
        _slideAnimationController.forward();
        
        // 自动进行AI总结
        await _performAISummary();
      }
    } catch (e) {
      Fluttertoast.showToast(msg: 'OCR识别失败：$e');
      setState(() {
        _ocrResult = '识别失败，请重试';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  // 执行AI总结 - 流式版本
  Future<void> _performAISummary() async {
    if (_ocrResult.isEmpty || _ocrResult == '未能识别到文字内容，请确保图片清晰且包含文字') return;

    setState(() {
      _isStreamingAI = true;
      _aiSummary = '';
      _streamingContent = '';
    });

    try {
      // 检查腾讯云API密钥是否已配置
      if (ApiConfig.tencentDeepSeekApiKey.isEmpty || ApiConfig.tencentDeepSeekApiKey == 'YOUR_TENCENT_API_KEY') {
        setState(() {
          _aiSummary = '⚠️ 请先配置腾讯云API密钥\n\n请按以下步骤操作：\n1. 访问 https://console.cloud.tencent.com/cam/capi 获取密钥\n2. 打开 lib/config/api_config.dart 文件\n3. 配置 tencentDeepSeekApiKey\n4. 重新运行应用';
          _isStreamingAI = false;
        });
        // 触发缩放动画
        _scaleAnimationController.reset();
        _scaleAnimationController.forward();
        return;
      }
      
      // 调用DeepSeek 流式API
      await _streamAIResponse();
      
    } catch (e) {
      Fluttertoast.showToast(msg: 'AI分析失败：$e');
      setState(() {
        _aiSummary = '❌ AI分析失败\n\n可能的原因：\n• 网络连接问题\n• API密钥无效\n• 服务暂时不可用\n\n请检查网络连接并重试';
        _isStreamingAI = false;
      });
    }
  }
  
  // 获取药品说明书
  Future<void> _getDrugManual(List<String> drugNames) async {
    if (drugNames.isEmpty) return;
    
    setState(() {
      _drugManualContent = '';
      _drugManualStreamingContent = '';
    });

    try {
      // 检查腾讯云API密钥是否已配置
      if (ApiConfig.tencentDeepSeekApiKey.isEmpty || ApiConfig.tencentDeepSeekApiKey == 'YOUR_TENCENT_API_KEY') {
        setState(() {
          _drugManualContent = '⚠️ 请先配置腾讯云API密钥\n\n请按以下步骤操作：\n1. 访问 https://console.cloud.tencent.com/cam/capi 获取密钥\n2. 打开 lib/config/api_config.dart 文件\n3. 配置 tencentDeepSeekApiKey\n4. 重新运行应用';
        });
        return;
      }
      
      // 调用流式API获取药品说明书
      await _streamDrugManualResponse(drugNames);
      
    } catch (e) {
      setState(() {
        _drugManualContent = '❌ 获取药品说明书失败\n\n可能的原因：\n• 网络连接问题\n• API密钥无效\n• 服务暂时不可用\n\n请检查网络连接并重试';
      });
    }
  }

  // 流式获取药品说明书
  Future<void> _streamDrugManualResponse(List<String> drugNames) async {
    // 构建药品名称列表
    String drugList = drugNames.map((name) => _drugNameTranslations[name] ?? name).join('、');
    
    final request = http.Request('POST', Uri.parse(ApiConfig.deepseekApiUrl));
    request.headers.addAll({
      'Content-Type': 'application/json',
      'Authorization': 'Bearer ${ApiConfig.tencentDeepSeekApiKey}',
    });
    
    request.body = jsonEncode({
      'model': ApiConfig.deepseekModel, // 使用腾讯云的deepseek-v3模型
      'messages': [
        {
          'role': 'system',
          'content': '你是一个专业的药品分析助手。请为用户提供药品的详细说明书信息，包括：药品成分、功能主治、用法用量、注意事项、不良反应等。回复要专业准确，使用清晰的标题和结构，但避免过于复杂的专业术语。请使用markdown格式让内容更清晰易读。'
        },
        {
          'role': 'user',
          'content': '请提供以下药品的详细说明书信息：$drugList'
        }
      ],
      'stream': true, // 启用流式传输
      'temperature': 0.3,
      'max_tokens': 4000,
    });
    
    final response = await request.send();
    
    if (response.statusCode == 200) {
      response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
        (line) {
          if (line.startsWith('data: ')) {
            final data = line.substring(6);
            if (data == '[DONE]') {
              setState(() {
                _drugManualContent = _drugManualStreamingContent;
              });
              return;
            }
            
            try {
              final jsonData = jsonDecode(data);
              final choice = jsonData['choices'][0];
              final delta = choice['delta'];
              
              // 处理流式内容
              if (delta['content'] != null) {
                setState(() {
                  _drugManualStreamingContent += delta['content'];
                  _drugManualContent = _drugManualStreamingContent;
                });
              }
            } catch (e) {
              // 忽略解析错误
            }
          }
        },
        onError: (error) {
          setState(() {
            _drugManualContent = '❌ 接收失败：$error';
          });
        },
        onDone: () {
          setState(() {
            if (_drugManualStreamingContent.isNotEmpty) {
              _drugManualContent = _drugManualStreamingContent;
            } else {
              _drugManualContent = '❌ 未接收到完整内容';
            }
          });
        },
      );
    } else {
      throw Exception('API请求失败: ${response.statusCode}');
    }
  }

  // 查询药盒状态
  Future<void> _queryDrugBoxStatus() async {
    setState(() {
      _isDrugBoxLoading = true;
    });

    try {
      final result = await _iotClient.QueryDevicePropertyStatus();
      final rawJson = result['raw'] as String;
      final Map<String, dynamic> rawMap = jsonDecode(rawJson);
      final List<dynamic> propertyList = rawMap['Data']?['List']?['PropertyStatusInfo'] ?? [];
      
      List<String> detectedDrugs = [];
      
      // 查找data字段
      for (var item in propertyList) {
        final identifier = item['Identifier'] as String;
        final value = item['Value'] as String;
        
        // 查找data字段
        if (identifier == 'data' && value.isNotEmpty && value != '0') {
          // 验证是否是有效的药品名称
          switch (value) {
            case 'Ganmaozhike Granules':
            case 'Fenghanganmao Granules': 
            case 'Xiaochaihu Granules':
              if (!detectedDrugs.contains(value)) {
                detectedDrugs.add(value);
              }
              break;
          }
        }
      }
      
      setState(() {
        _detectedDrugs = detectedDrugs;
        _isDrugBoxLoading = false;
        _hasDetected = true;
      });
      
      // 如果检测到药品，自动获取AI说明书
      if (detectedDrugs.isNotEmpty) {
        await _getDrugManual(detectedDrugs);
      }
      
    } catch (e) {
      print('查询药盒状态失败: $e');
      setState(() {
        _isDrugBoxLoading = false;
        _detectedDrugs = [];
        _hasDetected = true;
      });
    }
  }

  // 流式获取AI分析结果
  Future<void> _streamAIResponse() async {
    final request = http.Request('POST', Uri.parse(ApiConfig.deepseekApiUrl));
    request.headers.addAll({
      'Content-Type': 'application/json',
      'Authorization': 'Bearer ${ApiConfig.tencentDeepSeekApiKey}',
    });
    
    request.body = jsonEncode({
      'model': ApiConfig.deepseekModel, // 使用腾讯云的deepseek-v3模型
      'messages': [
        {
          'role': 'system',
          'content': '你是一个专业的药品分析助手。请分析用户提供的药品信息，并给出专业的总结和建议。回复要包含：药品基本信息、使用建议、用法用量、注意事项等。使用emoji和标题让内容更清晰。注意不要回答文字错别字和逻辑错误问题,回答应该简明清晰,尽量不使用专业术语不超过600字。'
        },
        {
          'role': 'user',
          'content': '请分析以下药品信息：\n\n$_ocrResult'
        }
      ],
      'stream': true,
      'temperature': 0.7,
      'max_tokens': 4000,
    });
    
    final response = await request.send();
    
    if (response.statusCode == 200) {
      // 触发缩放动画
      _scaleAnimationController.reset();
      _scaleAnimationController.forward();
      
      response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
        (line) {
          if (line.startsWith('data: ')) {
            final data = line.substring(6);
            if (data == '[DONE]') {
              setState(() {
                _isStreamingAI = false;
                _aiSummary = _streamingContent;
              });
              return;
            }
            
            try {
              final jsonData = jsonDecode(data);
              final choice = jsonData['choices'][0];
              final delta = choice['delta'];
              
              // 处理流式内容
              if (delta['content'] != null) {
                setState(() {
                  _streamingContent += delta['content'];
                  _aiSummary = _streamingContent;
                });
              }
            } catch (e) {
              // 忽略解析错误
            }
          }
        },
        onError: (error) {
          setState(() {
            _aiSummary = '❌接收失败：$error';
            _isStreamingAI = false;
          });
        },
        onDone: () {
          setState(() {
            _isStreamingAI = false;
            if (_streamingContent.isNotEmpty) {
              _aiSummary = _streamingContent;
              _showQuestionPrompt = true;
              _saveToHistory();
            } else {
              _aiSummary = '❌ 未接收到完整内容';
            }
          });
        },
      );
    } else {
      throw Exception('API请求失败: ${response.statusCode}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'AI识药',
          style: TextStyle(
            color: Colors.black87,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.history, color: Colors.black87),
            onPressed: _showHistoryDialog,
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 拍照解析模块
              _buildPhotoAnalysisModule(),
              const SizedBox(height: 20),
              
              // 药盒识药模块
              _buildDrugBoxModule(),
              
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  // 拍照解析模块
  Widget _buildPhotoAnalysisModule() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[300]!, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 标题栏
          Container(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                IconButton(
                  icon: Icon(
                    _isPhotoModuleCollapsed ? Icons.expand_more : Icons.expand_less,
                    color: Colors.grey[700],
                  ),
                  onPressed: () {
                    setState(() {
                      _isPhotoModuleCollapsed = !_isPhotoModuleCollapsed;
                    });
                  },
                ),
                const SizedBox(width: 8),
                Text(
                  '拍照解析',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[800],
                  ),
                ),
              ],
            ),
          ),
          
          // 内容区域
          if (!_isPhotoModuleCollapsed) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                children: [
                  // 图片显示区域
                  _buildImageSection(),
                  const SizedBox(height: 16),
                  
                  // 操作按钮
                  if (_imageFile == null) _buildActionButtons(),
                  
                  // OCR结果
                  if (_ocrResult.isNotEmpty) _buildOCRResult(),
                  
                  // AI总结
                  if (_aiSummary.isNotEmpty) _buildAISummary(),
                  
                  // 加载指示器
                  if (_isLoading || _isStreamingAI) _buildLoadingIndicator(),
                  
                  // 用药疑问提示
                  if (_showQuestionPrompt) _buildQuestionPrompt(),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildImageSection() {
    return Container(
      height: 300,
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.grey[300]!,
          width: 2,
        ),
      ),
      child: _imageFile == null
          ? Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.camera_alt_outlined,
                  size: 80,
                  color: Colors.grey[400],
                ),
                const SizedBox(height: 16),
                Text(
                  '点击下方按钮拍照或选择图片',
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 16,
                  ),
                ),
              ],
            )
          : FadeTransition(
              opacity: _fadeAnimation,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.file(
                      _imageFile!,
                      fit: BoxFit.cover,
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: CircleAvatar(
                        backgroundColor: Colors.black54,
                        child: IconButton(
                          icon: const Icon(Icons.close, color: Colors.white),
                          onPressed: () {
                                setState(() {
      _imageFile = null;
      _ocrResult = '';
      _aiSummary = '';
      _showQuestionPrompt = false;
      _isOcrExpanded = false;
    });
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildActionButtons() {
    return Row(
      children: [
        Expanded(
          child: _buildButton(
            icon: Icons.camera_alt,
            label: '拍照识别',
            color: Colors.blue,
            onPressed: () => _pickImage(ImageSource.camera),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _buildButton(
            icon: Icons.photo_library,
            label: '相册选择',
            color: Colors.green,
            onPressed: () => _pickImage(ImageSource.gallery),
          ),
        ),
      ],
    );
  }

  Widget _buildButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: color.withOpacity(0.1),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            children: [
              Icon(icon, color: color, size: 32),
              const SizedBox(height: 8),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOCRResult() {
    return SlideTransition(
      position: _slideAnimation,
      child: Container(
        margin: const EdgeInsets.only(top: 20),
        decoration: BoxDecoration(
          color: Colors.blue[50],
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.blue[200]!),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.document_scanner, color: Colors.blue[700]),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'OCR识别结果',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue[700],
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      _isOcrExpanded ? Icons.expand_less : Icons.expand_more,
                      color: Colors.blue[700],
                    ),
                    onPressed: () {
                      setState(() {
                        _isOcrExpanded = !_isOcrExpanded;
                      });
                    },
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.only(left: 16, right: 16, bottom: 16),
              height: _isOcrExpanded ? null : 80,
              child: Stack(
                children: [
                  Text(
                    _ocrResult,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[800],
                      height: 1.5,
                    ),
                    overflow: _isOcrExpanded ? TextOverflow.visible : TextOverflow.fade,
                    maxLines: _isOcrExpanded ? null : 3,
                  ),
                  if (!_isOcrExpanded)
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      height: 20,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.blue[50]!.withOpacity(0.0),
                              Colors.blue[50]!,
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAISummary() {
    return ScaleTransition(
      scale: _scaleAnimation,
      child: Container(
        margin: const EdgeInsets.only(top: 20),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.purple[50]!,
              Colors.pink[50]!,
            ],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Colors.purple[200]!,
            width: 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Colors.purple, Colors.pink],
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    _isStreamingAI ? Icons.stream : Icons.auto_awesome,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  _isStreamingAI ? 'AI实时分析' : 'AI智能分析',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.purple,
                  ),
                ),
                if (_isStreamingAI)
                  Container(
                    margin: const EdgeInsets.only(left: 8),
                    child: SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.purple[300]!),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            // 使用Markdown渲染器显示AI分析结果
            Markdown(
              data: _aiSummary,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
                styleSheet: MarkdownStyleSheet(
                  h1: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.purple[700],
                    height: 1.3,
                  ),
                  h2: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.purple[600],
                    height: 1.3,
                  ),
                  h3: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.purple[500],
                    height: 1.3,
                  ),
                  p: TextStyle(
                    fontSize: 15,
                    color: Colors.grey[800],
                    height: 1.6,
                  ),
                  listBullet: TextStyle(
                    fontSize: 15,
                    color: Colors.purple[400],
                    height: 1.6,
                  ),
                  strong: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Colors.purple[700],
                  ),
                  em: TextStyle(
                    fontSize: 15,
                    fontStyle: FontStyle.italic,
                    color: Colors.grey[700],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingIndicator() {
    return Container(
      margin: const EdgeInsets.only(top: 20),
      child: Column(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              const CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Colors.purple),
              ),
              if (_isStreamingAI)
                const Icon(
                  Icons.auto_awesome,
                  color: Colors.purple,
                  size: 16,
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            _isLoading 
                ? '正在识别药品信息...' 
                : _isStreamingAI 
                    ? 'AI正在分析中...' 
                    : '正在处理...',
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 16,
            ),
          ),
          // 去除字符数提示
        ],
      ),
    );
  }

  // 构建药盒识药模块
  Widget _buildDrugBoxModule() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey[300]!, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 标题栏
          Container(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                IconButton(
                  icon: Icon(
                    _isDrugBoxModuleCollapsed ? Icons.expand_more : Icons.expand_less,
                    color: Colors.grey[700],
                  ),
                  onPressed: () {
                    setState(() {
                      _isDrugBoxModuleCollapsed = !_isDrugBoxModuleCollapsed;
                    });
                  },
                ),
                const SizedBox(width: 8),
                Text(
                  '药盒识药',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[800],
                  ),
                ),
              ],
            ),
          ),
          
          // 内容区域
          if (!_isDrugBoxModuleCollapsed) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                children: [
                  // 检测按钮或重新检测按钮
                  if (!_hasDetected || _detectedDrugs.isEmpty)
                    _buildDetectionButton()
                  else
                    _buildRedetectionButton(),
                  
                  const SizedBox(height: 16),
                  
                  // 检测状态显示
                  if (_isDrugBoxLoading) _buildDetectionLoading(),
                  
                  // 检测结果显示
                  if (_hasDetected && !_isDrugBoxLoading) _buildDetectionResult(),
                  
                  // AI药品说明书
                  if (_drugManualContent.isNotEmpty) _buildDrugManual(),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDetectionButton() {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed: _isDrugBoxLoading ? null : _queryDrugBoxStatus,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.green[600],
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 2,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.medical_services, size: 20),
            const SizedBox(width: 8),
            Text(
              _isDrugBoxLoading ? '检测中...' : '开始检测',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRedetectionButton() {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed: _isDrugBoxLoading ? null : () {
          setState(() {
            _detectedDrugs.clear();
            _drugManualContent = '';
            _drugManualStreamingContent = '';
            _hasDetected = false;
          });
          _queryDrugBoxStatus();
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.orange[600],
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 2,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.refresh, size: 20),
            const SizedBox(width: 8),
            Text(
              _isDrugBoxLoading ? '检测中...' : '重新检测',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetectionLoading() {
    return Container(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Colors.green),
          ),
          const SizedBox(height: 12),
          Text(
            '正在检测药盒中的药品...',
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetectionResult() {
    if (_detectedDrugs.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(
              Icons.medication,
              size: 48,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 12),
            Text(
              '未检测到药品',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '请确保药盒中有药品并重新检测',
              style: TextStyle(
                color: Colors.grey[500],
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.green[50],
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.green[200]!),
          ),
          child: Row(
            children: [
              Icon(Icons.check_circle, color: Colors.green[600], size: 20),
              const SizedBox(width: 8),
              Text(
                '检测到 ${_detectedDrugs.length} 种药品',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Colors.green[700],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 1.2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: _detectedDrugs.length,
          itemBuilder: (context, index) {
            final drugName = _detectedDrugs[index];
            final imagePath = 'assets/ai/${drugName}.jpg';
            final chineseName = _drugNameTranslations[drugName] ?? drugName;
            
            return Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green[200]!),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(12),
                      ),
                      child: Image.asset(
                        imagePath,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            color: Colors.grey[100],
                            child: Icon(
                              Icons.medication,
                              size: 40,
                              color: Colors.grey[400],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      chineseName,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Colors.black87,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildDrugManual() {
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.purple[50]!,
            Colors.pink[50]!,
          ],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.purple[200]!,
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Colors.purple, Colors.pink],
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.description,
                  color: Colors.white,
                  size: 16,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'AI药品说明书',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.purple,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Markdown(
            data: _drugManualContent,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            styleSheet: MarkdownStyleSheet(
              h1: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.purple[700],
                height: 1.3,
              ),
              h2: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.purple[600],
                height: 1.3,
              ),
              h3: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: Colors.purple[500],
                height: 1.3,
              ),
              p: TextStyle(
                fontSize: 14,
                color: Colors.grey[800],
                height: 1.5,
              ),
              listBullet: TextStyle(
                fontSize: 14,
                color: Colors.purple[400],
                height: 1.5,
              ),
              strong: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.purple[700],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 构建用药疑问提示框
  Widget _buildQuestionPrompt() {
    return Container(
      margin: const EdgeInsets.only(top: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.orange[50],
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.orange[200]!),
      ),
      child: Row(
        children: [
          Icon(Icons.help_outline, color: Colors.orange[700]),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              '还有用药疑问？',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.black87,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const AIChatPage()),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange[400],
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('继续提问'),
          ),
        ],
      ),
    );
  }

  // 加载历史记录
  Future<void> _loadHistoryRecords() async {
    final prefs = await SharedPreferences.getInstance();
    final historyString = prefs.getString('ai_recognize_history') ?? '[]';
    final List<dynamic> historyList = jsonDecode(historyString);
    setState(() {
      _historyRecords = historyList.map((item) => Map<String, String>.from(item)).toList();
    });
  }

  // 保存到历史记录
  Future<void> _saveToHistory() async {
    if (_ocrResult.isEmpty || _aiSummary.isEmpty) return;
    
    final record = {
      'ocrResult': _ocrResult,
      'aiSummary': _aiSummary,
      'timestamp': DateTime.now().toIso8601String(),
    };
    
    setState(() {
      _historyRecords.insert(0, record);
      // 最多保存5条记录
      if (_historyRecords.length > 5) {
        _historyRecords = _historyRecords.take(5).toList();
      }
    });
    
    // 持久化保存
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('ai_recognize_history', jsonEncode(_historyRecords));
  }

  // 删除历史记录
  Future<void> _deleteHistoryRecord(int index) async {
    setState(() {
      _historyRecords.removeAt(index);
    });
    
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('ai_recognize_history', jsonEncode(_historyRecords));
  }

  // 显示历史记录对话框
  void _showHistoryDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      isScrollControlled: true,
      builder: (context) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.history, color: Colors.black87),
                    const SizedBox(width: 8),
                    const Text(
                      '历史记录',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: _historyRecords.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(32),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.history_outlined,
                              size: 64,
                              color: Colors.grey,
                            ),
                            SizedBox(height: 16),
                            Text(
                              '暂无历史记录',
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: _historyRecords.length,
                        itemBuilder: (context, index) {
                          final record = _historyRecords[index];
                          final timestamp = DateTime.parse(record['timestamp']!);
                          return Container(
                            margin: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.grey[50],
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey[200]!),
                            ),
                            child: ExpansionTile(
                              backgroundColor: Colors.white,
                              collapsedBackgroundColor: Colors.grey[50],
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              collapsedShape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              leading: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.purple[100],
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  Icons.auto_awesome,
                                  color: Colors.purple,
                                  size: 20,
                                ),
                              ),
                              title: Text(
                                '${timestamp.month}月${timestamp.day}日 ${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Text(
                                record['ocrResult']!.length > 30
                                    ? '${record['ocrResult']!.substring(0, 30)}...'
                                    : record['ocrResult']!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete_outline, color: Colors.red),
                                onPressed: () {
                                  _deleteHistoryRecord(index);
                                  Navigator.pop(context);
                                  _showHistoryDialog(); // 重新显示对话框
                                },
                              ),
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'OCR识别结果:',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.blue,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        record['ocrResult']!,
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: Colors.grey[800],
                                          height: 1.4,
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      const Text(
                                        'AI分析结果:',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.purple,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          maxHeight: 200,
                                        ),
                                        child: SingleChildScrollView(
                                          child: Markdown(
                                            data: record['aiSummary']!,
                                            shrinkWrap: true,
                                            physics: const NeverScrollableScrollPhysics(),
                                            padding: EdgeInsets.zero,
                                            styleSheet: MarkdownStyleSheet(
                                              p: TextStyle(
                                                fontSize: 14,
                                                color: Colors.grey[800],
                                                height: 1.4,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
