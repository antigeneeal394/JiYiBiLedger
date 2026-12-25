/**
 * CSV 导出行结构
 */
export interface CsvTransactionRow {
  dateTime: string;
  typeLabel: string;
  categoryName: string;
  accountName: string;
  toAccountName: string;
  amount: string;
  note: string;
}

/**
 * RFC 4180 CSV 格式化工具（含 UTF-8 BOM 以兼容 Excel 中文打开）
 */
export class CsvFormatter {
  public static escapeField(raw: string): string {
    const needsQuote: boolean =
      raw.indexOf(',') >= 0 ||
      raw.indexOf('"') >= 0 ||
      raw.indexOf('\n') >= 0 ||
      raw.indexOf('\r') >= 0;
    if (!needsQuote) {
      return raw;
    }
    const escaped: string = raw.replace(/"/g, '""');
    return `"${escaped}"`;
  }

  public static escapeFormulaField(raw: string): string {
    const firstChar: string = raw.length > 0 ? raw.charAt(0) : '';
    const neutralized: string =
      firstChar === '=' ||
      firstChar === '+' ||
      firstChar === '-' ||
      firstChar === '@' ||
      firstChar === '\t' ||
      firstChar === '\r'
        ? `'${raw}`
        : raw;
    return CsvFormatter.escapeField(neutralized);
  }

  public static buildCsvContent(rows: CsvTransactionRow[]): string {
    const header: string = '日期时间,类型,分类,账户,转入账户,金额,备注';
    const lines: string[] = [header];
    for (let i: number = 0; i < rows.length; i++) {
      const r: CsvTransactionRow = rows[i];
      const cols: string[] = [
        CsvFormatter.escapeFormulaField(r.dateTime),
        CsvFormatter.escapeFormulaField(r.typeLabel),
        CsvFormatter.escapeFormulaField(r.categoryName),
        CsvFormatter.escapeFormulaField(r.accountName),
        CsvFormatter.escapeFormulaField(r.toAccountName),
        CsvFormatter.escapeField(r.amount),
        CsvFormatter.escapeFormulaField(r.note)
      ];
      lines.push(cols.join(','));
    }
    // 前置 UTF-8 BOM (\uFEFF)，确保表格软件打开不乱码
    return '\uFEFF' + lines.join('\r\n');
  }
}
