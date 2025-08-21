import 'package:flutter/material.dart';

class BoxDisabledScreen extends StatelessWidget {
  const BoxDisabledScreen({Key? key}) : super(key: key);
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: const [
          Icon(Icons.lock_outline, size: 60, color: Colors.grey),
          SizedBox(height: 20),
          Text('请先登录后使用药盒功能', style: TextStyle(fontSize: 20, color: Colors.grey)),
        ],
      ),
    );
  }
}



class MessagesScreen extends StatelessWidget {
  const MessagesScreen({Key? key}) : super(key: key);
  @override
  Widget build(BuildContext context) {
    return const Center(child: Text('消息页面，待实现', style: TextStyle(fontSize: 22, color: Colors.grey)));
  }
} 