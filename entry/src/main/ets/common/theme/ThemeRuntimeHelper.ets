import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { AppConstants } from '../constants/AppConstants';
import { Logger } from '../utils/Logger';
import { AppearanceMode, ResolvedThemeTokens, ThemeManager, ThemePaletteId } from './ThemeManager';

/**
 * 主题运行时系统桥接器：负责联动 HarmonyOS ApplicationContext.setColorMode 与全局 AppStorage
 * 内置同步重入保护与幂等去重缓存，避免 setColorMode -> onConfigurationUpdate 递归与多余全局配置重载
 */
export class ThemeRuntimeHelper {
  private static isApplyingSystemColorMode: boolean = false;
  private static lastAppliedColorMode: ConfigurationConstant.ColorMode | null = null;

  public static isUpdatingSystemColorMode(): boolean {
    return ThemeRuntimeHelper.isApplyingSystemColorMode;
  }

  public static initDefaultColorModeIfUnset(
    initialMode: ConfigurationConstant.ColorMode = ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET
  ): void {
    if (ThemeRuntimeHelper.lastAppliedColorMode === null) {
      ThemeRuntimeHelper.lastAppliedColorMode = initialMode;
    }
  }

  public static resetRuntimeStateForTest(): void {
    ThemeRuntimeHelper.isApplyingSystemColorMode = false;
    ThemeRuntimeHelper.lastAppliedColorMode = null;
  }

  public static applyTheme(
    context: common.Context | undefined,
    paletteId: string,
    appearanceMode: string,
    systemIsDark: boolean,
    nowMs: number = Date.now(),
    syncSystemColorMode: boolean = true
  ): ResolvedThemeTokens {
    if (AppStorage.get<boolean>(AppConstants.KEY_SYSTEM_IS_DARK) !== systemIsDark) {
      AppStorage.setOrCreate<boolean>(AppConstants.KEY_SYSTEM_IS_DARK, systemIsDark);
    }
    const tokens: ResolvedThemeTokens = ThemeManager.resolve(paletteId, appearanceMode, systemIsDark, nowMs);
    ThemeManager.publishToAppStorage(tokens);
    if (syncSystemColorMode && context !== undefined) {
      ThemeRuntimeHelper.applySystemColorMode(context, tokens.appearanceMode, tokens.isDark);
    }
    return tokens;
  }

  public static refreshForCurrentTime(
    context: common.Context | undefined,
    nowMs: number = Date.now()
  ): ResolvedThemeTokens {
    const palette: string = AppStorage.get<string>(AppConstants.KEY_THEME_PALETTE) ?? ThemePaletteId.EMERALD;
    const appearance: string = AppStorage.get<string>(AppConstants.KEY_THEME_APPEARANCE) ?? AppearanceMode.SYSTEM;
    const systemDark: boolean = AppStorage.get<boolean>(AppConstants.KEY_SYSTEM_IS_DARK) ?? false;
    return ThemeRuntimeHelper.applyTheme(context, palette, appearance, systemDark, nowMs, true);
  }

  public static onSystemColorModeChanged(
    context: common.Context | undefined,
    systemIsDark: boolean,
    nowMs: number = Date.now()
  ): ResolvedThemeTokens {
    const palette: string = AppStorage.get<string>(AppConstants.KEY_THEME_PALETTE) ?? ThemePaletteId.EMERALD;
    const appearance: string = AppStorage.get<string>(AppConstants.KEY_THEME_APPEARANCE) ?? AppearanceMode.SYSTEM;
    return ThemeRuntimeHelper.applyTheme(context, palette, appearance, systemIsDark, nowMs, false);
  }

  private static resolveTargetColorMode(
    appearanceMode: string,
    effectiveIsDark: boolean
  ): ConfigurationConstant.ColorMode {
    if (appearanceMode === AppearanceMode.SYSTEM) {
      return ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET;
    }
    if (appearanceMode === AppearanceMode.LIGHT) {
      return ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT;
    }
    if (appearanceMode === AppearanceMode.DARK) {
      return ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    }
    return effectiveIsDark
      ? ConfigurationConstant.ColorMode.COLOR_MODE_DARK
      : ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT;
  }

  private static applySystemColorMode(
    context: common.Context,
    appearanceMode: string,
    effectiveIsDark: boolean
  ): void {
    const targetMode: ConfigurationConstant.ColorMode =
      ThemeRuntimeHelper.resolveTargetColorMode(appearanceMode, effectiveIsDark);
    if (ThemeRuntimeHelper.isApplyingSystemColorMode || ThemeRuntimeHelper.lastAppliedColorMode === targetMode) {
      return;
    }
    ThemeRuntimeHelper.isApplyingSystemColorMode = true;
    try {
      const appCtx: common.ApplicationContext = context.getApplicationContext();
      appCtx.setColorMode(targetMode);
      ThemeRuntimeHelper.lastAppliedColorMode = targetMode;
    } catch (err) {
      const error: BusinessError = err as BusinessError;
      Logger.warn('ThemeRuntimeHelper', `setColorMode skipped: ${error.message}`);
    } finally {
      ThemeRuntimeHelper.isApplyingSystemColorMode = false;
    }
  }
}
