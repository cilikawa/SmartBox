import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'scan.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:another_flushbar/flushbar.dart';

class AddBoxPage extends StatelessWidget {
  const AddBoxPage({Key? key}) : super(key: key);

  static const String correctCode = '4f614ee73f3e5ce0ae938edca5506290ff86e449';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () {
            Navigator.of(context).pop(false); // 返回主页，未添加设备
          },
        ),
      ),
      body: SafeArea(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Spacer(flex: 2),
            Center(
              child: SvgPicture.asset(
                'assets/icon/scantoadd.svg',
                width: 120,
                height: 120,
              ),
            ),
            const SizedBox(height: 32),
            const Text(
              '还没有添加药盒？',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
            ),
            const Spacer(flex: 3),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 36.0, vertical: 24),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),
                  ),
                  onPressed: () async {
                    // 权限申请逻辑
                    var status = await Permission.camera.status;
                    if (!status.isGranted) {
                      if (status.isDenied || status.isRestricted || status.isLimited) {
                        Flushbar(
                          title: '摄像头权限申请',
                          message: '扫码功能需要使用摄像头权限，请允许以正常使用扫码。',
                          duration: const Duration(seconds: 3),
                          flushbarPosition: FlushbarPosition.TOP,
                          backgroundColor: Colors.white,
                          titleColor: Colors.black,
                          messageColor: Colors.black,
                          borderRadius: BorderRadius.circular(8),
                          margin: const EdgeInsets.all(14),
                          icon: const Icon(Icons.camera_alt, color: Colors.lightGreenAccent),
                        ).show(context);
                      }
                      await Permission.camera.request();
                      status = await Permission.camera.status;
                      if (!status.isGranted) return;
                    }
                    try {
                      final result = await Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const ScanPage()),
                      );
                      if (result == null) return;
                      print('AddBox扫码结果: $result'); // 添加调试信息
                      if (result == correctCode) {
                        Navigator.of(context).pop(true); // 正确，返回true
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('二维码不正确，请重试')),
                        );
                      }
                    } catch (e) {
                      print('AddBox扫码异常: $e');
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('扫码异常: $e')),
                      );
                    }
                  },
                  child: const Text('立即添加', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
} 