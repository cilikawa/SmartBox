import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:fluttertoast/fluttertoast.dart';
import 'package:permission_handler/permission_handler.dart';
import 'config/api_config.dart';
import 'tools/tencent_translate_client.dart';

class TranslationPage extends StatefulWidget {
  const TranslationPage({Key? key}) : super(key: key);

  @override
  State<TranslationPage> createState() => _TranslationPageState();
}

class _TranslationPageState extends State<TranslationPage>
    with TickerProviderStateMixin {
  final ImagePicker _picker = ImagePicker();
  final TencentTranslateClient _translateClient = TencentTranslateClient();
  
  File? _imageFile;
  ui.Image? _decodedImage;
  bool _isLoading = false;
  String _sourceLanguage = 'auto';
  String _targetLanguage = 'zh';
  ImageTranslateResult? _translateResult;
  bool _showTranslationOverlay = false;
  
  // 动画控制器
  late AnimationController _fadeAnimationController;
  late AnimationController _slideAnimationController;
  late AnimationController _scaleAnimationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _initAnimations();
  }

  void _initAnimations() {
    _fadeAnimationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeAnimationController,
      curve: Curves.easeIn,
    );

    _slideAnimationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _slideAnimationController,
      curve: Curves.easeOutCubic,
    ));

    _scaleAnimationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
  }

  @override
  void dispose() {
    _fadeAnimationController.dispose();
    _slideAnimationController.dispose();
    _scaleAnimationController.dispose();
    super.dispose();
  }

  // 获取支持的目标语言列表
  List<String> _getAvailableTargetLanguages() {
    if (_sourceLanguage == 'auto') {
      // 自动识别时，默认显示常用语言
      return ['zh', 'en', 'ja', 'ko'];
    }
    return ApiConfig.languageMatrix[_sourceLanguage] ?? ['zh', 'en'];
  }

  // 拍照或从相册选择
  Future<void> _pickImage(ImageSource source) async {
    try {
      // 申请权限
      if (source == ImageSource.camera) {
        final cameraStatus = await Permission.camera.request();
        if (!cameraStatus.isGranted) {
          Fluttertoast.showToast(msg: '需要相机权限才能拍照');
          return;
        }
      }

      final XFile? pickedFile = await _picker.pickImage(
        source: source,
        maxWidth: 1800,
        maxHeight: 1800,
        imageQuality: 85,
      );

      if (pickedFile != null) {
        setState(() {
          _imageFile = File(pickedFile.path);
          _translateResult = null;
          _showTranslationOverlay = false;
        });
        
        // 解码图片用于显示
        await _loadImage();
        
        _fadeAnimationController.reset();
        _fadeAnimationController.forward();
        
        // 自动进行翻译
        await _performTranslation();
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '获取图片失败：$e');
    }
  }

  // 加载图片
  Future<void> _loadImage() async {
    if (_imageFile == null) return;
    
    final bytes = await _imageFile!.readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    
    setState(() {
      _decodedImage = frame.image;
    });
  }

  // 执行腾讯云翻译
  Future<void> _performTranslation() async {
    if (_imageFile == null) return;

    setState(() {
      _isLoading = true;
      _translateResult = null;
    });

    try {
      // 检查API密钥配置
      if (ApiConfig.tencentSecretId.isEmpty || ApiConfig.tencentSecretKey.isEmpty) {
        setState(() {
          _isLoading = false;
        });
        Fluttertoast.showToast(msg: '⚠️ 请先配置腾讯云API密钥');
        return;
      }

      final result = await _translateClient.translateImage(
        imageFile: _imageFile!,
        sourceLanguage: _sourceLanguage,
        targetLanguage: _targetLanguage,
      );
      
      setState(() {
        _translateResult = result;
        _showTranslationOverlay = true;
      });
      
      _slideAnimationController.reset();
      _slideAnimationController.forward();
      
      if (result.records.isNotEmpty) {
        _scaleAnimationController.reset();
        _scaleAnimationController.forward();
        Fluttertoast.showToast(msg: '翻译完成，发现 ${result.records.length} 个文本区域');
      } else {
        Fluttertoast.showToast(msg: '未检测到可翻译的文本');
      }
      
    } catch (e) {
      Fluttertoast.showToast(msg: '翻译失败：$e');
      setState(() {
        _translateResult = null;
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  // 交换源语言和目标语言
  Future<void> _swapLanguages() async {
    if (_sourceLanguage == 'auto') {
      Fluttertoast.showToast(msg: '自动识别无法交换');
      return;
    }

    final temp = _sourceLanguage;
    setState(() {
      _sourceLanguage = _targetLanguage;
      _targetLanguage = temp;
    });
    
    // 如果有图片，重新翻译
    if (_imageFile != null) {
      await _performTranslation();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          '拍照翻译',
          style: TextStyle(
            color: Colors.black87,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(
              _showTranslationOverlay ? Icons.visibility_off : Icons.visibility,
              color: Colors.black87,
            ),
            onPressed: _translateResult != null ? () {
              setState(() {
                _showTranslationOverlay = !_showTranslationOverlay;
              });
            } : null,
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 语言选择栏
              _buildLanguageSelector(),
              const SizedBox(height: 20),
              
              // 图片显示区域
              _buildImageSection(),
              const SizedBox(height: 20),
              
              // 操作按钮
              if (_imageFile == null) _buildActionButtons(),
              
              // 翻译结果列表
              if (_translateResult != null && _translateResult!.records.isNotEmpty) 
                _buildTranslationResults(),
              
              // 加载指示器
              if (_isLoading) _buildLoadingIndicator(),
              
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLanguageSelector() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.blue[50]!,
            Colors.cyan[50]!,
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.blue[200]!),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              children: [
                Text(
                  '源语言',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                DropdownButton<String>(
                  value: _sourceLanguage,
                  isExpanded: true,
                  underline: Container(),
                  items: ApiConfig.supportedLanguages.entries.map((entry) {
                    return DropdownMenuItem<String>(
                      value: entry.key,
                      child: Text(
                        entry.value,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.blue,
                        ),
                      ),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        _sourceLanguage = value;
                        // 如果当前目标语言不支持，重置为默认
                        final availableTargets = _getAvailableTargetLanguages();
                        if (!availableTargets.contains(_targetLanguage)) {
                          _targetLanguage = availableTargets.first;
                        }
                      });
                    }
                  },
                ),
              ],
            ),
          ),
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Icon(
                Icons.swap_horiz,
                color: Colors.blue,
                size: 20,
              ),
            ),
            onPressed: _sourceLanguage != 'auto' ? _swapLanguages : null,
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  '目标语言',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                DropdownButton<String>(
                  value: _targetLanguage,
                  isExpanded: true,
                  underline: Container(),
                  items: _getAvailableTargetLanguages().map((langCode) {
                    return DropdownMenuItem<String>(
                      value: langCode,
                      child: Text(
                        ApiConfig.supportedLanguages[langCode] ?? langCode,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.blue,
                        ),
                      ),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        _targetLanguage = value;
                      });
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImageSection() {
    return Container(
      height: 400,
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
                  Icons.translate,
                  size: 80,
                  color: Colors.grey[400],
                ),
                const SizedBox(height: 16),
                Text(
                  '点击下方按钮拍照或选择图片进行翻译',
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 16,
                  ),
                  textAlign: TextAlign.center,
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
                      fit: BoxFit.contain,
                    ),
                    // 翻译结果覆盖层
                    if (_showTranslationOverlay && _translateResult != null)
                      _buildTranslationOverlay(),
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
                              _translateResult = null;
                              _showTranslationOverlay = false;
                              _decodedImage = null;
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

  Widget _buildTranslationOverlay() {
    if (_translateResult == null || _decodedImage == null) return Container();

    return LayoutBuilder(
      builder: (context, constraints) {
        final imageWidth = _decodedImage!.width.toDouble();
        final imageHeight = _decodedImage!.height.toDouble();
        final containerWidth = constraints.maxWidth;
        final containerHeight = constraints.maxHeight;

        // 计算缩放比例
        final scaleX = containerWidth / imageWidth;
        final scaleY = containerHeight / imageHeight;
        final scale = scaleX < scaleY ? scaleX : scaleY;

        // 计算实际显示的图片区域
        final displayWidth = imageWidth * scale;
        final displayHeight = imageHeight * scale;
        final offsetX = (containerWidth - displayWidth) / 2;
        final offsetY = (containerHeight - displayHeight) / 2;

        return Stack(
          children: _translateResult!.records.map((record) {
            // 计算文本框在显示区域中的位置
            final left = offsetX + (record.x * scale);
            final top = offsetY + (record.y * scale);
            final width = record.width * scale;
            final height = record.height * scale;

            return Positioned(
              left: left,
              top: top,
              width: width,
              height: height,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.yellow.withOpacity(0.8),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: Colors.orange, width: 1),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    record.targetText,
                    style: TextStyle(
                      fontSize: (width / record.sourceText.length * 0.8).clamp(8.0, 16.0),
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildActionButtons() {
    return Row(
      children: [
        Expanded(
          child: _buildButton(
            icon: Icons.camera_alt,
            label: '拍照翻译',
            gradient: [Colors.blue, Colors.cyan],
            onPressed: () => _pickImage(ImageSource.camera),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _buildButton(
            icon: Icons.photo_library,
            label: '相册选择',
            gradient: [Colors.green, Colors.teal],
            onPressed: () => _pickImage(ImageSource.gallery),
          ),
        ),
      ],
    );
  }

  Widget _buildButton({
    required IconData icon,
    required String label,
    required List<Color> gradient,
    required VoidCallback onPressed,
  }) {
    return Material(
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: gradient.map((c) => c.withOpacity(0.1)).toList()),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: gradient.first.withOpacity(0.3)),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: gradient),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: Colors.white, size: 24),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                style: TextStyle(
                  color: gradient.first,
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

  Widget _buildTranslationResults() {
    return SlideTransition(
      position: _slideAnimation,
      child: Container(
        margin: const EdgeInsets.only(top: 20),
        decoration: BoxDecoration(
          color: Colors.green[50],
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.green[200]!),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.translate, color: Colors.green[700]),
                  const SizedBox(width: 8),
                  Text(
                    '翻译结果 (${_translateResult!.records.length} 个文本区域)',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.green[700],
                    ),
                  ),
                  const Spacer(),
                  Switch(
                    value: _showTranslationOverlay,
                    onChanged: (value) {
                      setState(() {
                        _showTranslationOverlay = value;
                      });
                    },
                    activeColor: Colors.green,
                  ),
                ],
              ),
            ),
            ...(_translateResult!.records.asMap().entries.map((entry) {
              final index = entry.key;
              final record = entry.value;
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.green[200]!),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.green[100],
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '区域 ${index + 1}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.green[700],
                            ),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '(${record.x}, ${record.y}) ${record.width}×${record.height}',
                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '原文: ${record.sourceText}',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey[700],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '译文: ${record.targetText}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              );
            }).toList()),
            const SizedBox(height: 16),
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
                valueColor: AlwaysStoppedAnimation<Color>(Colors.blue),
              ),
              const Icon(
                Icons.translate,
                color: Colors.blue,
                size: 16,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            '正在使用腾讯云翻译图片...',
            style: TextStyle(
              color: Colors.grey[600],
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }
}