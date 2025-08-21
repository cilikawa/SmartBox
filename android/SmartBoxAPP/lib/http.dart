import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart';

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

  // 查询设备属性，增加进度回调
  Future<Map<String, dynamic>> QueryDevicePropertyStatus({void Function(int currentPage, int? totalPage)? onProgress}) async {
    List<Map<String, dynamic>> allIdValueList = [];
    String nextPageToken = '';
    int page = 0;
    int? totalPage;
    
    do {
      page++;
      if (onProgress != null) {
        onProgress(page, totalPage);
      }
      final params = {
        'Action': 'QueryDevicePropertyStatus',
        'Version': version,
        'Format': 'JSON',
        'AccessKeyId': accessKeyId,
        'SignatureNonce': _generateNonce(),
        'Timestamp': _getTimestamp(),
        'ProductKey': productKey,
        'DeviceName': deviceName,
        'Asc': '1',
        'PageSize': '10',
        'SignatureMethod': 'HMAC-SHA1',
        'SignatureVersion': '1.0',
      };
      if (nextPageToken.isNotEmpty) {
        params['NextPageToken'] = nextPageToken;
      }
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
          final list = jsonMap['Data']?['List']?['PropertyStatusInfo'] as List<dynamic>? ?? [];
          final currentPageIdValueList = list.map<Map<String, dynamic>>((item) {
            return {
              'Identifier': item['Identifier'],
              'Value': item['Value'].toString(),
            };
          }).toList();
          allIdValueList.addAll(currentPageIdValueList);
          nextPageToken = jsonMap['Data']?['NextPageToken'] as String? ?? '';
          // 如果有总页数信息，可以在此处解析并赋值totalPage
          // totalPage = ...
        }
      } catch (e) {
        print('请求发生错误: $e');
        break;
      }
    } while (nextPageToken.isNotEmpty);
    return {
      'raw': json.encode({'Data': {'List': {'PropertyStatusInfo': allIdValueList}}}),
    };
  }
  
  // 设置设备属性
  Future<bool> setDeviceProperty({required String key, required var value}) async {
    final params = {
      'Action': 'SetDeviceProperty',
      'Version': version,
      'Format': 'JSON',
      'AccessKeyId': accessKeyId,
      'SignatureNonce': _generateNonce(),
      'Timestamp': _getTimestamp(),
      'ProductKey': productKey,
      'DeviceName': deviceName,
      'Qos': '1',
      'Items': json.encode({key: value}),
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
      return response.statusCode == 200;
    } catch (e) {
      print('请求发生错误: $e');
      return false;
    }
  }

  //设备连接时发送一次数据
  Future<bool> initializeDeviceProperties() async {
    final result = await QueryDevicePropertyStatus();
    final rawJson = result['raw'] as String;
    final Map<String, dynamic> rawMap = json.decode(rawJson);
    final List<dynamic> propertyList = rawMap['Data']?['List']?['PropertyStatusInfo'] ?? [];
    final Map<String, dynamic> items = {};
    for (var item in propertyList) {
      final key = item['Identifier'];
      final value = item['Value'];
      
      // 处理数值类型属性
      try {
        final intValue = int.tryParse(value.toString());
        if (intValue != null) {
          items[key] = intValue;
        } else {
          // 处理字符串类型属性（如name0-name3）
          items[key] = value.toString();
        }
      } catch (_) {
        // 如果解析失败，直接使用原始值
        items[key] = value.toString();
      }
    }

    final params = {
      'Action': 'SetDeviceProperty',
      'Version': version,
      'Format': 'JSON',
      'AccessKeyId': accessKeyId,
      'SignatureNonce': _generateNonce(),
      'Timestamp': _getTimestamp(),
      'ProductKey': productKey,
      'DeviceName': deviceName,
      'Qos': '0',
      'Items': json.encode(items),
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
      return response.statusCode == 200;
    } catch (e) {
      print('初始化设备属性发生错误: $e');
      return false;
    }
  }

  // 上传药品剂量函数
  Future<bool> uploadMedicineDose(int dose, int medicineIndex) async {
    final keyName = 'k$medicineIndex';
    
    final params = {
      'Action': 'SetDeviceProperty',
      'Version': version,
      'Format': 'JSON',
      'AccessKeyId': accessKeyId,
      'SignatureNonce': _generateNonce(),
      'Timestamp': _getTimestamp(),
      'ProductKey': productKey,
      'DeviceName': deviceName,
      'Qos': '1',
      'Items': json.encode({keyName: dose}),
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
      return response.statusCode == 200;
    } catch (e) {
      print('上传药品剂量发生错误: $e');
      return false;
    }
  }

  // 查询药品剂量函数 - 根据药品索引查询对应的k值
  Future<int?> queryMedicineDose(int medicineIndex) async {
    final keyName = 'k$medicineIndex'; // 根据药品索引确定k名称 (k0, k1, k2, k3)
    final params = {
      'Action': 'QueryDevicePropertyStatus',
      'Version': version,
      'Format': 'JSON',
      'AccessKeyId': accessKeyId,
      'SignatureNonce': _generateNonce(),
      'Timestamp': _getTimestamp(),
      'ProductKey': productKey,
      'DeviceName': deviceName,
      'Asc': '1',
      'PageSize': '10',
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
        final list = jsonMap['Data']?['List']?['PropertyStatusInfo'] as List<dynamic>? ?? [];
        
        for (var item in list) {
          if (item['Identifier'] == keyName) {
            final value = item['Value'];
            return int.tryParse(value.toString());
          }
        }
      }
      return null;
    } catch (e) {
      print('查询药品剂量发生错误: $e');
      return null;
    }
  }

  // 一次性设置多个设备属性，Items 支持多个 key-value
  Future<bool> setDevicePropertiesV2(Map<String, dynamic> items) async {
    final params = {
      'Action': 'SetDeviceProperty',
      'Version': version,
      'Format': 'JSON',
      'AccessKeyId': accessKeyId,
      'SignatureNonce': _generateNonce(),
      'Timestamp': _getTimestamp(),
      'ProductKey': productKey,
      'DeviceName': deviceName,
      'Qos': '1',
      'Items': json.encode(items),
      'SignatureMethod': 'HMAC-SHA1',
      'SignatureVersion': '1.0',
    };

    final sortedParams = Map.fromEntries(
      params.entries.toList()..sort((a, b) => a.key.compareTo(b.key))
    );

    final canonicalizedQueryString = sortedParams.entries
        .map((e) => '${_percentEncode(e.key)}=${_percentEncode(e.value)}')
        .join('&');

    final stringToSign = 'POST&%2F&${_percentEncode(canonicalizedQueryString)}';
    final signature = _calculateSignature(stringToSign);
    sortedParams['Signature'] = signature;

    final url = 'http://$endpoint/';
    try {
      final response = await http.post(
        Uri.parse(url),
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: sortedParams.map((k, v) => MapEntry(k, v.toString())),
      );
      print('POST发送内容: $sortedParams');
      print('POST响应内容: ${response.body}');
      return response.statusCode == 200;
    } catch (e) {
      print('请求发生错误: $e');
      return false;
    }
  }
}

// 调试专用
void main() async {
  //查询数据
  final client = AliyunIoTClient();
  final result = await client.QueryDevicePropertyStatus();
  print('QueryDevicePropertyStatus 返回信息:');
  print(result);
  
}