# 《记一笔账》华为应用市场（AppGallery Connect）正式上架指南

本指南适用于将 **《记一笔账》HarmonyOS NEXT**（当前配置：仅手机端 `phone`，包名 `com.jiyibi.ledger`，版本 `1.4.0 / 1040000`）打包为正式签名的 `.app` 安装包并提交华为应用市场正式发布。

---

## 一、开启公开隐私政策网页（1 分钟，AGC 表单必填）

仓库已内置规范的独立网页 `docs/privacy.html`，只需在 GitHub 开启 Pages 即可获得长期有效的公开 HTTPS 隐私链接：

1. 打开仓库页面：`https://github.com/antigeneeal394/JiYiBiLedger/settings/pages`
2. 在 **Build and deployment → Source** 选择 **`Deploy from a branch`**。
3. **Branch** 选择 **`main`**，目录选择 **`/docs`**，点击 **Save**。
4. 等待约 1 分钟刷新，验证以下链接可正常打开：
   - `https://antigeneeal394.github.io/JiYiBiLedger/privacy.html`
5. 如你后续准备使用自己的域名或邮箱，同步更新 `docs/privacy.html`、`entry/src/main/ets/common/constants/AppConstants.ets` 与 `PrivacyPolicyContent.ets` 即可。

---

## 二、在 AppGallery Connect（AGC）创建正式应用并签发证书

1. 登录 [AppGallery Connect](https://developer.huawei.com/consumer/cn/service/josp/agc/index.html)（需完成华为开发者实名认证）。
2. 进入 **我的项目 → 添加应用**：
   - 平台选择 **HarmonyOS**
   - 支持设备仅勾选 **手机**（与 `entry/src/main/module.json5` 中的 `["phone"]` 保持一致）
   - 应用包名填写 `com.jiyibi.ledger`（⚠️ 若提示包名已被占用，请更换为你自己的唯一包名如 `com.你的昵称.jiyibi`，并同步修改两处代码：`AppScope/app.json5` 中的 `bundleName` 与 `entry/src/main/ets/common/constants/AppConstants.ets` 中的 `BUNDLE_NAME`）
3. **在 DevEco Studio 生成正式密钥库（`.p12`）与证书请求文件（`.csr`）**：
   - 打开 `JiYiBiLedger` 工程，菜单栏点击 **`Build → Generate Key and CSR`**。
   - 点击 `New` 创建密钥库 `.p12`（务必把 `.p12` 文件与密码单独备份到安全位置，**切勿提交到公开 Git 仓库**；日后更新上架版本必须使用同一套发布密钥）。
   - 生成对应的 `.csr` 文件。
4. **在 AGC 签发发布证书（`.cer`）**：
   - AGC 首页 → **用户与访问 → 证书管理 → 新增证书**。
   - 类型选择 **「发布证书」**，上传 `.csr`，提交后下载 `.cer`。
5. **在 AGC 签发发布 Profile（`.p7b`）**：
   - AGC 首页 → **证书、APP ID 和 Profile → Profile → 添加**。
   - 选择你的应用、类型选 **「发布」**、勾选上面的发布证书（本应用仅声明普通权限 `ohos.permission.ACCESS_BIOMETRIC`，无需勾选任何受限 ACL 权限），提交后下载 `.p7b`。

---

## 三、在 DevEco Studio 配置 Release 签名并打包 `.app`

1. 拉取最新代码：`git pull origin main`，在 DevEco Studio 点击 `File → Sync and Refresh Project`。
2. 配置 Release 签名：
   - 打开 **`File → Project Structure → Project → SigningConfigs`**。
   - **取消勾选** `Automatically generate signature`。
   - 填入你的 `.p12` 路径、密钥库密码、Key Alias、Key 密码、**发布类型 `.p7b`**、**发布类型 `.cer`**，`Sign Alg` 保持 `SHA256withECDSA`，点击 **`Apply → OK`**。
3. 切换构建模式为 **`release`**：
   - 点击 DevEco Studio 右上角 Product 菜单（`default`）→ 将 **`Build Mode`** 设为 **`release`** → 点击 `Apply`。
4. 执行打包：
   - 菜单栏点击 **`Build → Build Hap(s)/APP(s) → Build APP(s)`**。
5. 产物位置：
   - `build/outputs/default/JiYiBiLedger-default-signed.app`（确认文件名带 `-signed.app`）。

---

## 四、在 AGC 填写上架资料并提交正式审核

进入 **我的应用 → 选择《记一笔账》→ 版本发布 → 正式发布**：

1. **软件包管理**：上传 `JiYiBiLedger-default-signed.app`，等待系统校验签名与包名通过。
2. **应用信息与视觉素材**：
   - **应用图标**：仓库已内置现成的方案 D（薄荷马卡龙 3D 记账本）华为应用市场高清直传图标，直接上传 `docs/app_icon_512.png`（`512×512`）或 `docs/app_icon_1024.png`（`1024×1024`，无圆角纯平铺 PNG，由应用市场自动裁切圆角）。应用内桌面分层图标与启动页图标亦已同步更新至 `AppScope/resources/base/media/foreground.png` / `background.png` 与 `entry/src/main/resources/base/media/startIcon.png`。
   - **应用截图**：准备 3~5 张真机/模拟器手机端竖屏截图（推荐尺寸 `1080×2340` 或真机原图，展示：明细首页+动态配色、统计月/年对比图表、账单图片海报预览、记账面板+外币折算、我的页/华为云备份与主题换肤）。
   - **应用分类**：财务 / 记账工具（或 实用工具 → 记账）。
   - **一句话简介（可直复制，53 字，限 64 字）**：
     > 纯本地离线无广告的鸿蒙记账本，支持多账户、预算、汇率换算、统计对比、动态换肤、5 款桌面卡片与系统云备份。
   - **应用简介（可直复制）**：
     > 《记一笔账》是一款专为 HarmonyOS NEXT 打造的纯本地离线个人记账本，零联网权限、无广告、无第三方商业 SDK，把每一笔收支的掌控权完整交还给您。
     >
     > 【核心亮点】
     > • 快捷记账与外币自动折算：固定卡片式分类/账户网格与点选日期时间选择器，支持 8 种常用币种离线汇率换算与外币实时折算入账。
     > • 清晰透明的多维统计：内置收支趋势、分类占比、账单热力日历、月度对比与年度同比对比，点击分类直达明细。
     > • 纯图片账单海报分享：支持单笔账单、月/年/对比报表、分类明细及首页筛选汇总一键生成高清图片海报，内置隐藏金额/账户/备注脱敏开关，零相册常驻权限。
     > • 多账户净资产与预算管理：现金、微信、支付宝、银行卡、信用卡、理财账户统一汇总，支持月度总预算、分类预算与周期固定账单自动入账。
     > • 年轻化薄荷马卡龙动态换肤：提供 6 套精选主题配色，支持随早/昼/暮/夜时段与系统深浅模式自动切换。
     > • 5 款原生桌面服务卡片：月度预算、高频一键记账、净资产账户、月度收支统计、账单热力日历（2×2 / 2×4 / 4×4），与主题色实时联动。
     > • 安心隐私与无损迁移：支持生物识别隐私应用锁与金额隐私隐藏；接入 HarmonyOS 系统云备份与手机克隆，并提供华为云盘同步、全量 JSON 备份恢复及微信/支付宝 CSV 导入导出。
   - **新版本特性（v1.4.0，可直复制）**：
     > 1. 四大入口新增纯图片「账单海报」分享与保存：支持单笔账单详情、统计月/年/对比报表、分类明细与首页筛选汇总一键生成高清海报，内置隐藏金额、隐藏账户与隐藏备注三项脱敏开关；
     > 2. 采用 HarmonyOS ArkUI 安全控件（SaveButton）单次临时授权保存相册，系统 Share Kit 传递本地临时图片，保持零联网权限、零相册常驻权限与零第三方分享 SDK；
     > 3. 全面优化页面切换与操作手感：升级底部 Tab 平滑切页动效、非活跃页延迟惰性刷新、全站按压反馈与海报预览平滑过渡；
     > 4. 覆盖升级零数据损耗：完全兼容历史账本、预算、周期规则与偏好设置，更新启动自动校验数据库完整性并留存本机升级安全快照。
3. **隐私声明与标签（关键防驳回项）**：
   - **隐私政策网址**：填入 `https://antigeneeal394.github.io/JiYiBiLedger/privacy.html`。
   - **数据收集声明**：勾选 **「不收集任何用户数据」**（本应用无联网权限，零数据上传）。
   - **应用内合规已内置完成**：
     - 首次启动在未同意《隐私政策与用户协议》前，**严格不初始化业务数据库**，支持原地查阅全文及「不同意并退出」。
     - 应用内「我的 → 隐私政策与用户协议 / 权限清单与关于应用」提供常驻查阅入口与「撤回隐私政策同意并退出」功能。
4. **合规与备案说明**：
   - **App ICP 备案**：中国大陆正式上架请按 AGC 后台最新提示办理个人/主体 App 备案（纯离线无联网单机应用按 AGC 页面提示勾选免备案/无联网说明即可）。
   - **测试说明（备注给审核员，可直复制）**：
     > 本应用为纯本地离线个人记账工具，无需登录账号、不申请 INTERNET 网络权限与相册常驻权限、无任何第三方 SDK，且无任何内置测试或演示数据。首次启动弹出隐私政策确认弹窗；点击底部「+」按钮即可快速记账体验明细、统计图表、月/年对比、日历、预算及账单图片海报分享功能（海报保存通过系统 SaveButton 安全控件单次授权，分享通过系统 Share Kit）；「隐私应用锁」仅在用户主动开启时调用本机生物识别；「华为云备份与多端同步」依托 HarmonyOS 系统 BackupExtensionAbility 与系统文件选择器（DocumentViewPicker），应用不触达任何云端服务器。
5. 点击 **「提交审核」**，通常 1~3 个工作日内完成审核并上架华为应用市场。

---

## 五、后续版本迭代注意事项

- 每次重新提交新版本前，必须递增 `AppScope/app.json5` 中的 `versionCode`（如 `1040000 → 1040100`）与 `versionName`，并同步更新 `entry/oh-package.json5` 中的 `version`、`AppConstants.ets` 中的 `APP_VERSION` / `APP_VERSION_CODE` / `APP_CHANGELOG`，以及 `README.md` 与 `docs/AGC_FORM_ANSWERS.md`。
- 始终使用同一份 `.p12` 发布密钥库签名，否则老用户无法覆盖升级安装。
