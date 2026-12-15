import { BusinessError } from '@kit.BasicServicesKit';
import { formBindingData, formProvider } from '@kit.FormKit';
import { LedgerRepository } from '../../data/LedgerRepository';
import { PreferencesManager } from '../../data/PreferencesManager';
import { RdbHelper } from '../../data/RdbHelper';
import { WidgetSummaryData } from '../../model/RecurringModel';
import { Logger } from './Logger';

/**
 * 桌面卡片数据同步管理器：将最新月度支出与预算进度推送到全部已添加的 2x2 / 2x4 桌面服务卡片
 */
export class FormSyncManager {
  public static async syncAllWidgets(): Promise<void> {
    if (!RdbHelper.getInstance().isReady()) {
      return;
    }
    try {
      const summary: WidgetSummaryData = await LedgerRepository.getInstance().getWidgetSummaryData();
      const prefs: PreferencesManager = PreferencesManager.getInstance();
      await prefs.setWidgetSnapshotJson(JSON.stringify(summary));

      const formIds: string[] = await prefs.getActiveFormIds();
      if (formIds.length === 0) {
        return;
      }

      const bindingData: formBindingData.FormBindingData = formBindingData.createFormBindingData(summary);
      for (let i: number = 0; i < formIds.length; i++) {
        const formId: string = formIds[i];
        try {
          await formProvider.updateForm(formId, bindingData);
        } catch (err) {
          const error: BusinessError = err as BusinessError;
          Logger.warn('FormSyncManager', `updateForm(${formId}) failed: code=${error.code}, msg=${error.message}`);
          // 若系统报告卡片已不存在（常见 16501001），清理无效 formId
          if (error.code === 16501001) {
            await prefs.removeFormId(formId);
          }
        }
      }
      Logger.info('FormSyncManager', `Synced ${formIds.length} desktop widget(s)`);
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '';
      Logger.warn('FormSyncManager', `syncAllWidgets error: ${msg}`);
    }
  }

  public static async syncSingleWidget(formId: string): Promise<void> {
    if (formId.length === 0 || !RdbHelper.getInstance().isReady()) {
      return;
    }
    try {
      const summary: WidgetSummaryData = await LedgerRepository.getInstance().getWidgetSummaryData();
      await PreferencesManager.getInstance().setWidgetSnapshotJson(JSON.stringify(summary));
      const bindingData: formBindingData.FormBindingData = formBindingData.createFormBindingData(summary);
      await formProvider.updateForm(formId, bindingData);
    } catch (err) {
      const error: BusinessError = err as BusinessError;
      Logger.warn('FormSyncManager', `syncSingleWidget(${formId}) failed: code=${error.code}`);
    }
  }
}
