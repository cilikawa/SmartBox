import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

class AliyunIoTClient {
  final String accessKeyId = 'xxxxxxxxxxxxx';
  final String accessKeySecret = 'xxxxxxxxxxx';
  final String endpoint = 'xxxxxxxxx';
  final String version = '2018-01-20';
  final String productKey = 'xxxxxxx';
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

  Future<Map<String, dynamic>> getDeviceStatus() async {
    final params = {
      'Action': 'GetDeviceStatus',
      'Version': version,
      'Format': 'JSON',
      'AccessKeyId': accessKeyId,
      'SignatureNonce': _generateNonce(),
      'Timestamp': _getTimestamp(),
      'ProductKey': productKey,
      'DeviceName': deviceName,
      'SignatureMethod': 'HMAC-SHA1',
      'SignatureVersion': '1.0',
    };

    final sortedParams = Map.fromEntries(
      params.entries.toList()..sort((a, b) => a.key.compareTo(b.key))
    );

    final canonicalizedQueryString = sortedParams.entries
        .map((e) => '${_percentEncode(e.key)}=${_percentEncode(e.value)}')
        .join('&');

    final stringToSign = 'GET&${_percentEncode('/')}&${_percentEncode(canonicalizedQueryString)}';
    final signature = _calculateSignature(stringToSign);
    sortedParams['Signature'] = signature;

    final queryString = sortedParams.entries
        .map((e) => '${_percentEncode(e.key)}=${_percentEncode(e.value)}')
        .join('&');
    final url = 'http://$endpoint/?$queryString';

    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        final jsonMap = json.decode(response.body);
        return jsonMap;
      }
    } catch (e) {
      print('请求发生错误: $e');
    }
    return {};
  }

  Future<String> getDeviceStatusValue() async {
    final result = await getDeviceStatus();
    return result['Data']?['Status'] ?? 'UNKNOWN';
  }
}

// 调试专用
void main() async {
  final client = AliyunIoTClient();
  final result = await client.getDeviceStatus();
  print('设备状态返回结果：');
  print(json.encode(result));
} 