import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';

Future<http.Response> createAlbum(String title) {
  return http.get(
    Uri.parse('http://iot.cn-shanghai.aliyuncs.com/?Action=JSON&Version=2018-01-20'),
    headers: <String, String>{
      'Content-Type': 'application/json; charset=UTF-8',
    },
    body: jsonEncode(<String, String>{'title': title}),
  );
}
