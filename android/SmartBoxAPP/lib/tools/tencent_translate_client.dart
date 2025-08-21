import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import '../config/api_config.dart';

/// 图片翻译结果
class ImageTranslateResult {
  final String sessionUuid;
  final String source;
  final String target;
  final List<TranslateRecord> records;

  ImageTranslateResult({
    required this.sessionUuid,
    required this.source,
    required this.target,
    required this.records,
  });

  factory ImageTranslateResult.fromJson(Map<String, dynamic> json) {
    final imageRecord = json['ImageRecord'];
    List<TranslateRecord> records = [];
    
    if (imageRecord != null && imageRecord['Value'] != null) {
      final valueList = imageRecord['Value'] as List;
      records = valueList.map((item) => TranslateRecord.fromJson(item)).toList();
    }

    return ImageTranslateResult(
      sessionUuid: json['SessionUuid'] ?? '',
      source: json['Source'] ?? '',
      target: json['Target'] ?? '',
      records: records,
    );
  }
}

/// 翻译记录
class TranslateRecord {
  final String sourceText;
  final String targetText;
  final int x;
  final int y;
  final int width;
  final int height;

  TranslateRecord({
    required this.sourceText,
    required this.targetText,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  factory TranslateRecord.fromJson(Map<String, dynamic> json) {
    return TranslateRecord(
      sourceText: json['SourceText'] ?? '',
      targetText: json['TargetText'] ?? '',
      x: json['X'] ?? 0,
      y: json['Y'] ?? 0,
      width: json['W'] ?? 0,
      height: json['H'] ?? 0,
    );
  }
}

/// 腾讯云图片翻译客户端
/// 参考文档：https://cloud.tencent.com/document/api/551/17232
class TencentTranslateClient {
  TencentTranslateClient({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;
  static const String _endpoint = 'tmt.tencentcloudapi.com';
  static const String _service = 'tmt';
  static const String _version = '2018-03-21';
  static const String _action = 'ImageTranslate';
  static const String _region = 'ap-beijing';

  /// 图片翻译
  /// [imageFile] 图片文件
  /// [sourceLanguage] 源语言代码
  /// [targetLanguage] 目标语言代码
  Future<ImageTranslateResult> translateImage({
    required File imageFile,
    required String sourceLanguage,
    required String targetLanguage,
  }) async {
    try {
      // 读取图片并转为Base64
      final imageBytes = await imageFile.readAsBytes();
      final base64Image = base64Encode(imageBytes);
      
      // 生成唯一的会话ID
      final sessionUuid = 'session-${DateTime.now().millisecondsSinceEpoch}';
      
      // 构建请求参数
      final params = {
        'SessionUuid': sessionUuid,
        'Scene': 'doc',
        'Data': base64Image,
        'Source': sourceLanguage,
        'Target': targetLanguage,
        'ProjectId': 0,
      };

      // 发送请求
      final response = await _sendRequest(params);
      
      if (response['Response'] != null) {
        return ImageTranslateResult.fromJson(response['Response']);
      } else {
        throw Exception('Invalid response format');
      }
    } catch (e) {
      throw Exception('图片翻译失败: $e');
    }
  }

  /// 发送腾讯云API请求
  Future<Map<String, dynamic>> _sendRequest(Map<String, dynamic> params) async {
    // 生成时间戳
    final timestamp = (DateTime.now().millisecondsSinceEpoch / 1000).floor();
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000).toUtc();
    final dateStr = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    
    // 构建请求体
    final payload = jsonEncode(params);
    
    // 计算签名
    final authorization = _calculateSignature(
      payload: payload,
      timestamp: timestamp,
      date: dateStr,
    );

    final response = await _dio.post(
      'https://$_endpoint',
      data: payload,
      options: Options(
        headers: {
          'Authorization': authorization,
          'Content-Type': 'application/json; charset=utf-8',
          'Host': _endpoint,
          'X-TC-Action': _action,
          'X-TC-Timestamp': timestamp.toString(),
          'X-TC-Version': _version,
          'X-TC-Region': _region,
        },
      ),
    );

    if (response.statusCode == 200) {
      return response.data;
    } else {
      throw Exception('API请求失败: ${response.statusCode}');
    }
  }

  /// 计算腾讯云API签名
  String _calculateSignature({
    required String payload,
    required int timestamp,
    required String date,
  }) {
    // Step 1: 拼接规范请求串
    final canonicalRequest = [
      'POST',
      '/',
      '',
      'content-type:application/json; charset=utf-8',
      'host:$_endpoint',
      '',
      'content-type;host',
      sha256.convert(utf8.encode(payload)).toString(),
    ].join('\n');

    // Step 2: 拼接待签名字符串
    final credentialScope = '$date/$_service/tc3_request';
    final stringToSign = [
      'TC3-HMAC-SHA256',
      timestamp.toString(),
      credentialScope,
      sha256.convert(utf8.encode(canonicalRequest)).toString(),
    ].join('\n');

    // Step 3: 计算签名
    final secretDate = _hmacSha256(utf8.encode('TC3${ApiConfig.tencentSecretKey}'), utf8.encode(date));
    final secretService = _hmacSha256(secretDate, utf8.encode(_service));
    final secretSigning = _hmacSha256(secretService, utf8.encode('tc3_request'));
    final signature = _hmacSha256(secretSigning, utf8.encode(stringToSign));

    // Step 4: 拼接 Authorization
    return 'TC3-HMAC-SHA256 '
        'Credential=${ApiConfig.tencentSecretId}/$credentialScope, '
        'SignedHeaders=content-type;host, '
        'Signature=${_bytesToHex(signature)}';
  }

  /// HMAC-SHA256
  List<int> _hmacSha256(List<int> key, List<int> data) {
    final hmac = Hmac(sha256, key);
    return hmac.convert(data).bytes;
  }

  /// 字节数组转十六进制字符串
  String _bytesToHex(List<int> bytes) {
    return bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  }
}
