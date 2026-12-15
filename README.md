# 记一笔账（JiYiBiLedger）— HarmonyOS NEXT 原生个人记账应用

基于 **HarmonyOS 5.0.0 (API 12)** Stage 模型、`ArkTS` + `ArkUI` 与 `@kit.ArkData`（`RelationalStore` SQLite + `Preferences`）构建的本地离线个人记账应用。所有账务数据完全保存在本机数据库，注重流畅交互、事务一致性与深浅色自适应视觉体验。

## 核心功能

| 模块 | 功能亮点 |
| --- | --- |
| **快速记账** | 底部中央悬浮 `+` 按钮一键拉起半模态面板；支持 **支出 / 收入 / 账户转账** 三模式、分类网格、账户快捷切换、日期选择器、备注及**内置加减计算器键盘** |
| **收支明细** | 按月切换与顶部月度支出/收入/结余汇总卡片、按日分组列表（含日收支小计）、关键词实时搜索、类型筛选、左滑快速删除、点击查看/编辑详情 |
| **月度预算** | 支持配置当月**总预算**及**分类专项预算**，动态计算已用比例、剩余预算、日均可用额度，并在 ≥80% 预警及超支时自动变色提示 |
| **统计图表** | 支持**月度 / 年度**与**支出 / 收入**多维切换，基于 ArkUI `Canvas` 2D 原生绘制**分类占比环形图**与**收支趋势柱状图**（峰值自动高亮），并附分类金额排行 |
| **多账户资产** | 预置微信、支付宝、储蓄卡、现金、信用卡等账户；自动汇总**净资产 / 总资产 / 总负债**；支持新建、编辑、删改账户与账户互转，记账增删改通过 SQLite 事务自动联动余额 |
| **隐私与数据** | 一键开启金额隐私掩码（`****`）、自定义货币符号（`¥ / $ / € / £ / HK$`）、基于系统 `DocumentViewPicker` 导出带 UTF-8 BOM 的 **CSV 账单**、一键生成本月演示数据与安全清空账单 |
| **鸿蒙原生适配** | 沉浸式全屏安全区避让（`AvoidArea`）、系统深浅色模式自适应（`base` / `dark` 语义色板）、1024×1024 分层应用图标（`layered_image.json`）、`BackupExtensionAbility` 系统备份接入 |

## 技术架构与目录结构

```text
JiYiBiLedger/
├── AppScope/                             # 应用全局配置（com.jiyibi.ledger）与分层图标
├── hvigor/                               # Hvigor 5.0.0 构建配置
├── build-profile.json5                   # 工程级构建配置（compatibleSdkVersion: 5.0.0(12)）
├── oh-package.json5                      # OHPM 依赖配置
└── entry/
    ├── src/main/
    │   ├── module.json5                  # EntryAbility & EntryBackupAbility 声明
    │   ├── resources/                    # base / dark / zh_CN / en_US 资源与页面配置
    │   └── ets/
    │       ├── entryability/             # EntryAbility（RDB/Preferences 初始化与沉浸式安全区）
    │       ├── entrybackupability/       # EntryBackupAbility（应用备份扩展）
    │       ├── common/
    │       │   ├── constants/            # 全局常量、SQLite 建表 DDL 与索引定义
    │       │   └── utils/                # 日期、金额格式化、计算器求值、CSV 导出、日志
    │       ├── model/                    # 强类型领域模型（Account/Category/Transaction/Budget/Statistics）
    │       ├── data/                     # RdbHelper、各实体 DAO、LedgerRepository、PreferencesManager
    │       ├── components/               # Canvas 环形图/柱状图、快速记账/详情/预算/账户/分类弹窗
    │       ├── views/                    # 明细、统计、资产、我的四大业务视图
    │       └── pages/Index.ets           # 主页面导航壳
    ├── src/test/                         # Hypium 本地单元测试
    └── src/ohosTest/                     # 仪器测试脚手架
```

## 开发与运行指南

### 环境要求

- **DevEco Studio**：5.0.0 Release 及以上版本（推荐 5.0.x / 6.0.x）
- **HarmonyOS SDK**：API 12（`5.0.0(12)`）及以上
- **运行设备**：HarmonyOS NEXT 手机 / 平板 / 2in1 模拟器或真机

### 快速启动

1. 克隆本仓库：
   ```bash
   git clone https://github.com/antigeneeal394/JiYiBiLedger.git
   ```
2. 使用 **DevEco Studio** 打开项目根目录，等待 OHPM 与 Hvigor 自动完成 Sync。
3. 真机调试请前往 `File -> Project Structure -> Signing Configs` 勾选自动签名（模拟器可直接运行）。
4. 点击右上角 **Run (`entry`)** 即可安装启动《记一笔账》。
5. 首次进入可在首页空态点击 **「体验演示账单」**，或在「我的」页面生成 12 笔本月样例数据快速预览图表与预算效果。

### 运行单元测试

在 DevEco Studio 中右键 `entry/src/test/List.test.ets` 选择 **Run** 即可执行 Hypium 单元测试（覆盖计算器键盘求值、金额格式化、日期账期计算与 CSV 转义）。
