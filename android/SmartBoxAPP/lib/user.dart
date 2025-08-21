import 'package:flutter/material.dart';
import 'aboutapp.dart';
import 'user_agreement.dart';

class UserInfo {
  static String? userName;
  static String? userAvatar;
  static void clear() {
    userName = null;
    userAvatar = null;
  }
}

class UserPage extends StatefulWidget {
  final VoidCallback onLogin;
  final VoidCallback onLogout;
  const UserPage({Key? key, required this.onLogin, required this.onLogout}) : super(key: key);

  @override
  State<UserPage> createState() => _UserPageState();
}

class _UserPageState extends State<UserPage> {
  @override
  Widget build(BuildContext context) {
    final bool isLoggedIn = UserInfo.userName != null;
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FA),
      body: Column(
        children: [
          const SizedBox(height: 60),
          GestureDetector(
            onTap: () async {
              if (!isLoggedIn) {
                widget.onLogin();
              }
            },
            child: Column(
              children: [
                CircleAvatar(
                  radius: 44,
                  backgroundColor: Colors.grey[300],
                  backgroundImage: isLoggedIn && UserInfo.userAvatar != null ? NetworkImage(UserInfo.userAvatar!) : null,
                  child: !isLoggedIn || UserInfo.userAvatar == null
                      ? const Icon(Icons.person, size: 60, color: Colors.white)
                      : null,
                ),
                const SizedBox(height: 16),
                Text(
                  isLoggedIn ? UserInfo.userName! : '点击登录',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  isLoggedIn ? '开启智能生活' : '开启智能生活',
                  style: TextStyle(fontSize: 15, color: Colors.grey[600]),
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                _buildMenuItem(Icons.help_outline, '帮助指南'),
                _buildMenuItem(Icons.elderly, '长辈模式'),
                _buildMenuItem(Icons.settings, '更多设置'),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                _buildMenuItem(Icons.feedback_outlined, '帮助与反馈'),
              ],
            ),
          ),
          const Spacer(),
          if (isLoggedIn)
            Padding(
              padding: const EdgeInsets.only(bottom: 32.0),
              child: ElevatedButton(
                onPressed: () {
                  UserInfo.clear();
                  widget.onLogout();
                  setState(() {});
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red[400],
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                  minimumSize: const Size(160, 44),
                ),
                child: const Text('退出登录', style: TextStyle(fontSize: 16, color: Colors.white)),
              ),
            ),
          // 备案号
          Padding(
            padding: const EdgeInsets.only(bottom: 12.0),
            child: Text(
              '备案号:滇ICP备2024046069号',
              style: TextStyle(
                fontSize: 15, 
                color: Colors.black,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          // 关于我们和隐私政策
          Padding(
            padding: const EdgeInsets.only(bottom: 24.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const AboutAppScreen(),
                      ),
                    );
                  },
                  child: Text(
                    '关于我们',
                    style: TextStyle(
                      fontSize: 15, 
                      color: Colors.grey[600],
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
                Text(
                  ' | ',
                  style: TextStyle(fontSize: 15, color: Colors.grey[600]),
                ),
                GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const UserAgreementScreen(),
                      ),
                    );
                  },
                  child: Text(
                    '隐私政策',
                    style: TextStyle(
                      fontSize: 15, 
                      color: Colors.grey[600],
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItem(IconData icon, String title) {
    return ListTile(
      leading: Icon(icon, color: Colors.blue[400]),
      title: Text(title, style: const TextStyle(fontSize: 16)),
      trailing: const Icon(Icons.chevron_right, color: Colors.grey),
      onTap: () {},
    );
  }
} 