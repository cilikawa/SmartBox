import 'package:flutter/material.dart';
import 'package:huawei_account/huawei_account.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'addbox.dart';
import 'home.dart';
import 'user.dart';
import 'database/database_helper.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({Key? key}) : super(key: key);

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool _isLoading = false;
  late AccountAuthService _authService;

  @override
  void initState() {
    super.initState();
    final AccountAuthParamsHelper authParamsHelper = AccountAuthParamsHelper()
      ..setProfile()
      ..setAccessToken();
    final AccountAuthParams authParams = authParamsHelper.createParams();
    _authService = AccountAuthManager.getService(authParams);
  }

  Future<void> _loginWithHuawei() async {
    setState(() {
      _isLoading = true;
    });
    try {
      final AuthAccount account = await _authService.signIn();
      if (account.displayName != null) {
        // 登录成功后立即设置用户信息
        UserInfo.userName = account.displayName;
        UserInfo.userAvatar = account.avatarUri;
        // 写入数据库
        final dbHelper = DatabaseHelper();
        final user = await dbHelper.getUser();
        bool isNewUser = true;
        if (user != null && user['displayName'] == account.displayName) {
          isNewUser = false;
          // 保持现有用户的药盒状态
          final hasBox = (user['hasBox'] as int?) == 1;
          await dbHelper.insertUser({
            'displayName': account.displayName,
            'avatarUri': account.avatarUri,
            'hasBox': hasBox ? 1 : 0,
          });
        } else {
          await dbHelper.insertUser({
            'displayName': account.displayName,
            'avatarUri': account.avatarUri,
            'hasBox': 0, // 新用户默认无药盒
          });
        }
        // 判断是否为新用户
        final medicines = await dbHelper.getMedicines();
        Fluttertoast.showToast(msg: '登录成功：${account.displayName}', gravity: ToastGravity.CENTER);
        if (isNewUser && medicines.isEmpty) {
          // 新用户弹出添加药盒页面
          final addBoxResult = await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AddBoxPage()),
          );
          if (addBoxResult == true) {
            // 扫码正确，更新数据库并进入主页
            await dbHelper.updateUserHasBox(true);
            Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(builder: (_) => const HomeScreen(hasDevice: true)),
              (route) => false,
            );
          } else if (addBoxResult == false) {
            // 用户主动返回，进入主页但未添加设备
            Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(builder: (_) => const HomeScreen(hasDevice: false)),
              (route) => false,
            );
          }
        } else {
          // 老用户直接进入主页，使用数据库中的药盒状态
          final currentUser = await dbHelper.getUser();
          final hasDevice = currentUser != null && (currentUser['hasBox'] as int?) == 1;
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => HomeScreen(hasDevice: hasDevice)),
            (route) => false,
          );
        }
        // 通知刷新（首页和我的页面）
        if (mounted) {
          setState(() {});
        }
      } else {
        Fluttertoast.showToast(msg: '登录失败', gravity: ToastGravity.CENTER);
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '登录异常: $e', gravity: ToastGravity.CENTER);
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(height: 40),
                // 头像
                Center(
                  child: Container(
                    width: 90,
                    height: 90,
                    decoration: BoxDecoration(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Image.asset(
                        'assets/icon/icon.png',
                        width: 90,
                        height: 90,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            width: 90,
                            height: 90,
                            color: Colors.grey[200],
                            child: Icon(Icons.error, size: 60, color: Colors.red),
                          );
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 36),
                const Text(
                  '欢迎登录',
                  style: TextStyle(fontSize: 36, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 40),
                if (_isLoading)
                  const CircularProgressIndicator()
                else ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 36.0),
                    child: Column(
                      children: [
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: ElevatedButton(
                            onPressed: _loginWithHuawei,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFD32F2F),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(28),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SvgPicture.asset(
                                  'assets/icon/huaweilogo.svg',
                                  width: 28,
                                  height: 28,
                                ),
                                const SizedBox(width: 10),
                                Text('华为账号登录', style: TextStyle(fontSize: 20, color: Colors.white)),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: ElevatedButton(
                            onPressed: () {
                              Fluttertoast.showToast(msg: '暂不支持', gravity: ToastGravity.CENTER);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFF2F2F2),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(28),
                              ),
                              elevation: 0,
                            ),
                            child: const Text('账号密码登录', style: TextStyle(fontSize: 20, color: Colors.black87)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
            // 底部隐私政策
            Positioned(
              left: 0,
              right: 0,
              bottom: 32,
              child: Center(
                child: Text(
                  '登录即表示您同意本软件的隐私政策',
                  style: TextStyle(fontSize: 15, color: Colors.black54),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
} 