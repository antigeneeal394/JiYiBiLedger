import { describe, it, expect } from '@ohos/hypium';
import { AppConstants } from '../../../main/ets/common/constants/AppConstants';

export default function abilityTest(): void {
  describe('EntryAbilitySmokeTest', () => {
    it('app_metadata_matches_bundle', 0, () => {
      expect(AppConstants.APP_NAME).assertEqual('记一笔账');
      expect(AppConstants.BUNDLE_NAME).assertEqual('com.jiyibi.ledger');
    });
  });
}
