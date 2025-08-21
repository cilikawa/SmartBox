# 贡献指南

感谢您对智能药盒APP项目的关注！

## 如何贡献

### 1. Fork 项目
点击页面右上角的 "Fork" 按钮，将项目复制到您的GitHub账户下。

### 2. 克隆项目
```bash
git clone https://github.com/YOUR_USERNAME/SmartBoxAPP.git
cd SmartBoxAPP
```

### 3. 创建分支
```bash
git checkout -b feature/your-feature-name
```

### 4. 开发环境设置
确保您已安装：
- Flutter SDK (>= 3.7.2)
- Android Studio
- Android SDK

安装依赖：
```bash
flutter pub get
```

### 5. 进行更改
- 编写代码
- 确保代码风格一致
- 添加必要的注释

### 6. 测试
```bash
flutter analyze
flutter test
```

### 7. 提交更改
```bash
git add .
git commit -m "feat: 添加新功能描述"
```

### 8. 推送分支
```bash
git push origin feature/your-feature-name
```

### 9. 创建Pull Request
在GitHub上创建Pull Request，详细描述您的更改。

## 代码规范

- 使用Dart官方代码风格
- 变量和函数名使用小驼峰命名法
- 类名使用大驼峰命名法
- 添加适当的注释
