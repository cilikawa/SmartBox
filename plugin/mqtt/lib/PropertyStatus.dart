import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:crypto/crypto.dart';

class AliyunIotService {
  final String _accessKeyId = 'LTAI5tQvKTcU1mtRusTgYkNh';
  final String _accessKeySecret = '87Ula8Rm8WUj2A86JdppCsIZvUcp4r';
  final String _regionId = 'cn-shanghai';
  final String _endpoint = 'https://iot.cn-shanghai.aliyuncs.com';
  final String _apiVersion = '2018-01-20';

  AliyunIotService({
    required String accessKeyId,
    required String accessKeySecret,
  })  : _accessKeyId = accessKeyId,
        _accessKeySecret = accessKeySecret;

  Future<Map<String, dynamic>> setDeviceProperty({
    required String productKey,
    required String deviceName,
    required Map<String, dynamic> properties,
    String? iotInstanceId,
  }) async {
    try {
      
      final Map<String, String> commonParams = _generateCommonParams();
    
      final Map<String, String> apiParams = {
        'Action': 'SetDeviceProperty',
        'ProductKey': productKey,
        'DeviceName': deviceName,
        'Items': json.encode(properties),
        if (iotInstanceId != null && iotInstanceId.isNotEmpty)
          'IotInstanceId': iotInstanceId,
      };
      
      final Map<String, String> allParams = {...commonParams, ...apiParams};
      
      final String signature = _generateSignature(allParams);
      allParams['Signature'] = signature;
      
      final String queryString = _buildQueryString(allParams);
      final String requestUrl = '$_endpoint?$queryString';
      
      // 发送请求
      final response = await http.post(
        Uri.parse(requestUrl),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      );
      
      // 处理响应
      if (response.statusCode == 200) {
        final Map<String, dynamic> result = json.decode(response.body);
        if (result['Success'] == true) {
          return {
            'success': true,
            'data': result,
          };
        } else {
          return {
            'success': false,
            'errorCode': result['Code'],
            'errorMessage': result['ErrorMessage'],
          };
        }
      } else {
        return {
          'success': false,
          'errorCode': 'HTTP_ERROR',
          'errorMessage': 'HTTP 失败,code: ${response.statusCode}',
        };
      }
    } catch (e) {
      if (kDebugMode) {
        print('设置设备属性异常: $e');
      }
      return {
        'success': false,
        'errorCode': 'EXCEPTION',
        'errorMessage': '发生异常: $e',
      };
    }
  }

  
  Map<String, String> _generateCommonParams() {
    final DateTime now = DateTime.now().toUtc();
    final String timestamp = now.toIso8601String().replaceAll('Z', '');
    
    return {
      'Format': 'JSON',
      'Version': _apiVersion,
      'SignatureMethod': 'HMAC-SHA1',
      'SignatureVersion': '1.0',
      'AccessKeyId': _accessKeyId,
      'Timestamp': timestamp,
      'SignatureNonce': DateTime.now().millisecondsSinceEpoch.toString(),
    };
  }

  // 生成签名
  String _generateSignature(Map<String, String> params) {
    // 按字典序排序参数
    final sortedParams = Map.fromEntries(
      params.entries.toList()..sort((a, b) => a.key.compareTo(b.key))
    );
    
    // 构建规范化查询字符串
    final String queryString = sortedParams.entries
      .map((e) => '${_percentEncode(e.key)}=${_percentEncode(e.value)}')
      .join('&');
    
    // 构建待签字符串
    final String stringToSign = 'POST&${_percentEncode('/')}&${_percentEncode(queryString)}';
    
    // 生成HMAC-SHA1签名
    final List<int> keyBytes = utf8.encode('$_accessKeySecret&');
    final List<int> dataBytes = utf8.encode(stringToSign);
    final hmac = Hmac(sha1, keyBytes);
    final digest = hmac.convert(dataBytes);
    
    // Base64编码
    return base64Encode(digest.bytes);
  }

  // 构建查询字符串
  String _buildQueryString(Map<String, String> params) {
    return params.entries
      .map((e) => '${_percentEncode(e.key)}=${_percentEncode(e.value)}')
      .join('&');
  }

  // URL编码
  String _percentEncode(String value) {
    return Uri.encodeComponent(value)
      .replaceAll('+', '%20')
      .replaceAll('*', '%2A')
      .replaceAll('%7E', '~');
  }
}    