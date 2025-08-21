import 'package:flutter/material.dart';

class UserAgreementScreen extends StatelessWidget {
  const UserAgreementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(50),
        child: AppBar(
          title: const Text(
            '用户协议',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.black,
            ),
          ),
          backgroundColor: Colors.white,
          centerTitle: true,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.black),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
      ),
      body: Column(
        children: [
          // 协议内容区域
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: SingleChildScrollView(
                child: Text(
                  _getAgreementContent(),
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.6,
                    color: Colors.black87,
                  ),
                ),
              ),
            ),
          ),
          
          // 底部按钮区域
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(color: Color(0xFFE0E0E0), width: 1),
              ),
            ),
            child: Row(
              children: [
                // 不同意按钮
                Expanded(
                  child: Container(
                    height: 48,
                    margin: const EdgeInsets.only(right: 8),
                                         child: OutlinedButton(
                       onPressed: () {
                         // 不同意，返回但不传递同意标识
                         Navigator.of(context).pop({'agreed': false});
                       },
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFF4D6BFE)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      child: const Text(
                        '不同意',
                        style: TextStyle(
                          fontSize: 16,
                          color: Color(0xFF4D6BFE),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
                
                // 同意按钮
                Expanded(
                  child: Container(
                    height: 48,
                    margin: const EdgeInsets.only(left: 8),
                                         child: ElevatedButton(
                       onPressed: () {
                         // 同意协议，返回并传递同意标识
                         Navigator.of(context).pop({'agreed': true});
                       },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF4D6BFE),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                        elevation: 0,
                      ),
                      child: const Text(
                        '同意',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.white,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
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

  String _getAgreementContent() {
    return '''
"AI 药知道" 使用用户条款

修改日期：2025 年 07 月 07 日

总则

1.1 目的与依据
1.1.1 为规范 "AI 药知道"（以下简称 "本产品"）的使用行为，保护用户的合法权益，明确用户与本产品运营方（以下简称 "运营方"）之间的权利义务关系，依据《中华人民共和国网络安全法》《中华人民共和国数据安全法》《中华人民共和国个人信息保护法》等相关法律法规，制定本条款。

1.2 定义
1.2.1 "用户" 指通过合法途径注册并使用本产品的自然人、法人或其他组织。
1.2.2 "本产品" 指运营方开发的，用于提供专业详细医药方面咨询服务的人工智能产品，包括但不限于相关的网站、移动应用程序等。

1.3 适用范围
1.3.1 本条款适用于所有用户对本产品的使用行为，以及运营方为用户提供的各项服务。用户使用本产品即视为已阅读、理解并同意本条款的全部内容。

1.4 效力优先
1.4.1 若本条款与国家法律法规相冲突，应以国家法律法规为准。本条款未尽事宜，参照相关法律法规执行。

用户注册与账号管理

2.1 注册条件
2.1.1 用户需具备完全民事行为能力。无民事行为能力人或限制民事行为能力人使用本产品，需由其法定监护人代为注册并同意本条款，且法定监护人应承担相应的法律责任。
2.1.2 用户注册时应提供真实、准确、完整的信息，包括但不限于姓名、身份证号、联系方式等，如信息发生变更，应及时更新。

2.2 账号创建与使用
2.2.1 用户完成注册后，将获得唯一的账号及相应的密码。用户应妥善保管账号和密码，对通过该账号进行的所有操作承担法律责任。
2.2.2 未经运营方书面同意，用户不得将账号转让、出租、出借或授权给他人使用。

2.3 账号安全
2.3.1 用户如发现账号异常或密码泄露，应立即通知运营方，并采取相应的安全措施。运营方在接到通知后，将根据情况采取暂停账号使用等措施，但不承担因账号被盗用造成的损失。

用户权利与义务

3.1 用户权利
3.1.1 有权按照本条款的规定使用本产品提供的医药咨询服务。
3.1.2 有权对本产品的服务质量提出意见和建议。
3.1.3 在符合本条款及相关法律法规的前提下，有权要求运营方对其个人信息进行查询、更正或删除。

3.2 用户义务
3.2.1 应遵守本条款及运营方发布的其他相关规则，不得利用本产品从事任何违法违规活动。
3.2.2 应保证所提供的信息真实、准确、完整，不得提供虚假信息或冒用他人信息。
3.2.3 不得干扰本产品的正常运行，不得对本产品进行任何形式的攻击、破坏或非法侵入。
3.2.4 不得利用本产品传播含有淫秽、色情、暴力、恐怖、赌博、反动等违法或不良信息。
3.2.5 不得使用本产品的 AI 功能生成任何违法、反动、暴力、色情等内容，一经发现，运营方有权立即封禁其 AI 功能使用权限，并保留追究其法律责任的权利。

AI 服务内容与限制

4.1 服务内容
4.1.1 本产品提供的医药咨询服务包括但不限于药品信息查询、用药指导建议、疾病症状分析等，但该服务仅为参考，不构成医疗诊断、治疗建议或处方。
4.1.2 运营方将尽力保证服务内容的准确性和及时性，但不对服务内容的绝对正确性、完整性作出承诺。

4.2 服务限制
4.2.1 用户不得将本产品提供的咨询服务用于商业用途，未经运营方书面许可，不得复制、传播、出售本产品的服务内容。
4.2.2 本产品的服务仅针对一般的医药信息咨询，对于特殊病例、紧急情况等，用户应及时寻求专业医疗机构的帮助。

知识产权

5.1 运营方对本产品拥有全部知识产权，包括但不限于著作权、专利权、商标权、商业秘密等。
5.2 用户在使用本产品过程中产生的内容，如用户提问、评论等，其知识产权归用户所有，但用户授予运营方免费、非独家、可转授权的使用权，包括但不限于对该内容进行存储、展示、传播等。
5.3 用户不得侵犯运营方或第三方的知识产权，不得使用本产品从事任何侵犯他人知识产权的行为。

个人信息保护

6.1 运营方将按照《中华人民共和国个人信息保护法》等相关法律法规的规定，对用户的个人信息进行收集、存储、使用、处理和保护。
6.2 运营方收集用户个人信息的范围和方式将在隐私政策中明确说明，用户同意运营方按照隐私政策处理其个人信息。
6.3 运营方将采取合理的安全措施保护用户的个人信息，防止信息泄露、丢失或被篡改。
6.4 未经用户同意，运营方不得向第三方披露用户的个人信息，法律法规另有规定的除外。

免责条款

7.1 因不可抗力（如地震、火灾、战争、黑客攻击等）导致本产品无法正常提供服务的，运营方不承担责任，但应及时通知用户并采取相应的补救措施。
7.2 由于用户自身原因（如账号密码泄露、信息提供错误等）导致的损失，运营方不承担责任。
7.3 本产品提供的咨询服务仅为参考，用户因依据该服务内容采取行动而造成的任何损失，运营方不承担责任，用户应自行承担相应风险。
7.4 对于第三方通过本产品发布的信息或提供的服务，运营方不承担审核责任，用户因使用该信息或服务造成的损失，运营方不承担责任。

条款的修改与终止

8.1 运营方有权根据法律法规的变化或业务发展需要，对本条款进行修改。修改后的条款将在本产品上公示，公示之日起生效。用户如继续使用本产品，视为同意修改后的条款。
8.2 如用户违反本条款或相关法律法规，运营方有权暂停或终止对该用户提供服务，并保留追究其法律责任的权利。
8.3 运营方如因业务调整等原因需要终止本产品的服务，应提前在本产品上公告，公告期限不少于 30 日，并对用户的合法权益作出合理安排。

法律责任

9.1 用户违反本条款的规定，给运营方或第三方造成损失的，应承担相应的赔偿责任。
9.2 运营方违反本条款的规定，给用户造成损失的，应承担相应的赔偿责任，但赔偿范围不超过用户已支付的服务费用（如有）。
9.3 因本条款引起的或与本条款有关的争议，双方应首先通过友好协商解决；协商不成的，任何一方均有权向运营方所在地有管辖权的人民法院提起诉讼。

其他

10.1 本条款的任何条款被认定为无效或不可执行，不影响其他条款的效力。
10.2 运营方对本条款拥有最终解释权。
''';
  }
} 