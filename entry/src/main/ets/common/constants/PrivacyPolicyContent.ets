import { AppConstants } from './AppConstants';

/**
 * 《记一笔账》离线隐私政策、用户服务协议与权限清单常量（严格遵循华为应用市场 HarmonyOS NEXT 隐私合规规范）
 */
export interface PolicySection {
  title: string;
  body: string;
}

export interface PermissionDisclosureItem {
  permission: string;
  name: string;
  usage: string;
  trigger: string;
}

export class PrivacyPolicyContent {
  public static readonly EFFECTIVE_DATE: string = AppConstants.PRIVACY_POLICY_VERSION;
  public static readonly CONTACT_CHANNEL: string = 'GitHub Issues: https://github.com/antigeneeal394/JiYiBiLedger/issues';

  public static readonly CONSENT_SUMMARY_POINTS: string[] = [
    '纯本地离线账本：本应用未申请任何联网权限（INTERNET），您的全部账单、账户、预算与备注均仅保存在本机应用沙箱中，绝不上传至任何服务器。',
    '零第三方 SDK 与零广告：本应用未集成任何广告、埋点统计或第三方商业数据采集 SDK。',
    '最小权限原则：仅在您主动开启「隐私应用锁」时调用系统生物识别权限（ACCESS_BIOMETRIC）在本地完成指纹、人脸或锁屏密码核验，应用无法获取任何生物特征原始数据。',
    '自主掌控数据：您可随时在「我的」页面查阅本协议、导出 JSON/CSV 备份、清空全部账单或撤回隐私同意。'
  ];

  public static readonly PERMISSION_DISCLOSURES: PermissionDisclosureItem[] = [
    {
      permission: 'ohos.permission.ACCESS_BIOMETRIC',
      name: '生物特征识别权限',
      usage: '用于在您主动开启「隐私应用锁」后，通过系统级安全能力完成指纹、人脸或锁屏密码身份核验，保护本机账本隐私。',
      trigger: '仅当您在「我的 → 隐私应用锁」手动开启或在解锁页面点击验证时触发，不开启绝不调用。'
    }
  ];

  public static readonly PRIVACY_SECTIONS: PolicySection[] = [
    {
      title: '一、引言与核心承诺',
      body:
        '《记一笔账》（包名：com.jiyibi.ledger，下称“本应用”）是一款基于 HarmonyOS NEXT 开发的纯本地离线个人记账工具。我们深知财务与个人隐私的重要性，严格遵守《中华人民共和国个人信息保护法》《中华人民共和国网络安全法》及华为应用市场隐私合规要求。本应用不设云端账号体系、不申请网络通信权限，不会收集、传输、共享或出售您的任何个人信息。'
    },
    {
      title: '二、我们如何处理您的信息',
      body:
        '1. 账本业务数据：您录入的收支明细、账户名称与余额、分类、月度预算、周期账单、备注历史及问题反馈记录，均通过 HarmonyOS 系统级 RelationalStore 与 Preferences 存储于您设备的应用私有沙箱内。为保障跨版本升级安全，应用还会在私有沙箱内自动留存升级前安全快照（JSON 快照与数据库备份文件）。\n' +
        '2. 偏好配置信息：您的主题配色方案、深浅外观模式、默认币种、自定义离线汇率与金额隐藏开关仅保存在本机沙箱，用于提供一致的界面体验与桌面服务卡片显示。\n' +
        '3. 零联网与零采集：本应用未申请 ohos.permission.INTERNET 权限，不会访问设备 IMEI、OAID、MAC 地址、通讯录、定位、相机、麦克风或读取剪贴板数据（仅在您主动点击「复制诊断信息」「复制发布页网址」「通过 GitHub/邮件提交反馈」或打开更新页失败兜底时向系统剪贴板写入您确认的文本）。'
    },
    {
      title: '三、系统权限调用说明',
      body:
        '本应用严格遵循最小必要原则，仅声明 1 项系统权限：\n' +
        '• 生物特征识别权限（ohos.permission.ACCESS_BIOMETRIC）：仅在您主动开启「隐私应用锁」功能后，调用系统 @kit.UserAuthenticationKit 安全组件完成本地指纹、人脸或锁屏密码校验。整个认证过程由 HarmonyOS 系统可信执行环境完成，本应用仅接收“通过/未通过”的布尔结果，无法读取或留存您的任何生物特征信息。'
    },
    {
      title: '四、文件导入导出、系统云备份、海报分享与检查更新说明',
      body:
        '1. 本地与华为云盘文件读写：当您主动点击「导出全量备份（JSON）」「从 JSON 备份恢复」「备份到华为云盘」「从华为云盘恢复」「导入 CSV 账单」或「导出账单为 CSV」时，本应用仅调起 HarmonyOS 系统文件选择器（DocumentViewPicker），只读写您亲自选定或确认保存的单个文件，不扫描设备其他目录。\n' +
        '2. 系统云备份与手机克隆：本应用接入 HarmonyOS 系统级 BackupExtensionAbility 扩展能力。仅当您本人在系统「设置 → 云空间 → 云备份」中开启备份或主动使用「手机克隆」时，由 HarmonyOS 系统备份框架将账本沙箱数据（含数据库目录下的升级前安全备份文件 pre_v*.db）加密备份至您的个人华为云空间或迁移至新机，本应用不经手您的华为账号及任何第三方服务器。\n' +
        '3. 账单图片海报保存与系统分享：当您主动在海报预览中点击「保存图片」时，本应用通过 HarmonyOS ArkUI 安全控件（SaveButton）获取单次临时授权并将当前海报写入系统相册，不申请相册常驻读写权限，也不会读取您相册中的任何已有照片；当您点击「分享海报」时，仅在应用私有缓存目录（cacheDir/share_posters）生成临时 PNG 海报图片并通过系统 Share Kit（@kit.ShareKit）传递给您亲自选定的目标应用，且内置隐藏金额、隐藏账户与隐藏备注三项脱敏开关，未接入任何第三方社交分享 SDK。\n' +
        '4. 检查更新与外部反馈：当您主动点击「检查更新」时，由系统华为应用市场组件（@kit.StoreKit）提供版本查询；当您主动选择复制反馈或通过浏览器提交 GitHub Issue / 发送邮件反馈时，若勾选附带诊断信息，报告将包含应用版本、系统版本、API 级别与设备型号/类型等基础环境参数（绝不包含任何账单明细与金额），复制操作会写入完整反馈报告（含您自行选填的联系方式）。外链提交将把脱敏标题与正文作为 URL 参数预填至公开页面或邮件草稿。'
    },
    {
      title: '五、第三方 SDK 接入情况',
      body:
        '本应用完全基于 HarmonyOS 官方原生 ArkUI 与系统 Kit 开发，未接入任何第三方统计、广告、推送、崩溃上报或社交分享 SDK。图标资源采用本地打包的开源矢量图标库 RemixIcon（Apache-2.0 协议），无需任何在线加载。'
    },
    {
      title: '六、您的权利（查阅、导出、删除与撤回同意）',
      body:
        '您对本机全部账本数据拥有 100% 控制权：\n' +
        '1. 查阅与复制：您可随时在应用内查阅全部账单，或通过「导出全量备份（JSON）」「导出账单为 CSV」「华为云备份与多端同步」带走全部数据。\n' +
        '2. 更正与删除：您可随时修改/删除任意单笔账单、账户、分类，或在「我的 → 清空全部账单记录」一键清除全部流水及对应 JSON 安全快照；卸载本应用将由系统彻底删除沙箱内所有本地数据（含历史升级数据库备份）。\n' +
        '3. 撤回隐私同意：您可随时在「我的 → 隐私政策与用户协议 → 权限与关于」中点击「撤回隐私政策同意并退出」，撤回后本应用将立即退出并在下次启动时重新征得您的同意（不会擅自删除您已记录的本地账单）。'
    },
    {
      title: '七、未成年人保护与政策更新',
      body:
        '本应用不面向 14 周岁以下儿童主动收集任何个人信息。如未来版本因新增功能需调整本隐私政策，我们将在应用更新后通过显著方式重新提示并征得您的明示同意。\n' +
        `生效与更新日期：${PrivacyPolicyContent.EFFECTIVE_DATE}\n` +
        `联系与反馈渠道：${PrivacyPolicyContent.CONTACT_CHANNEL}`
    }
  ];

  public static readonly TERMS_SECTIONS: PolicySection[] = [
    {
      title: '一、服务说明',
      body:
        '《记一笔账》向您提供日常收支记录、多账户管理、月度/分类预算、周期固定账单、月度与年度对比图表、离线多币种汇率换算、动态主题换肤、华为系统云备份与云盘同步、本地 JSON/CSV 备份导入导出以及 5 款 HarmonyOS 桌面服务卡片等个人财务记录功能。'
    },
    {
      title: '二、本地数据责任与备份提示',
      body:
        '因本应用坚持纯本地离线存储、不运营云端账本服务器，建议您在手机系统设置中开启华为云空间自动备份，或在更换手机、恢复出厂设置、卸载应用前，通过「我的 → 华为云备份与多端同步 / 导出全量备份（JSON）」及时自行留存备份文件。因设备损坏、丢失或未备份卸载导致的数据丢失，本应用无法从开发者服务器为您找回。'
    },
    {
      title: '三、合规使用与免责声明',
      body:
        '本应用内的统计图表、净资产汇总、离线参考汇率、预算提示及周期入账提醒仅作为个人记账参考工具，不构成任何投资、外汇交易、理财、税务或法律建议。请您妥善保管已导出的本地或云盘备份及 CSV 明细文件，防止财务信息泄露。'
    },
    {
      title: '四、知识产权与开源致谢',
      body:
        '本应用的界面设计、源代码与文档受相关知识产权法律保护。内置界面矢量图标源自开源项目 RemixIcon（遵循 Apache License 2.0 许可协议），特此致谢。'
    }
  ];
}
