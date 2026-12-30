import { AppConstants } from './AppConstants';

/**
 * 《记一笔账》离线隐私政策、用户服务协议与权限清单常量（严格遵循华为应用市场 HarmonyOS NEXT 隐私合规及敏感个人信息突出明示规范）
 */
export interface PolicyTextSegment {
  text: string;
  sensitive: boolean;
}

export interface SensitiveInfoItem {
  category: string;
  fields: string;
  purposeAndProtection: string;
}

export interface PolicySection {
  title: string;
  body: string;
  segments: PolicyTextSegment[];
}

export interface ConsentSummaryItem {
  text: string;
  segments: PolicyTextSegment[];
}

export interface PermissionDisclosureItem {
  permission: string;
  name: string;
  usage: string;
  trigger: string;
}

function plainSeg(text: string): PolicyTextSegment {
  return { text: text, sensitive: false };
}

function sensitiveSeg(text: string): PolicyTextSegment {
  return { text: text, sensitive: true };
}

function joinSegments(segments: PolicyTextSegment[]): string {
  let result: string = '';
  for (let i: number = 0; i < segments.length; i++) {
    result += segments[i].text;
  }
  return result;
}

function buildSection(title: string, segments: PolicyTextSegment[]): PolicySection {
  return {
    title: title,
    body: joinSegments(segments),
    segments: segments
  };
}

function buildSummaryItem(segments: PolicyTextSegment[]): ConsentSummaryItem {
  return {
    text: joinSegments(segments),
    segments: segments
  };
}

const CONSENT_ITEMS: ConsentSummaryItem[] = [
  buildSummaryItem([
    plainSeg('个人敏感信息本地处理说明：您主动录入的'),
    sensitiveSeg('金融账户与个人财产信息（资产账户名称与余额、收支流水明细、交易金额与备注、预算及周期还贷记录）'),
    plainSeg('仅保存在您本机应用私有沙箱内；本应用未申请任何联网权限（INTERNET），绝不上传至任何服务器。')
  ]),
  buildSummaryItem([
    plainSeg('生物识别认证说明：仅在您主动开启「隐私应用锁」时，调用系统生物识别权限（ACCESS_BIOMETRIC）由系统安全芯片在本地完成'),
    sensitiveSeg('指纹、面部（人脸）识别特征或锁屏密码核验'),
    plainSeg('，本应用仅接收通过/未通过结果，无法读取或存储任何生物特征原始数据。')
  ]),
  buildSummaryItem([
    plainSeg('未成年人保护与零第三方 SDK：本应用未集成任何广告、统计或商业数据采集 SDK，不面向'),
    sensitiveSeg('不满十四周岁未成年人'),
    plainSeg('主动收集任何个人信息。')
  ]),
  buildSummaryItem([
    plainSeg('自主掌控数据：您可随时在「我的」页面查阅本协议、导出'),
    sensitiveSeg('JSON/CSV 账单备份'),
    plainSeg('、清空全部账单或撤回隐私同意。')
  ])
];

export class PrivacyPolicyContent {
  public static readonly EFFECTIVE_DATE: string = AppConstants.PRIVACY_POLICY_VERSION;
  public static readonly CONTACT_CHANNEL: string = 'GitHub Issues: https://github.com/antigeneeal394/JiYiBiLedger/issues';

  public static readonly SENSITIVE_NOTICE_TITLE: string = '敏感个人信息处理特别明示';
  public static readonly SENSITIVE_NOTICE_INTRO: string =
    '依据《中华人民共和国个人信息保护法》第二十八条及《数据安全技术 敏感个人信息处理安全要求》（GB/T 45574 附录 A），以下以字体加粗、增大字号、醒目红色及下划线突出展示本应用在本地处理或系统侧涉及的个人敏感信息：';

  public static readonly SENSITIVE_INFO_ITEMS: SensitiveInfoItem[] = [
    {
      category: '1. 金融账户与个人财产信息（纯本机离线存储）',
      fields: '银行储蓄卡/信用卡/现金/电子钱包等资产账户名称及余额、收支与转账流水明细（金额、时间、分类、备注）、净资产统计、月度及分类预算、周期固定账单与还贷记录，以及您主动导入/导出的微信与支付宝对账单（CSV）及全量账本备份（JSON）。',
      purposeAndProtection: '处理目的与影响：仅用于本机日常记账、统计分析与个人备份恢复；若泄露可能暴露个人消费习惯与财务状况。保护措施：全部仅存于 HarmonyOS 应用私有沙箱，零联网权限、不上传任何服务器，支持应用锁与隐藏金额/账户/备注脱敏展示。'
    },
    {
      category: '2. 生物识别特征认证（仅系统 TEE 本地校验）',
      fields: '指纹识别特征、面部（人脸）识别特征或设备锁屏认证（权限：ohos.permission.ACCESS_BIOMETRIC）。',
      purposeAndProtection: '处理目的与影响：仅当您手动开启「隐私应用锁」时用于本地解锁保护账本；不开启永不调用。保护措施：认证全程由 HarmonyOS 系统可信执行环境（TEE）完成，本应用仅接收“通过/未通过”布尔结果，绝不采集、读取、留存或传输任何生物特征原始数据。'
    },
    {
      category: '3. 不满十四周岁未成年人的个人信息',
      fields: '不满十四周岁未成年人的个人身份及财务记账信息。',
      purposeAndProtection: '处理目的与保护措施：本应用不面向不满十四周岁未成年人主动收集任何个人信息。如不满十四周岁未成年人在监护人指导下于本机离线使用，请由监护人代为阅读、同意并妥善管理本机账本数据。'
    }
  ];

  public static readonly CONSENT_SUMMARY_ITEMS: ConsentSummaryItem[] = CONSENT_ITEMS;

  public static readonly CONSENT_SUMMARY_POINTS: string[] = [
    CONSENT_ITEMS[0].text,
    CONSENT_ITEMS[1].text,
    CONSENT_ITEMS[2].text,
    CONSENT_ITEMS[3].text
  ];

  public static readonly PERMISSION_DISCLOSURES: PermissionDisclosureItem[] = [
    {
      permission: 'ohos.permission.ACCESS_BIOMETRIC',
      name: '生物特征识别权限（敏感能力调用说明）',
      usage: '用于在您主动开启「隐私应用锁」后，通过系统级安全能力在本地完成指纹、面部（人脸）识别特征或锁屏密码核验，保护本机财务隐私。应用仅接收布尔结果，不读取或保存原始生物特征。',
      trigger: '仅当您在「我的 → 隐私应用锁」手动开启或在解锁页面点击验证时触发，不开启绝不调用。'
    }
  ];

  public static readonly PRIVACY_SECTIONS: PolicySection[] = [
    buildSection('一、引言与核心承诺', [
      plainSeg('《记一笔账》（包名：com.jiyibi.ledger，下称“本应用”）是一款基于 HarmonyOS NEXT 开发的纯本地离线个人记账工具。我们深知财务与个人隐私的重要性，严格遵守《中华人民共和国个人信息保护法》《中华人民共和国网络安全法》《数据安全技术 敏感个人信息处理安全要求》及华为应用市场隐私合规要求。\n'),
      plainSeg('特别提示：对于本应用在本地处理或涉及的'),
      sensitiveSeg('个人敏感信息（包括金融账户与个人财产信息、生物识别特征认证调用及不满十四周岁未成年人个人信息保护规则）'),
      plainSeg('，我们均在本政策中以字体加粗、增大字号、醒目红色及下划线方式予以显著明示。本应用不设云端账号体系、不申请网络通信权限，不会向任何服务器上传、共享或出售您的任何个人信息。')
    ]),
    buildSection('二、我们如何处理您的信息（含敏感个人信息明示）', [
      plainSeg('1. 账本业务数据（属于个人敏感信息）：您主动录入的'),
      sensitiveSeg('金融账户与个人财产信息——包括银行储蓄卡、信用卡、现金及电子钱包等资产账户名称与余额、每一笔收支与转账流水明细（交易金额、时间、分类、备注）、净资产统计、月度及分类预算、周期固定账单与还贷记录'),
      plainSeg('，以及本地问题反馈记录，均通过 HarmonyOS 系统级 RelationalStore 与 Preferences 仅存储于您设备的应用私有沙箱内。为保障跨版本升级安全，应用还会在私有沙箱内自动留存含上述'),
      sensitiveSeg('本地账务敏感信息的升级前安全快照（JSON 快照与数据库备份文件）'),
      plainSeg('。\n2. 偏好配置信息：您的主题配色方案、深浅外观模式、默认币种、自定义离线汇率与金额隐藏开关仅保存在本机沙箱，用于提供一致的界面体验与桌面服务卡片显示。\n3. 零联网上传与零无关敏感信息采集：本应用未申请 ohos.permission.INTERNET 权限，不会收集'),
      sensitiveSeg('身份证号码、银行卡完整卡号与交易密码、网页浏览信息、通讯录、精准地理位置、相机、麦克风或设备 IMEI/OAID/MAC 地址'),
      plainSeg('等无关信息，也不读取系统剪贴板数据（仅在您主动点击「复制诊断信息」「复制发布页网址」「通过 GitHub/邮件提交反馈」或打开更新页失败兜底时向系统剪贴板写入您确认的文本）。')
    ]),
    buildSection('三、系统权限调用说明（含生物识别敏感信息明示）', [
      plainSeg('本应用严格遵循最小必要原则，仅声明 1 项系统权限：\n• 生物特征识别权限（ohos.permission.ACCESS_BIOMETRIC）：仅在您主动开启「隐私应用锁」功能后，调用系统 @kit.UserAuthenticationKit 安全组件完成本地'),
      sensitiveSeg('指纹识别特征、面部（人脸）识别特征或锁屏密码核验'),
      plainSeg('。上述'),
      sensitiveSeg('生物识别特征认证'),
      plainSeg('全程由 HarmonyOS 系统可信执行环境（TEE）在设备端完成，本应用仅接收“通过/未通过”的布尔结果，绝不采集、读取、存储或对外传输您的任何生物特征原始数据；若不开启应用锁，永不调用该权限。')
    ]),
    buildSection('四、文件导入导出、系统云备份、海报分享与检查更新说明', [
      plainSeg('1. 本地与华为云盘文件读写：当您主动点击「导出全量备份（JSON）」「从 JSON 备份恢复」「备份到华为云盘」「从华为云盘恢复」「导入 CSV 账单」或「导出账单为 CSV」时，本应用仅调起 HarmonyOS 系统文件选择器（DocumentViewPicker），仅读写您亲自选定或确认保存的单个文件（可能包含您本人的'),
      sensitiveSeg('微信/支付宝对账单流水、资产账户余额与交易记录等个人财产敏感信息'),
      plainSeg('），不扫描设备其他目录。请您妥善保管已导出的备份与对账单文件。\n2. 系统云备份与手机克隆：本应用接入 HarmonyOS 系统级 BackupExtensionAbility 扩展能力。仅当您本人在系统「设置 → 云空间 → 云备份」中开启备份或主动使用「手机克隆」时，由 HarmonyOS 系统备份框架将账本沙箱数据（含'),
      sensitiveSeg('本地账务数据库与升级前安全备份文件 pre_v*.db'),
      plainSeg('）加密备份至您的个人华为云空间或迁移至新机，本应用不经手您的华为账号及任何第三方服务器。\n3. 账单图片海报保存与系统分享：当您主动在海报预览中点击「保存图片」时，本应用通过 HarmonyOS ArkUI 安全控件（SaveButton）获取单次临时授权并将当前海报写入系统相册，不申请相册常驻读写权限，也不会读取您相册中的任何已有照片；当您点击「分享海报」时，仅在应用私有缓存目录（cacheDir/share_posters）生成临时 PNG 海报图片并通过系统 Share Kit（@kit.ShareKit）传递给您亲自选定的目标应用。由于海报可能展示您的'),
      sensitiveSeg('交易金额、资产账户名称及账单备注等个人财务敏感信息'),
      plainSeg('，我们内置了「隐藏金额」「隐藏账户」「隐藏备注」三项一键脱敏开关，未接入任何第三方社交分享 SDK。\n4. 检查更新与外部反馈：当您主动点击「检查更新」时，由系统华为应用市场组件（@kit.StoreKit）提供版本查询；当您主动选择复制反馈或通过浏览器提交 GitHub Issue / 发送邮件反馈时，若勾选附带诊断信息，报告仅包含应用版本、系统版本、API 级别与设备型号/类型等基础环境参数（绝不包含任何账单明细与金额），复制操作会写入完整反馈报告（含您自行选填的'),
      sensitiveSeg('联系方式'),
      plainSeg('）。外链提交将把脱敏标题与正文作为 URL 参数预填至公开页面或邮件草稿。')
    ]),
    buildSection('五、第三方 SDK 接入情况', [
      plainSeg('本应用完全基于 HarmonyOS 官方原生 ArkUI 与系统 Kit 开发，未接入任何第三方统计、广告、推送、崩溃上报或社交分享 SDK。图标资源采用本地打包的开源矢量图标库 RemixIcon（Apache-2.0 协议），无需任何在线加载。')
    ]),
    buildSection('六、您的权利（查阅、导出、删除与撤回同意）', [
      plainSeg('您对本机全部'),
      sensitiveSeg('个人财产与金融账务敏感信息'),
      plainSeg('拥有 100% 控制权：\n1. 查阅与复制：您可随时在应用内查阅全部账单，或通过「导出全量备份（JSON）」「导出账单为 CSV」「华为云备份与多端同步」带走全部数据。\n2. 更正与删除：您可随时修改/删除任意单笔账单、账户、分类，或在「我的 → 清空全部账单记录」一键清除全部流水及对应 JSON 安全快照；卸载本应用将由系统彻底删除沙箱内所有本地数据（含历史升级数据库备份）。\n3. 撤回隐私同意：您可随时在「我的 → 隐私政策与用户协议 → 权限与关于」中点击「撤回隐私政策同意并退出」，撤回后本应用将立即退出并在下次启动时重新征得您的同意（不会擅自删除您已记录的本地账单）。')
    ]),
    buildSection('七、未成年人保护与政策更新', [
      plainSeg('本应用高度重视未成年人隐私保护，绝不面向'),
      sensitiveSeg('不满十四周岁未成年人（儿童）'),
      plainSeg('主动收集任何'),
      sensitiveSeg('未成年人个人信息'),
      plainSeg('。若'),
      sensitiveSeg('不满十四周岁未成年人'),
      plainSeg('确需在本地离线记账，须在父母或其他监护人的陪同、指导与明示同意下使用，并由监护人代为管理本机账本数据。如未来版本因新增功能需调整本隐私政策或扩大敏感个人信息处理范围，我们将在应用更新后通过显著方式重新提示并征得您的明示同意。\n生效与更新日期：' +
        AppConstants.PRIVACY_POLICY_VERSION + '\n联系与反馈渠道：GitHub Issues: https://github.com/antigeneeal394/JiYiBiLedger/issues')
    ])
  ];

  public static readonly TERMS_SECTIONS: PolicySection[] = [
    buildSection('一、服务说明', [
      plainSeg('《记一笔账》向您提供日常收支记录、多账户管理、月度/分类预算、周期固定账单、月度与年度对比图表、离线多币种汇率换算、动态主题换肤、华为系统云备份与云盘同步、本地 JSON/CSV 备份导入导出以及 5 款 HarmonyOS 桌面服务卡片等个人财务记录功能。')
    ]),
    buildSection('二、本地数据责任与备份提示', [
      plainSeg('因本应用坚持纯本地离线存储、不运营云端账本服务器，建议您在手机系统设置中开启华为云空间自动备份，或在更换手机、恢复出厂设置、卸载应用前，通过「我的 → 华为云备份与多端同步 / 导出全量备份（JSON）」及时自行留存备份文件。因设备损坏、丢失或未备份卸载导致的数据丢失，本应用无法从开发者服务器为您找回。')
    ]),
    buildSection('三、合规使用与免责声明', [
      plainSeg('本应用内的统计图表、净资产汇总、离线参考汇率、预算提示及周期入账提醒仅作为个人记账参考工具，不构成任何投资、外汇交易、理财、税务或法律建议。请您妥善保管已导出的本地或云盘备份及 CSV 明细文件，防止财务信息泄露。')
    ]),
    buildSection('四、知识产权与开源致谢', [
      plainSeg('本应用的界面设计、源代码与文档受相关知识产权法律保护。内置界面矢量图标源自开源项目 RemixIcon（遵循 Apache License 2.0 许可协议），特此致谢。')
    ])
  ];
}
