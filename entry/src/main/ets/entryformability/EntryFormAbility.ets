import { ConfigurationConstant, Want } from '@kit.AbilityKit';
import { formBindingData, FormExtensionAbility, formInfo } from '@kit.FormKit';
import { AppConstants } from '../common/constants/AppConstants';
import { ResolvedThemeTokens, ThemeManager } from '../common/theme/ThemeManager';
import { DateUtils } from '../common/utils/DateUtils';
import { FormSyncManager } from '../common/utils/FormSyncManager';
import { Logger } from '../common/utils/Logger';
import { LedgerRepository } from '../data/LedgerRepository';
import { PreferencesManager } from '../data/PreferencesManager';
import { RdbHelper } from '../data/RdbHelper';

interface InitialCardPayload {
  monthLabel: string;
  monthExpenseText: string;
  monthIncomeText: string;
  monthBalanceText: string;
  todayExpenseText: string;
  budgetRemainingText: string;
  budgetPercent: number;
  isOverBudget: boolean;
  recordCount: number;
  updatedTime: string;
  netWorthText: string;
  totalAssetsText: string;
  totalLiabilitiesText: string;
  accountCount: number;
  calMonthTitle: string;
  calActiveDays: number;
  calCells: string[];
  calWeekCells: string[];
  themePrimary: string;
  themePrimarySoft: string;
  themeGradStart: string;
  themeGradMid: string;
  themeGradEnd: string;
  themeTimeSlotLabel: string;
  isWide: boolean;
  isLarge: boolean;
}

/**
 * 《记一笔账》桌面服务卡片 FormExtensionAbility
 * 统一承载 5 类卡片（月度预算、极速分类记账、净资产账户、月度收支统计、消费热力日历），支持 2×2 / 2×4 / 4×4
 */
export default class EntryFormAbility extends FormExtensionAbility {
  public onAddForm(want: Want): formBindingData.FormBindingData {
    const formId: string = this.extractFormId(want);
    const dimension: number = this.extractDimension(want);
    const isWide: boolean = dimension >= 3; // 3 = 2*4, 4 = 4*4
    const isLarge: boolean = dimension >= 4; // 4 = 4*4

    const now: Date = new Date();
    this.syncSystemDarkFromContext();
    const tokens: ResolvedThemeTokens = ThemeManager.getCurrentTokens(now.getTime());
    const initialData: InitialCardPayload = {
      monthLabel: `${now.getMonth() + 1}月支出`,
      monthExpenseText: '¥0.00',
      monthIncomeText: '¥0.00',
      monthBalanceText: '¥0.00',
      todayExpenseText: '¥0.00',
      budgetRemainingText: '正在同步...',
      budgetPercent: 0,
      isOverBudget: false,
      recordCount: 0,
      updatedTime: '',
      netWorthText: '¥0.00',
      totalAssetsText: '¥0.00',
      totalLiabilitiesText: '¥0.00',
      accountCount: 0,
      calMonthTitle: `${now.getFullYear()}年${now.getMonth() + 1}月`,
      calActiveDays: 0,
      calCells: this.buildInitialMonthCells(now),
      calWeekCells: this.buildInitialWeekCells(now),
      themePrimary: tokens.primary,
      themePrimarySoft: tokens.primarySoft,
      themeGradStart: tokens.gradStart,
      themeGradMid: tokens.gradMid,
      themeGradEnd: tokens.gradEnd,
      themeTimeSlotLabel: tokens.timeSlotLabel,
      isWide: isWide,
      isLarge: isLarge
    };

    if (formId.length > 0) {
      this.registerAndRefreshAsync(formId);
    }
    Logger.info('EntryFormAbility', `onAddForm id=${formId} dimension=${dimension}`);
    return formBindingData.createFormBindingData(initialData);
  }

  private syncSystemDarkFromContext(): void {
    if (this.context !== undefined &&
      this.context.config !== undefined &&
      this.context.config.colorMode !== undefined &&
      this.context.config.colorMode !== ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET) {
      const isDark: boolean = this.context.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
      AppStorage.setOrCreate<boolean>(AppConstants.KEY_SYSTEM_IS_DARK, isDark);
    }
  }

  private buildInitialMonthCells(now: Date): string[] {
    const year: number = now.getFullYear();
    const month: number = now.getMonth() + 1;
    const todayDay: number = now.getDate();
    const firstDow: number = new Date(year, month - 1, 1).getDay();
    const totalDays: number = new Date(year, month, 0).getDate();
    const cells: string[] = [];
    for (let i: number = 0; i < firstDow; i++) {
      cells.push('');
    }
    for (let d: number = 1; d <= totalDays; d++) {
      const key: string = `${year}-${DateUtils.pad2(month)}-${DateUtils.pad2(d)}`;
      cells.push(`${d}||n|${d === todayDay ? '1' : '0'}|0|${key}`);
    }
    while (cells.length % 7 !== 0) {
      cells.push('');
    }
    return cells;
  }

  private buildInitialWeekCells(now: Date): string[] {
    const wkLabels: string[] = ['日', '一', '二', '三', '四', '五', '六'];
    const year: number = now.getFullYear();
    const month: number = now.getMonth() + 1;
    const todayKey: string = `${year}-${DateUtils.pad2(month)}-${DateUtils.pad2(now.getDate())}`;
    const sunday: Date = new Date(year, month - 1, now.getDate() - now.getDay());
    const cells: string[] = [];
    for (let i: number = 0; i < 7; i++) {
      const d: Date = new Date(sunday.getFullYear(), sunday.getMonth(), sunday.getDate() + i);
      const key: string = `${d.getFullYear()}-${DateUtils.pad2(d.getMonth() + 1)}-${DateUtils.pad2(d.getDate())}`;
      const inMonth: string = (d.getFullYear() === year && (d.getMonth() + 1) === month) ? '1' : '0';
      cells.push(`${wkLabels[i]}|${d.getDate()}||n|${key === todayKey ? '1' : '0'}|0|${key}|${inMonth}`);
    }
    return cells;
  }

  public onUpdateForm(formId: string): void {
    Logger.info('EntryFormAbility', `onUpdateForm id=${formId}`);
    this.registerAndRefreshAsync(formId);
  }

  public onFormEvent(formId: string, message: string): void {
    Logger.info('EntryFormAbility', `onFormEvent id=${formId} msg=${message}`);
    this.registerAndRefreshAsync(formId);
  }

  public onRemoveForm(formId: string): void {
    Logger.info('EntryFormAbility', `onRemoveForm id=${formId}`);
    PreferencesManager.getInstance()
      .init(this.context, false)
      .then(() => PreferencesManager.getInstance().refreshFromDisk(this.context, false))
      .then(() => PreferencesManager.getInstance().removeFormId(formId))
      .catch((err: Error) => {
        Logger.warn('EntryFormAbility', `removeFormId failed: ${err.message}`);
      });
  }

  public onAcquireFormState(_want: Want): formInfo.FormState {
    return formInfo.FormState.READY;
  }

  private extractFormId(want: Want): string {
    if (want.parameters === undefined) {
      return '';
    }
    const raw: Object | undefined = want.parameters[formInfo.FormParam.IDENTITY_KEY];
    if (typeof raw === 'string') {
      return raw;
    }
    if (typeof raw === 'number') {
      return `${raw}`;
    }
    return '';
  }

  private extractDimension(want: Want): number {
    if (want.parameters === undefined) {
      return 3;
    }
    const raw: Object | undefined = want.parameters[formInfo.FormParam.DIMENSION_KEY];
    if (typeof raw === 'number') {
      return raw;
    }
    return 3;
  }

  private registerAndRefreshAsync(formId: string): void {
    this.syncSystemDarkFromContext();
    PreferencesManager.getInstance()
      .init(this.context, false)
      .then(async () => {
        await PreferencesManager.getInstance().refreshFromDisk(this.context, false);
        await PreferencesManager.getInstance().addFormId(formId);
        const privacyAgreed: boolean = await PreferencesManager.getInstance().getPrivacyAgreed();
        if (!privacyAgreed) {
          Logger.info('EntryFormAbility', 'Deferred widget RDB sync until privacy policy consent');
          return;
        }
        await RdbHelper.getInstance().init(this.context);
        LedgerRepository.getInstance().invalidateMetaCache();
        await FormSyncManager.syncSingleWidget(formId);
      })
      .catch((err: Error) => {
        Logger.warn('EntryFormAbility', `Async widget refresh failed: ${err.message}`);
      });
  }
}
