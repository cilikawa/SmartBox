import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

class AliyunIoTClient {
  final String accessKeyId = 'xxxxxxxx';
  final String accessKeySecret = 'xxxxxxxxxxxx';
  final String endpoint = 'xxxxxxxxxxxx';
  final String version = '2018-01-20';
  final String productKey = 'xxxxxxxxxx';
  final String deviceName = 'xxxx';

  // 生成随机字符串
  String _generateNonce() {
    const chars = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = Random.secure();
    return List.generate(30, (index) => chars[random.nextInt(chars.length)]).join();
  }

  // 获取当前UTC时间
  String _getTimestamp() {
    final now = DateTime.now().toUtc();
    return now.toIso8601String().replaceAll('.000Z', 'Z');
  }

  // URL编码
  String _percentEncode(String str) {
    return Uri.encodeComponent(str)
        .replaceAll('+', '%20')
        .replaceAll('*', '%2A')
        .replaceAll('%7E', '~');
  }

  // 计算签名
  String _calculateSignature(String stringToSign) {
    final key = utf8.encode('$accessKeySecret&');
    final bytes = utf8.encode(stringToSign);
    final hmacSha1 = Hmac(sha1, key);
    final digest = hmacSha1.convert(bytes);
    return base64.encode(digest.bytes);
  }

  Future<void> queryDeviceProperty() async {
    // 1. 准备参数
    final params = {
      'Action': 'SetDeviceProperty',
      'Version': version,
      'Format': 'JSON',
      'AccessKeyId': accessKeyId,
      'SignatureNonce': _generateNonce(),
      'Timestamp': _getTimestamp(),
      'ProductKey': productKey,
      'DeviceName': deviceName,
      'Items': '{"key3": 20}',
      'Qos': '0',
      'SignatureMethod': 'HMAC-SHA1',
      'SignatureVersion': '1.0',
    };

    // 2. 按字典序排序参数
    final sortedParams = Map.fromEntries(
      params.entries.toList()..sort((a, b) => a.key.compareTo(b.key))
    );

    // 3. 构造规范化的请求字符串
    final canonicalizedQueryString = sortedParams.entries
        .map((e) => '${_percentEncode(e.key)}=${_percentEncode(e.value)}')
        .join('&');

    // 4. 构造签名字符串
    final stringToSign = 'GET&${_percentEncode('/')}&${_percentEncode(canonicalizedQueryString)}';

    // 5. 计算签名
    final signature = _calculateSignature(stringToSign);
    sortedParams['Signature'] = signature;

    // 6. 构造最终URL
    final queryString = sortedParams.entries
        .map((e) => '${_percentEncode(e.key)}=${_percentEncode(e.value)}')
        .join('&');
    final url = 'http://$endpoint/?$queryString';

    try {
      // 7. 发送请求
      final response = await http.get(Uri.parse(url));
      
      // 8. 打印响应结果
      print('状态码: ${response.statusCode}');
      print('响应内容: ${response.body}');
    } catch (e) {
      print('请求发生错误: $e');
    }
  }
}

void main() async {
  final client = AliyunIoTClient();
  await client.queryDeviceProperty();
}