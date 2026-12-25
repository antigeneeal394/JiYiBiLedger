import { TransactionType } from '../../model/TransactionModel';
import { DateUtils } from './DateUtils';
import { FormatUtils } from './FormatUtils';

export class ParsedCsvTransaction {
  public occurredAt: number = 0;
  public transactionType: TransactionType = TransactionType.EXPENSE;
  public amount: number = 0;
  public categoryHint: string = '';
  public accountHint: string = '';
  public toAccountHint: string = '';
  public note: string = '';
}

export class ParsedCsvBatch {
  public detectedSource: string = '标准账单';
  public rows: ParsedCsvTransaction[] = [];
  public skippedInvalidCount: number = 0;
}

interface KeywordCategoryRule {
  categoryName: string;
  keywords: string[];
}

enum CsvSourceKind {
  STANDARD = 0,
  WECHAT = 1,
  ALIPAY = 2,
  GENERIC = 3
}

const EXPENSE_SPECIFIC_RULES: KeywordCategoryRule[] = [
  { categoryName: '日用购物', keywords: ['天猫', '小红书'] },
  { categoryName: '交通出行', keywords: ['美团单车', '美团打车'] },
  { categoryName: '医疗健康', keywords: ['美团买药'] },
  { categoryName: '餐饮', keywords: ['热狗'] }
];

const EXPENSE_CATEGORY_RULES: KeywordCategoryRule[] = [
  { categoryName: '饮品零食', keywords: ['咖啡', '星巴克', '瑞幸', '喜茶', '霸王茶姬', '蜜雪', '奶茶', '饮品', '零食', '面包', '甜品', '蛋糕', '茶饮'] },
  { categoryName: '餐饮', keywords: ['餐', '饭', '美食', '外卖', '美团', '饿了么', '火锅', '烧烤', '麦当劳', '肯德基', '面馆', '食堂', '早餐', '午餐', '晚餐', '快餐'] },
  { categoryName: '交通出行', keywords: ['地铁', '公交', '滴滴', '打车', '出行', '高德', '加油', '停车', '高速', '铁路', '12306', '机票', '航空', '单车', '交通'] },
  { categoryName: '居住水电', keywords: ['房租', '物业', '水费', '电费', '燃气', '宽带', '水电', '供暖', '居住', '租房', '家居'] },
  { categoryName: '服饰美容', keywords: ['服饰', '衣服', '鞋', '美容', '理发', '美发', '护肤', '化妆', '优衣库', '装扮'] },
  { categoryName: '休闲娱乐', keywords: ['电影', '游戏', '娱乐', 'ktv', '演出', '音乐', '视频', '会员', 'netflix', 'spotify', 'steam', '网吧', '游乐'] },
  { categoryName: '医疗健康', keywords: ['医院', '药店', '医疗', '挂号', '体检', '医保', '诊所', '牙科', '健身', '药房'] },
  { categoryName: '学习办公', keywords: ['书', '课程', '教育', '培训', '学习', '办公', '文具', '打印', '知乎', '得到'] },
  { categoryName: '通讯数码', keywords: ['话费', '流量', '电信', '联通', '移动', '数码', '手机', '电脑', '配件', '苹果', '华为', 'icloud', '云空间'] },
  { categoryName: '人情往来', keywords: ['红包', '礼金', '礼物', '请客', '份子', '亲友', '人情', '转账给'] },
  { categoryName: '旅行度假', keywords: ['酒店', '民宿', '携程', '去哪儿', '飞猪', '景点', '门票', '旅游', '旅行', '度假'] },
  { categoryName: '宠物爱宠', keywords: ['猫', '狗', '宠物', '猫粮', '狗粮', '猫砂', '宠物医院'] },
  { categoryName: '日用购物', keywords: ['超市', '便利店', '京东', '淘宝', '天猫', '拼多多', '山姆', '盒马', '日用', '购物', '百货', '沃尔玛', '全家', '7-11', '罗森'] }
];

const INCOME_CATEGORY_RULES: KeywordCategoryRule[] = [
  { categoryName: '工资薪金', keywords: ['工资', '薪水', '薪资', '发薪', '代发', '薪酬'] },
  { categoryName: '奖金补贴', keywords: ['奖金', '补贴', '津贴', '年终奖', '绩效', '红包'] },
  { categoryName: '理财收益', keywords: ['理财', '收益', '分红', '利息', '余额宝', '基金', '股票', '债券'] },
  { categoryName: '报销退款', keywords: ['报销', '退款', '理赔', '退税', '返现', '赔付'] },
  { categoryName: '兼职副业', keywords: ['兼职', '副业', '稿费', '外包', '咨询费', '劳务'] }
];

/**
 * 多格式账单 CSV 解析器：自动识别《记一笔账》标准格式、微信支付账单与支付宝账单
 */
export class CsvImportParser {
  /**
   * 遵循 RFC 4180 解析 CSV 文本为二维字符串数组（支持 BOM、引号内逗号与转义双引号）
   */
  public static parseCsvRows(rawText: string): string[][] {
    const text: string = rawText.replace(/^\uFEFF/, '');
    const rows: string[][] = [];
    let currentRow: string[] = [];
    let currentCell: string = '';
    let inQuotes: boolean = false;

    for (let i: number = 0; i < text.length; i++) {
      const ch: string = text.charAt(i);
      if (inQuotes) {
        if (ch === '"') {
          if (i + 1 < text.length && text.charAt(i + 1) === '"') {
            currentCell += '"';
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          currentCell += ch;
        }
      } else {
        if (ch === '"' && currentCell.trim().length === 0) {
          currentCell = '';
          inQuotes = true;
        } else if (ch === ',') {
          currentRow.push(currentCell.trim());
          currentCell = '';
        } else if (ch === '\r') {
          if (i + 1 < text.length && text.charAt(i + 1) === '\n') {
            i++;
          }
          currentRow.push(currentCell.trim());
          if (!CsvImportParser.isRowEmpty(currentRow)) {
            rows.push(currentRow);
          }
          currentRow = [];
          currentCell = '';
        } else if (ch === '\n') {
          currentRow.push(currentCell.trim());
          if (!CsvImportParser.isRowEmpty(currentRow)) {
            rows.push(currentRow);
          }
          currentRow = [];
          currentCell = '';
        } else {
          currentCell += ch;
        }
      }
    }

    if (inQuotes) {
      throw new Error('CSV 文件存在未闭合的双引号，请检查文件格式');
    }
    currentRow.push(currentCell.trim());
    if (!CsvImportParser.isRowEmpty(currentRow)) {
      rows.push(currentRow);
    }
    return rows;
  }

  public static parseStatement(csvText: string): ParsedCsvBatch {
    const batch: ParsedCsvBatch = new ParsedCsvBatch();
    const rows: string[][] = CsvImportParser.parseCsvRows(csvText);
    if (rows.length < 2) {
      throw new Error('CSV 文件为空或不包含有效账单数据');
    }

    let headerRowIdx: number = -1;
    let sourceKind: CsvSourceKind = CsvSourceKind.GENERIC;
    const scanLimit: number = Math.min(rows.length, 40);

    for (let i: number = 0; i < scanLimit; i++) {
      const joined: string = rows[i].join('|');
      if (joined.indexOf('日期时间') >= 0 && joined.indexOf('类型') >= 0 && joined.indexOf('金额') >= 0) {
        headerRowIdx = i;
        sourceKind = CsvSourceKind.STANDARD;
        batch.detectedSource = '记一笔账标准 CSV';
        break;
      }
      if (joined.indexOf('交易时间') >= 0 && joined.indexOf('交易对方') >= 0 &&
        (joined.indexOf('金额(元)') >= 0 || joined.indexOf('金额（元）') >= 0 || joined.indexOf('商品') >= 0) &&
        joined.indexOf('商品说明') < 0 && joined.indexOf('商品名称') < 0) {
        headerRowIdx = i;
        sourceKind = CsvSourceKind.WECHAT;
        batch.detectedSource = '微信支付账单';
        break;
      }
      if ((joined.indexOf('交易时间') >= 0 || joined.indexOf('交易创建时间') >= 0) &&
        (joined.indexOf('商品说明') >= 0 || joined.indexOf('商品名称') >= 0) &&
        joined.indexOf('收/支') >= 0) {
        headerRowIdx = i;
        sourceKind = CsvSourceKind.ALIPAY;
        batch.detectedSource = '支付宝账单';
        break;
      }
    }

    if (headerRowIdx < 0) {
      for (let i: number = 0; i < scanLimit; i++) {
        const joined: string = rows[i].join('|');
        if ((joined.indexOf('时间') >= 0 || joined.indexOf('日期') >= 0) && joined.indexOf('金额') >= 0) {
          headerRowIdx = i;
          sourceKind = CsvSourceKind.GENERIC;
          batch.detectedSource = '通用 CSV 账单';
          break;
        }
      }
    }

    if (headerRowIdx < 0) {
      throw new Error('未能识别 CSV 表头，支持记一笔账导出文件、微信支付账单与支付宝账单');
    }

    const header: string[] = rows[headerRowIdx];
    const colTime: number = CsvImportParser.findCol(header, ['日期时间', '交易时间', '交易创建时间', '时间', '日期']);
    const colType: number = CsvImportParser.findCol(header, ['收/支', '收支', '类型']);
    const colCategory: number = CsvImportParser.findCol(header, ['分类', '交易分类', '交易类型']);
    const colAccount: number = CsvImportParser.findCol(header, ['账户', '支付方式', '收/付款方式']);
    const colToAccount: number = CsvImportParser.findCol(header, ['转入账户']);
    const colAmount: number = CsvImportParser.findCol(header, ['金额(元)', '金额（元）', '金额']);
    const colNote: number = CsvImportParser.findCol(header, ['备注']);
    const colMerchant: number = CsvImportParser.findCol(header, ['交易对方']);
    const colProduct: number = CsvImportParser.findCol(header, ['商品说明', '商品名称', '商品']);
    const colStatus: number = CsvImportParser.findCol(header, ['当前状态', '交易状态']);

    for (let i: number = headerRowIdx + 1; i < rows.length; i++) {
      const row: string[] = rows[i];
      if (row.length <= Math.max(colTime, colAmount)) {
        batch.skippedInvalidCount++;
        continue;
      }

      const timeStr: string = CsvImportParser.getCell(row, colTime);
      const occurredAt: number = DateUtils.parseFlexibleDateTime(timeStr);
      if (occurredAt <= 0) {
        batch.skippedInvalidCount++;
        continue;
      }

      const statusStr: string = CsvImportParser.getCell(row, colStatus);
      if (CsvImportParser.isIgnoredStatus(statusStr)) {
        batch.skippedInvalidCount++;
        continue;
      }

      const amountRaw: string = CsvImportParser.getCell(row, colAmount);
      const parsedAmount: number = CsvImportParser.parseMoneyString(amountRaw);
      if (parsedAmount <= 0) {
        batch.skippedInvalidCount++;
        continue;
      }

      const typeStr: string = CsvImportParser.getCell(row, colType);
      const parsedType: number = CsvImportParser.parseType(typeStr, amountRaw);
      if (parsedType < 0) {
        batch.skippedInvalidCount++;
        continue;
      }

      const item: ParsedCsvTransaction = new ParsedCsvTransaction();
      item.occurredAt = occurredAt;
      item.transactionType = parsedType as TransactionType;
      item.amount = parsedAmount;
      item.categoryHint = CsvImportParser.getCell(row, colCategory);
      item.toAccountHint = CsvImportParser.getCell(row, colToAccount);

      const rawAcc: string = CsvImportParser.getCell(row, colAccount);
      if (rawAcc.length > 0 && rawAcc !== '/') {
        item.accountHint = rawAcc;
      } else if (sourceKind === CsvSourceKind.WECHAT) {
        item.accountHint = '微信零钱';
      } else if (sourceKind === CsvSourceKind.ALIPAY) {
        item.accountHint = '支付宝';
      }

      if (sourceKind === CsvSourceKind.STANDARD) {
        item.note = CsvImportParser.getCell(row, colNote);
      } else {
        const merchant: string = CsvImportParser.cleanPlaceholder(CsvImportParser.getCell(row, colMerchant));
        const product: string = CsvImportParser.cleanPlaceholder(CsvImportParser.getCell(row, colProduct));
        const extraNote: string = CsvImportParser.cleanPlaceholder(CsvImportParser.getCell(row, colNote));
        item.note = CsvImportParser.composeNote(merchant, product, extraNote);
      }

      batch.rows.push(item);
    }

    return batch;
  }

  /**
   * 根据原始分类字段与备注关键词智能推断内置分类名称
   */
  public static inferCategoryName(type: TransactionType, categoryHint: string, note: string): string {
    if (type === TransactionType.TRANSFER) {
      return '账户转账';
    }
    const combined: string = `${categoryHint} ${note}`.toLowerCase();
    if (type !== TransactionType.INCOME) {
      for (let i: number = 0; i < EXPENSE_SPECIFIC_RULES.length; i++) {
        const spec: KeywordCategoryRule = EXPENSE_SPECIFIC_RULES[i];
        for (let j: number = 0; j < spec.keywords.length; j++) {
          if (combined.indexOf(spec.keywords[j]) >= 0) {
            return spec.categoryName;
          }
        }
      }
    }
    const rules: KeywordCategoryRule[] = type === TransactionType.INCOME
      ? INCOME_CATEGORY_RULES
      : EXPENSE_CATEGORY_RULES;

    for (let i: number = 0; i < rules.length; i++) {
      const rule: KeywordCategoryRule = rules[i];
      for (let j: number = 0; j < rule.keywords.length; j++) {
        if (combined.indexOf(rule.keywords[j]) >= 0) {
          return rule.categoryName;
        }
      }
    }
    return type === TransactionType.INCOME ? '其他收入' : '其他支出';
  }

  /**
   * 生成按分钟对齐的账单去重指纹（同一分钟 + 同类型 + 同金额 + 同备注视为重复）
   */
  public static buildFingerprint(
    occurredAt: number,
    type: TransactionType,
    amount: number,
    note: string
  ): string {
    const minuteBucket: number = Math.floor(occurredAt / 60000);
    return `${minuteBucket}|${type}|${FormatUtils.roundCurrency(amount).toFixed(2)}|${note.trim()}`;
  }

  private static isRowEmpty(row: string[]): boolean {
    for (let i: number = 0; i < row.length; i++) {
      if (row[i].trim().length > 0) {
        return false;
      }
    }
    return true;
  }

  private static findCol(header: string[], candidates: string[]): number {
    for (let c: number = 0; c < candidates.length; c++) {
      const target: string = candidates[c];
      for (let i: number = 0; i < header.length; i++) {
        if (header[i].trim() === target) {
          return i;
        }
      }
    }
    for (let c: number = 0; c < candidates.length; c++) {
      const target: string = candidates[c];
      for (let i: number = 0; i < header.length; i++) {
        if (header[i].trim().indexOf(target) >= 0) {
          return i;
        }
      }
    }
    return -1;
  }

  private static getCell(row: string[], index: number): string {
    if (index < 0 || index >= row.length) {
      return '';
    }
    return row[index].trim();
  }

  private static cleanPlaceholder(val: string): string {
    if (val === '/' || val === '-' || val === '--') {
      return '';
    }
    return val;
  }

  private static composeNote(merchant: string, product: string, extraNote: string): string {
    const parts: string[] = [];
    if (merchant.length > 0) {
      parts.push(merchant);
    }
    if (product.length > 0 && product !== merchant) {
      parts.push(product);
    }
    if (extraNote.length > 0 && extraNote !== merchant && extraNote !== product) {
      parts.push(extraNote);
    }
    return Array.from(parts.join(' · ')).slice(0, 60).join('');
  }

  private static isIgnoredStatus(status: string): boolean {
    if (status.length === 0) {
      return false;
    }
    if (status.indexOf('部分退款') >= 0 || /已退款\s*[（(]/.test(status)) {
      return false;
    }
    return status.indexOf('已退款') >= 0 ||
      status.indexOf('退款成功') >= 0 ||
      status.indexOf('已全额退款') >= 0 ||
      status.indexOf('交易关闭') >= 0 ||
      status.indexOf('已关闭') >= 0 ||
      status.indexOf('已撤回') >= 0 ||
      status.indexOf('已取消') >= 0 ||
      status.indexOf('待付款') >= 0 ||
      status.indexOf('未支付') >= 0 ||
      status.indexOf('失败') >= 0;
  }

  private static parseMoneyString(raw: string): number {
    const cleaned: string = raw
      .replace(/JP¥|HK\$|US\$|NT\$|[¥￥$€£₩,\s]/gi, '')
      .replace(/元/g, '');
    if (cleaned.length === 0 || !/^[+-]?\d+(?:\.\d+)?$/.test(cleaned)) {
      return 0;
    }
    const parsed: number = Number(cleaned);
    if (!Number.isFinite(parsed) || parsed === 0 || Math.abs(parsed) > 1e12) {
      return 0;
    }
    return FormatUtils.roundCurrency(Math.abs(parsed));
  }

  private static parseType(typeStr: string, amountRaw: string): number {
    const t: string = typeStr.trim();
    if (t.indexOf('不计收支') >= 0 || t === '/' || t.indexOf('中性') >= 0) {
      return -1;
    }
    if (t.indexOf('支出') >= 0) {
      return TransactionType.EXPENSE;
    }
    if (t.indexOf('收入') >= 0) {
      return TransactionType.INCOME;
    }
    if (t.indexOf('转账') >= 0) {
      return TransactionType.TRANSFER;
    }
    if (amountRaw.trim().startsWith('-')) {
      return TransactionType.EXPENSE;
    }
    if (amountRaw.trim().startsWith('+')) {
      return TransactionType.INCOME;
    }
    return TransactionType.EXPENSE;
  }
}
