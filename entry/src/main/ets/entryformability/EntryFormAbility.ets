import { Want } from '@kit.AbilityKit';
import { formBindingData, FormExtensionAbility, formInfo } from '@kit.FormKit';
import { FormSyncManager } from '../common/utils/FormSyncManager';
import { Logger } from '../common/utils/Logger';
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
  isWide: boolean;
  isLarge: boolean;
}

/**
 * 《记一笔账》桌面服务卡片 FormExtensionAbility
 * 统一承载 4 类卡片（月度预算、极速分类记账、净资产账户、月度收支统计），支持 2×2 / 2×4 / 4×4
 */
export default class EntryFormAbility extends FormExtensionAbility {
  public onAddForm(want: Want): formBindingData.FormBindingData {
    const formId: string = this.extractFormId(want);
    const dimension: number = this.extractDimension(want);
    const isWide: boolean = dimension >= 3; // 3 = 2*4, 4 = 4*4
    const isLarge: boolean = dimension >= 4; // 4 = 4*4

    const now: Date = new Date();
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
      isWide: isWide,
      isLarge: isLarge
    };

    if (formId.length > 0) {
      this.registerAndRefreshAsync(formId);
    }
    Logger.info('EntryFormAbility', `onAddForm id=${formId} dimension=${dimension}`);
    return formBindingData.createFormBindingData(initialData);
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
      .init(this.context)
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
    PreferencesManager.getInstance()
      .init(this.context)
      .then(() => PreferencesManager.getInstance().addFormId(formId))
      .then(() => RdbHelper.getInstance().init(this.context))
      .then(() => FormSyncManager.syncSingleWidget(formId))
      .catch((err: Error) => {
        Logger.warn('EntryFormAbility', `Async widget refresh failed: ${err.message}`);
      });
  }
}
