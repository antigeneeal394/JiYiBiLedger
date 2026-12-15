import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { AppConstants } from '../constants/AppConstants';
import { Logger } from '../utils/Logger';
import { AppearanceMode, ResolvedThemeTokens, ThemeManager, ThemePaletteId } from './ThemeManager';

/**
 * 主题运行时系统桥接器：负责联动 HarmonyOS ApplicationContext.setColorMode 与全局 AppStorage
 */
export class ThemeRuntimeHelper {
  public static applyTheme(
    context: common.Context | undefined,
    paletteId: string,
    appearanceMode: string,
    systemIsDark: boolean,
    nowMs: number = Date.now()
  ): ResolvedThemeTokens {
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_SYSTEM_IS_DARK, systemIsDark);
    const tokens: ResolvedThemeTokens = ThemeManager.resolve(paletteId, appearanceMode, systemIsDark, nowMs);
    ThemeManager.publishToAppStorage(tokens);
    if (context !== undefined) {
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
    return ThemeRuntimeHelper.applyTheme(context, palette, appearance, systemDark, nowMs);
  }

  public static onSystemColorModeChanged(
    context: common.Context | undefined,
    systemIsDark: boolean,
    nowMs: number = Date.now()
  ): ResolvedThemeTokens {
    const palette: string = AppStorage.get<string>(AppConstants.KEY_THEME_PALETTE) ?? ThemePaletteId.EMERALD;
    const appearance: string = AppStorage.get<string>(AppConstants.KEY_THEME_APPEARANCE) ?? AppearanceMode.SYSTEM;
    return ThemeRuntimeHelper.applyTheme(context, palette, appearance, systemIsDark, nowMs);
  }

  private static applySystemColorMode(
    context: common.Context,
    appearanceMode: string,
    effectiveIsDark: boolean
  ): void {
    try {
      const appCtx: common.ApplicationContext = context.getApplicationContext();
      if (appearanceMode === AppearanceMode.SYSTEM) {
        appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
      } else if (appearanceMode === AppearanceMode.LIGHT) {
        appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT);
      } else if (appearanceMode === AppearanceMode.DARK) {
        appCtx.setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
      } else {
        appCtx.setColorMode(
          effectiveIsDark
            ? ConfigurationConstant.ColorMode.COLOR_MODE_DARK
            : ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT
        );
      }
    } catch (err) {
      const error: BusinessError = err as BusinessError;
      Logger.warn('ThemeRuntimeHelper', `setColorMode skipped: ${error.message}`);
    }
  }
}
