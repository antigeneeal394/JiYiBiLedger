import { Want } from '@kit.AbilityKit';
import { formBindingData, FormExtensionAbility, formInfo } from '@kit.FormKit';
import { FormSyncManager } from '../common/utils/FormSyncManager';
import { Logger } from '../common/utils/Logger';
import { PreferencesManager } from '../data/PreferencesManager';
import { RdbHelper } from '../data/RdbHelper';

interface InitialCardPayload {
  monthLabel: string;
  monthExpenseText: string;
  todayExpenseText: string;
  budgetRemainingText: string;
  budgetPercent: number;
  isOverBudget: boolean;
  recordCount: number;
  updatedTime: string;
  isWide: boolean;
}

/**
 * 《记一笔账》桌面服务卡片 FormExtensionAbility（支持 2×2 与 2×4 动态卡片）
 */
export default class EntryFormAbility extends FormExtensionAbility {
  public onAddForm(want: Want): formBindingData.FormBindingData {
    const formId: string = this.extractFormId(want);
    const dimension: number = this.extractDimension(want);
    const isWide: boolean = dimension >= 3; // 3 对应 2*4 宽卡片

    const now: Date = new Date();
    const initialData: InitialCardPayload = {
      monthLabel: `${now.getMonth() + 1}月支出`,
      monthExpenseText: '¥0.00',
      todayExpenseText: '¥0.00',
      budgetRemainingText: '点击刷新',
      budgetPercent: 0,
      isOverBudget: false,
      recordCount: 0,
      updatedTime: '',
      isWide: isWide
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
