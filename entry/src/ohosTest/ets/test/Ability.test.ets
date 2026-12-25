import { bundleManager } from '@kit.AbilityKit';
import { describe, it, expect } from '@ohos/hypium';
import { AppConstants } from '../../../main/ets/common/constants/AppConstants';

export default function abilityTest(): void {
  describe('EntryAbilitySmokeTest', () => {
    it('app_metadata_matches_bundle', 0, () => {
      expect(AppConstants.APP_NAME).assertEqual('记一笔账');
      expect(AppConstants.BUNDLE_NAME).assertEqual('com.jiyibi.ledger');
      const info: bundleManager.BundleInfo = bundleManager.getBundleInfoForSelfSync(
        bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT
      );
      expect(info.name).assertEqual(AppConstants.BUNDLE_NAME);
      expect(info.versionName).assertEqual(AppConstants.APP_VERSION);
      expect(info.versionCode).assertEqual(AppConstants.APP_VERSION_CODE);
    });
  });
}
