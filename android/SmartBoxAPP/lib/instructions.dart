import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:flutter/services.dart';

class InstructionsPage extends StatefulWidget {
  const InstructionsPage({super.key});

  @override
  State<InstructionsPage> createState() => _InstructionsPageState();
}

class DrugInstruction {
  final String name;
  final String content;
  final String description;

  DrugInstruction({
    required this.name,
    required this.content,
    required this.description,
  });
}

class _InstructionsPageState extends State<InstructionsPage> {
  final TextEditingController _searchController = TextEditingController();
  bool _isSearching = false;
  bool _showingLocalInstruction = false;
  WebViewController? _webViewController;
  String _selectedInstructionContent = '';
  String _selectedInstructionTitle = '';

  // 预制的说明书数据
  final List<DrugInstruction> _presetInstructions = [
    DrugInstruction(
      name: '布洛芬片',
      description: '缓解疼痛和发热',
      content: '''【药品名称】通用名称：布洛芬片
英文名称：Ibuprofen Tablets
汉语拼音：Buluofen Pian

【成份】布洛芬

【性状】本品为白色圆形薄膜衣片，除去包衣后显白色；稍有特异臭，几乎无味。

【适应症】用于缓解轻至中度疼痛如头痛、关节痛、偏头痛、牙痛、肌肉痛、神经痛、痛经。也用于普通感冒或流行性感冒引起的发热。

【用法用量】口服。12岁以上儿童及成人一次2片，若持续疼痛或发热，可间隔4～6小时重复用药1次，24小时不超过4次。儿童用量见下表：
年龄（岁）1-3,体重（公斤）10-15,一次用量（片）1/2,次数若持续疼痛或发热，可间隔
年龄（岁）4-6,体重（公斤）16-21,一次用量（片）1,次数4～6小时重复用药1次，24
年龄（岁）7-9,体重（公斤）22-27,一次用量（片）1.5,次数小时不超过4次。
年龄（岁）10-12,体重（公斤）8-32,一次用量（片）2''',
    ),
    DrugInstruction(
      name: '阿司匹林肠溶片',
      description: '抗血小板聚集',
      content: '''【药品名称】通用名称：阿司匹林肠溶片
商品名称：拜阿司匹灵

【适应症】抑制下述情况时的血小板粘附和聚集：不稳定性心绞痛（冠状动脉血流障碍所至的心脏疼痛）；急性心肌梗塞；预防心肌梗塞复发；动脉血管的手术后；动脉外科手术或介入手术后，如主动脉冠状动脉静搭桥术，PTCA）；预防大脑一过性的血流减少（TIA：短暂性脑缺血发作）和已有前驱症状，如面部或手臂肌肉一过性瘫痪或一过性失明）后预防脑梗塞。

【用法用量】本品宜在饭后用温水送服，不可空腹服用。治疗急性心肌梗塞时，第1片药应捣碎或嚼碎后服用。主动脉冠状动脉静脉搭桥术(ACVB)后，开始使用本品最佳时间为术后24小时。

服药剂量和次数：
- 不稳定性心绞痛：每天乙酸水杨酸的剂量为75-300 mg，建议每日100 mg(相当于每天1片)
- 急性心肌梗塞：每天乙酸水杨酸的剂量为100-160 mg，建议每日100 mg(相当于每天1片)
- 预防心肌梗塞复发：建议每天乙酸水杨酸的剂量为300 mg(相当于每天3片)

阿司匹肠溶片应长期使用，使用期限根据临床情况而定。''',
    ),
    DrugInstruction(
      name: '复方醋酸地塞米松乳膏',
      description: '皮肤炎症治疗',
      content: '''【药品名称】通用名称：复方醋酸地塞米松乳膏
商品名称：999皮炎平
英文名称：Compound Dexamethasone Acetate Cream

【成份】醋酸地塞米松，樟脑，薄荷。

【性状】白色乳膏，有樟脑的特异芳香。

【适应症】用于局限性瘙痒症、神经性皮炎、接触性皮炎、脂溢性皮炎以及慢性湿疹。

【用法用量】外用。一日1～2次，取少量涂于患处，并轻揉片刻。''',
    ),
    DrugInstruction(
      name: '小柴胡颗粒',
      description: '解表散热，疏肝和胃',
      content: '''【药品名称】通用名称：小柴胡颗粒
商品名称：白云山/禾穗牌

【成份】柴胡，姜半夏，黄芩，甘草，生姜，大枣；辅料为蔗糖。

【性状】本品为棕褐色的颗粒；味甜。

【适应症】解表散热，疏肝和胃。用于寒热往来，胸胁苦满，心烦喜吐，口苦咽干。

【用法用量】开水冲服。一次10～20克，一日3次。''',
    ),
    DrugInstruction(
      name: '来益牌叶黄素咀嚼片',
      description: '缓解视疲劳',
      content: '''【药品名称】通用名称：来益牌叶黄素咀嚼片
商品名称：来益牌叶黄素咀嚼片
英文名称：Laiyi brand lutein chewable tablets

【成份】叶黄素微粒（叶黄素、改性淀粉、蔗糖、淀粉、dl-a-生育酚）、木糖醇、微晶纤维素、硬脂酸镁、羟丙甲纤维素

【适应症】缓解视疲劳

【用法用量】每日1次，每次1片，口含、咀嚼、吞食均可

【注意事项】本品不能代替药物''',
    ),
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _searchDrug() {
    final keyword = _searchController.text.trim();
    if (keyword.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('请输入药品名称'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    setState(() {
      _isSearching = true;
    });

    // 构建搜索URL
    final searchUrl = 'https://drugs.dxy.cn/pc/search?keyword=${Uri.encodeComponent(keyword)}';
    
    // 初始化WebView控制器
    _webViewController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0x00000000))
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (int progress) {
            // 更新加载进度
          },
          onPageStarted: (String url) {},
          onPageFinished: (String url) {},
          onWebResourceError: (WebResourceError error) {},
        ),
      )
      ..loadRequest(Uri.parse(searchUrl));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          '查说明书',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.black,
            fontSize: 18,
          ),
        ),
        backgroundColor: Colors.white,
        centerTitle: true,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () {
            if (_isSearching || _showingLocalInstruction) {
              setState(() {
                _isSearching = false;
                _showingLocalInstruction = false;
                _webViewController = null;
                _selectedInstructionContent = '';
                _selectedInstructionTitle = '';
              });
            } else {
              Navigator.of(context).pop();
            }
          },
        ),
        actions: (_isSearching || _showingLocalInstruction)
            ? [
                IconButton(
                  icon: const Icon(Icons.refresh, color: Colors.black),
                  onPressed: () {
                    setState(() {
                      _isSearching = false;
                      _showingLocalInstruction = false;
                      _webViewController = null;
                      _selectedInstructionContent = '';
                      _selectedInstructionTitle = '';
                    });
                  },
                  tooltip: '重新搜索',
                ),
              ]
            : null,
      ),
      body: _isSearching && _webViewController != null
          ? WebViewWidget(controller: _webViewController!)
          : _showingLocalInstruction
              ? _buildInstructionDetailView()
              : _buildSearchView(),
    );
  }

  Widget _buildSearchView() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: [
          // 搜索框和搜索按钮
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: '请输入药品名称...',
                    hintStyle: TextStyle(color: Colors.grey[500]),
                    prefixIcon: Icon(Icons.search, color: Colors.grey[500]),
                    filled: true,
                    fillColor: Colors.grey[100],
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(25),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                  ),
                  onSubmitted: (_) => _searchDrug(),
                ),
              ),
              const SizedBox(width: 12),
              Container(
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.blue,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: IconButton(
                  icon: const Icon(Icons.search, color: Colors.white),
                  onPressed: _searchDrug,
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 24),
          
          // 提示文字
          const Text(
            '输入药品名字查找对应的说明书',
            style: TextStyle(
              fontSize: 16,
              color: Colors.black87,
            ),
          ),
          
          const SizedBox(height: 16),
          
          // 服务提供方说明
          const Text(
            '本服务由第三方丁香医生提供',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          
          const SizedBox(height: 24),
          
          // 分割线
          Row(
            children: [
              Expanded(child: Divider(color: Colors.grey[300])),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  '常用药品说明书',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Expanded(child: Divider(color: Colors.grey[300])),
            ],
          ),
          
          const SizedBox(height: 16),
          
          // 预制说明书卡片
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 1.2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: _presetInstructions.length,
              itemBuilder: (context, index) {
                final instruction = _presetInstructions[index];
                return _buildPresetInstructionCard(instruction);
              },
            ),
          ),
          

        ],
      ),
    );
  }

  Widget _buildPresetInstructionCard(DrugInstruction instruction) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        onTap: () {
          setState(() {
            _showingLocalInstruction = true;
            _selectedInstructionContent = instruction.content;
            _selectedInstructionTitle = instruction.name;
          });
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.blue[50],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.medical_services_outlined,
                      color: Colors.blue[600],
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      instruction.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                instruction.description,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const Spacer(),
              Align(
                alignment: Alignment.centerRight,
                child: Icon(
                  Icons.arrow_forward_ios,
                  size: 14,
                  color: Colors.grey[400],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInstructionDetailView() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 标题栏
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.blue[50],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.description,
                  color: Colors.blue[600],
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _selectedInstructionTitle,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
              ),
              // 复制按钮
              IconButton(
                icon: const Icon(Icons.copy, color: Colors.grey),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: _selectedInstructionContent));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('说明书内容已复制到剪贴板'),
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
                tooltip: '复制内容',
              ),
            ],
          ),
          
          const SizedBox(height: 16),
          
          // 内容区域
          Expanded(
            child: SingleChildScrollView(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey[200]!),
                ),
                child: Text(
                  _selectedInstructionContent,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.6,
                    color: Colors.black87,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
} 