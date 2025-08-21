/// API配置文件
class ApiConfig {
  // 腾讯云 DeepSeek API密钥
  // 获取地址：https://console.cloud.tencent.com/cam/capi
  static const String tencentSecretId = 'XXXXX';
  static const String tencentSecretKey = 'XXXXX';
  
  // 腾讯云知识引擎专用API Key（需要从控制台获取）
  // 参考：https://cloud.tencent.com/document/product/1772/115963
  static const String tencentDeepSeekApiKey = 'XXXXXXXXXXXXXXXXXX';
  
  // 腾讯云 DeepSeek API基础URL（OpenAI兼容接口）
  static const String deepseekApiUrl = 'https://api.lkeap.cloud.tencent.com/v1/chat/completions';
  
  // 模型名称（使用腾讯云的deepseek-v3模型）
  static const String deepseekModel = 'deepseek-v3';

  // ===== Tencent Cloud ASR =====
  static const int tencentAppId = XXXXXX;
  static const int tencentProjectId = 0; //保持0
  // ASR和DeepSeek使用相同的腾讯云密钥
  static const String? tencentToken = null; // 使用临时密钥时填入

  // ===== 腾讯云图片翻译支持的语言 =====
  static const Map<String, String> supportedLanguages = {
    'auto': '自动识别',
    'zh': '简体中文',
    'zh-TW': '繁体中文',
    'en': '英语',
    'ja': '日语',
    'ko': '韩语',
    'ru': '俄语',
    'fr': '法语',
    'de': '德语',
    'it': '意大利语',
    'es': '西班牙语',
    'pt': '葡萄牙语',
    'ms': '马来语',
    'th': '泰语',
    'vi': '越南语',
  };

  // 语言支持矩阵（基于腾讯云文档）
  static const Map<String, List<String>> languageMatrix = {
    'zh': ['en', 'ja', 'ko', 'ru', 'fr', 'de', 'it', 'es', 'pt', 'ms', 'th', 'vi'],
    'zh-TW': ['en', 'ja', 'ko', 'ru', 'fr', 'de', 'it', 'es', 'pt', 'ms', 'th', 'vi'],
    'en': ['zh', 'ja', 'ko', 'ru', 'fr', 'de', 'it', 'es', 'pt', 'ms', 'th', 'vi'],
    'ja': ['zh', 'en', 'ko'],
    'ko': ['zh', 'en', 'ja'],
    'ru': ['zh', 'en'],
    'fr': ['zh', 'en'],
    'de': ['zh', 'en'],
    'it': ['zh', 'en'],
    'es': ['zh', 'en'],
    'pt': ['zh', 'en'],
    'ms': ['zh', 'en'],
    'th': ['zh', 'en'],
    'vi': ['zh', 'en'],
  };
}
