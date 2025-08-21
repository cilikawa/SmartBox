# SmartBox多端用药提醒同步系统

一个支持Flutter端设置、鸿蒙端同步显示的智能用药提醒系统。通过阿里云服务器实现多端数据同步，确保用药提醒信息在不同设备间保持一致。

## 🚀 功能特性

### ✨ 核心功能
- **Flutter端设置**：支持语音和文字输入，AI智能解析用药信息
- **鸿蒙端同步**：实时显示从Flutter端设置的用药提醒
- **云端同步**：基于阿里云服务器的可靠数据同步
- **多端一致**：确保提醒信息在所有设备上保持同步

### 📱 Flutter端功能
- AI语音识别用药提醒设置
- 智能解析药品名称、服用时间、提醒方式
- 支持应用提醒、日历提醒、药盒提醒
- 自动云同步功能

### 🏠 鸿蒙端功能
- 实时显示今日用药提醒
- 每30秒自动检查更新
- 美观的卡片式界面设计
- 点击查看提醒详情

### ☁️ 云服务器功能
- RESTful API接口
- JWT用户认证
- 增量同步机制
- 数据版本控制

## 🏗️ 系统架构

```
┌─────────────┐    ┌─────────────────┐    ┌─────────────┐
│  Flutter端  │    │   阿里云服务器   │    │   鸿蒙端    │
│            │    │                │    │            │
│ ┌─────────┐ │    │ ┌─────────────┐ │    │ ┌─────────┐ │
│ │AI提醒设置│ │───▶│ │  Node.js    │ │◀───│ │提醒显示 │ │
│ └─────────┘ │    │ │  Express    │ │    │ └─────────┘ │
│            │    │ └─────────────┘ │    │            │
│ ┌─────────┐ │    │ ┌─────────────┐ │    │ ┌─────────┐ │
│ │云端同步 │ │    │ │   MySQL     │ │    │ │定时同步 │ │
│ └─────────┘ │    │ │  数据库     │ │    │ └─────────┘ │
└─────────────┘    │ └─────────────┘ │    └─────────────┘
                   └─────────────────┘
```

## 📦 技术栈

### 前端技术
- **Flutter**: 跨平台移动应用框架
- **ArkTS**: 鸿蒙应用开发语言
- **Shared Preferences**: 本地数据存储

### 后端技术
- **Node.js**: 服务器运行环境
- **Express**: Web应用框架
- **MySQL**: 关系型数据库
- **JWT**: 用户认证

### 云服务
- **阿里云ECS**: 云服务器
- **阿里云RDS**: 云数据库（可选）

## 🛠️ 安装部署

### 环境要求
- Node.js 16+
- MySQL 5.7+
- Flutter 3.0+
- HarmonyOS SDK

### 快速开始

1. **克隆项目**
```bash
git clone https://github.com/your-repo/smartbox-sync.git
cd smartbox-sync
```

2. **部署云服务器**
```bash
cd server
chmod +x deploy.sh
./deploy.sh
```

3. **配置Flutter端**
```dart
// 修改 lib/services/sync_service.dart
static const String _baseUrl = 'http://YOUR_SERVER_IP:8080/api';
```

4. **配置鸿蒙端**
```typescript
// 修改 cache/services/SyncService.ets
private baseUrl: string = 'http://YOUR_SERVER_IP:8080/api'
```

详细部署指南请参考 [deployment_guide.md](docs/deployment_guide.md)

## 📖 API文档

### 认证接口
```http
POST /api/auth/login
```

### 提醒管理
```http
POST /api/reminders/sync     # 上传提醒
GET  /api/reminders/list     # 获取提醒列表
DELETE /api/reminders/{id}   # 删除提醒
```

### 同步检查
```http
GET /api/sync/check          # 检查更新
GET /api/sync/stats          # 同步统计
```

完整API文档请参考 [multi_device_sync_api.md](docs/multi_device_sync_api.md)

## 🔄 同步机制

### 数据流程
1. **Flutter端**：用户设置提醒 → 上传到云端
2. **云服务器**：存储数据 → 更新版本号
3. **鸿蒙端**：定时检查 → 拉取最新数据 → 更新界面

### 冲突处理
- 服务器时间戳优先
- 删除操作优先级最高
- 同一设备操作覆盖其他设备

### 性能优化
- 增量同步，仅传输变更数据
- 版本控制，避免重复同步
- 本地缓存，提升响应速度

## 🎯 使用场景

### 家庭场景
- 老人使用鸿蒙设备查看提醒
- 子女通过Flutter端远程设置
- 确保用药提醒不遗漏

### 医疗场景
- 医生使用Flutter端设置患者提醒
- 患者使用鸿蒙设备查看用药计划
- 多端同步确保信息一致

## 🔒 安全特性

- JWT Token认证
- 设备ID绑定验证
- HTTPS加密传输（推荐）
- API访问频率限制

## 🚦 状态监控

系统提供多层级的状态监控：

- **连接状态**：实时显示网络连接状态
- **同步状态**：显示最后同步时间和版本
- **数据统计**：显示当前提醒数量

## 📄 许可证

本项目采用 MIT 许可证
