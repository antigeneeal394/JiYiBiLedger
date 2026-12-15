# 记一笔账（JiYiBiLedger v1.1.0）— HarmonyOS NEXT 原生个人记账应用

基于 **HarmonyOS 5.0.0 (API 12)** Stage 模型、`ArkTS` + `ArkUI`、`@kit.ArkData`（`RelationalStore` SQLite v2 + `Preferences`）、`@kit.UserAuthenticationKit` 与 `@kit.FormKit` 构建的本地离线个人记账应用。所有账务数据完全保存在本机数据库，注重流畅交互、事务一致性、隐私安全与深浅色自适应视觉体验。

## 核心功能

| 模块 | 功能亮点 |
| --- | --- |
| **高效快速记账** | 底部中央悬浮 `+` 按钮一键拉起半模态面板；支持 **支出 / 收入 / 账户转账**、分类网格、账户快捷切换、**今天/昨天快捷日期 + 时分选择器**、**历史常用备注一键联想**、**「再记一笔」连续记账**与**内置加减计算器键盘** |
| **收支明细与日历** | 支持**列表 / 月历**双视图切换；顶部月度支出/收入/结余汇总、日历按日标注收支并点击筛选当日明细、按日分组列表、关键词实时搜索、类型筛选、左滑删除与点击编辑 |
| **周期固定账单** | 支持房租、月薪、话费、会员订阅等按**每月 / 每周 / 每天**自动入账（RDB v2 增量升级迁移）；到期自动补录并联动账户余额，支持暂停/启用与一键「立即入账」 |
| **月度预算** | 支持配置当月**总预算**及**分类专项预算**，动态计算已用比例、剩余预算、日均可用额度，并在 ≥80% 预警及超支时自动变色提示 |
| **统计图表与下钻** | 支持**月度 / 年度**与**支出 / 收入**多维切换，基于 ArkUI `Canvas` 2D 原生绘制**分类占比环形图**与**收支趋势柱状图**（峰值高亮）；**点击任意分类或图例可下钻查看该分类账单明细并直接编辑/删除** |
| **多账户资产与流水** | 预置微信、支付宝、储蓄卡、现金、信用卡等账户；自动汇总**净资产 / 总资产 / 总负债**；**点击账户可查看单账户实时流水与累计流入/流出**，支持校准余额、快捷转账与新建/编辑账户 |
| **数据备份与账单导入** | 支持 **JSON 全量账本备份与一键原子恢复**（完整含账户/分类/预算/周期规则/账单）；支持**自动识别导入记一笔账标准 CSV、微信支付账单与支付宝账单**（智能分类匹配 + 退款/不计收支过滤 + 分钟级重复跳过）；支持导出带 UTF-8 BOM 的 Excel 兼容 CSV |
| **隐私安全与原生能力** | 接入 `@kit.UserAuthenticationKit` 实现**指纹 / 人脸 / 系统锁屏密码隐私应用锁** + 一键金额掩码（`****`）；接入 `@kit.FormKit` 提供 **2×2 / 2×4 原生桌面服务卡片**（实时展示月支出与预算余量，点「+ 记一笔」直达记账键盘）；适配沉浸式安全区与深浅色模式 |

## 技术架构与目录结构

```text
JiYiBiLedger/
├── AppScope/                             # 应用全局配置（com.jiyibi.ledger, v1.1.0）与分层图标
├── hvigor/                               # Hvigor 5.0.0 构建配置
├── build-profile.json5                   # 工程级构建配置（compatibleSdkVersion: 5.0.0(12)）
├── oh-package.json5                      # OHPM 依赖配置
└── entry/
    ├── src/main/
    │   ├── module.json5                  # EntryAbility、EntryBackupAbility、EntryFormAbility 与生物识别权限
    │   ├── resources/                    # base / dark / zh_CN / en_US 资源、main_pages 与 form_config.json
    │   └── ets/
    │       ├── entryability/             # EntryAbility（RDB/Preferences、应用锁、周期入账、卡片路由）
    │       ├── entrybackupability/       # EntryBackupAbility（系统应用备份扩展）
    │       ├── entryformability/         # EntryFormAbility（桌面服务卡片生命周期管理）
    │       ├── widget/pages/             # LedgerWidgetCard.ets（2×2 & 2×4 桌面服务卡片）
    │       ├── common/
    │       │   ├── constants/            # 全局常量、SQLite v2 建表 DDL 与索引定义
    │       │   └── utils/                # 日期/日历、金额格式化、计算器、JSON 备份、多格式 CSV 导入导出、生物识别、卡片同步
    │       ├── model/                    # 强类型领域模型（Account/Category/Transaction/Budget/Statistics/Recurring）
    │       ├── data/                     # RdbHelper（v1→v2 迁移）、5 个 DAO、LedgerRepository、PreferencesManager
    │       ├── components/               # 日历网格、分类下钻、账户流水、周期账单、应用锁遮罩、Canvas 图表与记账弹窗
    │       ├── views/                    # 明细、统计、资产、我的四大业务视图
    │       └── pages/Index.ets           # 主页面导航壳（集成应用锁遮罩与卡片快捷记账联动）
    ├── src/test/                         # Hypium 本地单元测试
    └── src/ohosTest/                     # 仪器测试脚手架
```

## 开发与运行指南

### 环境要求

- **DevEco Studio**：5.0.0 Release 及以上版本（推荐 5.0.x / 6.0.x）
- **HarmonyOS SDK**：API 12（`5.0.0(12)`）及以上
- **运行设备**：HarmonyOS NEXT 手机 / 平板 / 2in1 模拟器或真机

### 快速启动

1. 克隆本仓库（或拉取最新代码）：
   ```bash
   git clone https://github.com/antigeneeal394/JiYiBiLedger.git
   ```
2. 使用 **DevEco Studio** 打开项目根目录，等待 OHPM 与 Hvigor 自动完成 Sync。
3. 真机调试请前往 `File -> Project Structure -> Signing Configs` 配置签名（模拟器可直接运行）。
4. 点击右上角 **Run (`entry`)** 即可安装启动《记一笔账》。
5. 长按桌面《记一笔账》图标 → **服务卡片**，即可添加 2×2 或 2×4 桌面记账卡片。

### 运行单元测试

在 DevEco Studio 中右键 `entry/src/test/List.test.ets` 选择 **Run** 即可执行 Hypium 单元测试（覆盖计算器键盘求值、金额格式化、日期/日历/周期计算、JSON 全量备份校验、标准/微信/支付宝 CSV 解析与去重指纹）。
