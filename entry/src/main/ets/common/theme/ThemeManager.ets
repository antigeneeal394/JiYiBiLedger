import { AppConstants } from '../constants/AppConstants';
import { IconRegistry } from '../utils/IconRegistry';

/**
 * 外观深浅色模式：支持跟随系统、跟随时间（日浅夜深）、始终浅色、始终深色
 */
export enum AppearanceMode {
  SYSTEM = 'system',
  AUTO_TIME = 'auto_time',
  LIGHT = 'light',
  DARK = 'dark'
}

/**
 * 主题配色方案 ID：支持「随时间流转」与 6 套精选高颜值配色
 */
export enum ThemePaletteId {
  AUTO_TIME = 'auto_time',
  EMERALD = 'emerald',
  OCEAN = 'ocean',
  SUNSET = 'sunset',
  LAVENDER = 'lavender',
  ROSE = 'rose',
  AMBER = 'amber'
}

export interface ThemePaletteMeta {
  id: string;
  name: string;
  subtitle: string;
  previewPrimary: string;
  previewGradStart: string;
  previewGradEnd: string;
}

export interface AppearanceOptionMeta {
  mode: string;
  name: string;
  subtitle: string;
  icon: string;
}

export interface TimeSlotInfo {
  slotId: string;
  label: string;
  rangeText: string;
  icon: string;
  paletteKey: string;
}

interface PaletteColorSet {
  primary: string;
  primaryDark: string;
  primarySoft: string;
  primaryShadow: string;
  gradStart: string;
  gradMid: string;
  gradEnd: string;
}

export interface ResolvedThemeTokens {
  paletteId: string;
  effectivePaletteKey: string;
  appearanceMode: string;
  isDark: boolean;
  timeSlotId: string;
  timeSlotLabel: string;
  timeSlotIcon: string;
  paletteDisplayName: string;
  appearanceDisplayName: string;
  primary: string;
  primaryDark: string;
  primarySoft: string;
  primaryShadow: string;
  gradStart: string;
  gradMid: string;
  gradEnd: string;
}

/**
 * 动态主题配色引擎（纯 ArkTS，无 Kit 依赖，支持单元测试与全局 AppStorage 实时响应）
 * - 支持用户自由切换 6 套固定主题色 + 「随时间流转」四时段氛围配色（晨曦/晴昼/暮霞/星夜）
 * - 支持外观模式：跟随系统深浅色 / 跟随时间日浅夜深 / 始终浅色 / 始终深色
 * - 所有主题色在浅色/深色模式下均具备独立的对比度调优色阶
 */
export class ThemeManager {
  public static readonly PALETTE_PRESETS: ThemePaletteMeta[] = [
    {
      id: ThemePaletteId.EMERALD,
      name: '薄荷青岚',
      subtitle: '清新元气',
      previewPrimary: '#12B896',
      previewGradStart: '#18C4A0',
      previewGradEnd: '#46E0D0'
    },
    {
      id: ThemePaletteId.OCEAN,
      name: '海盐苏打',
      subtitle: '澄澈晴空',
      previewPrimary: '#3B9EFF',
      previewGradStart: '#2E8BF2',
      previewGradEnd: '#67C8FF'
    },
    {
      id: ThemePaletteId.SUNSET,
      name: '蜜桃西柚',
      subtitle: '活力珊瑚',
      previewPrimary: '#FF6F59',
      previewGradStart: '#F25A52',
      previewGradEnd: '#FF9E6D'
    },
    {
      id: ThemePaletteId.LAVENDER,
      name: '香芋奶紫',
      subtitle: '温柔梦幻',
      previewPrimary: '#8B6EFF',
      previewGradStart: '#7255EB',
      previewGradEnd: '#B399FF'
    },
    {
      id: ThemePaletteId.ROSE,
      name: '草莓奶冻',
      subtitle: '甜美粉莓',
      previewPrimary: '#F45B84',
      previewGradStart: '#E24472',
      previewGradEnd: '#FF8AA8'
    },
    {
      id: ThemePaletteId.AMBER,
      name: '晴柠奶黄',
      subtitle: '元气金币',
      previewPrimary: '#F09E1A',
      previewGradStart: '#E08B10',
      previewGradEnd: '#FFC44D'
    }
  ];

  public static readonly APPEARANCE_OPTIONS: AppearanceOptionMeta[] = [
    {
      mode: AppearanceMode.SYSTEM,
      name: '跟随系统',
      subtitle: '同步系统深浅色',
      icon: IconRegistry.UI_SMARTPHONE
    },
    {
      mode: AppearanceMode.AUTO_TIME,
      name: '跟随时间',
      subtitle: '日间浅色 · 夜间深色',
      icon: IconRegistry.UI_TIME
    },
    {
      mode: AppearanceMode.LIGHT,
      name: '浅色模式',
      subtitle: '始终明亮清爽',
      icon: IconRegistry.UI_SUN
    },
    {
      mode: AppearanceMode.DARK,
      name: '深色模式',
      subtitle: '始终护眼暗色',
      icon: IconRegistry.UI_MOON
    }
  ];

  public static normalizePaletteId(raw: string): string {
    switch (raw) {
      case ThemePaletteId.AUTO_TIME:
      case ThemePaletteId.EMERALD:
      case ThemePaletteId.OCEAN:
      case ThemePaletteId.SUNSET:
      case ThemePaletteId.LAVENDER:
      case ThemePaletteId.ROSE:
      case ThemePaletteId.AMBER:
        return raw;
      default:
        return ThemePaletteId.EMERALD;
    }
  }

  public static normalizeAppearanceMode(raw: string): string {
    switch (raw) {
      case AppearanceMode.SYSTEM:
      case AppearanceMode.AUTO_TIME:
      case AppearanceMode.LIGHT:
      case AppearanceMode.DARK:
        return raw;
      default:
        return AppearanceMode.SYSTEM;
    }
  }

  /**
   * 根据当前本地小时数解析时段信息：
   * 05:00-09:59 晨曦 | 10:00-16:59 晴昼 | 17:00-20:59 暮霞 | 21:00-04:59 星夜
   */
  public static getTimeSlotForHour(hour: number): TimeSlotInfo {
    const safeHour: number = Number.isFinite(hour) ? hour : 12;
    const h: number = ((Math.floor(safeHour) % 24) + 24) % 24;
    if (h >= 5 && h < 10) {
      return {
        slotId: 'dawn',
        label: '晨曦',
        rangeText: '05:00-10:00',
        icon: IconRegistry.UI_SUNRISE,
        paletteKey: 'dawn'
      };
    }
    if (h >= 10 && h < 17) {
      return {
        slotId: 'day',
        label: '晴昼',
        rangeText: '10:00-17:00',
        icon: IconRegistry.UI_SUN,
        paletteKey: ThemePaletteId.OCEAN
      };
    }
    if (h >= 17 && h < 21) {
      return {
        slotId: 'dusk',
        label: '暮霞',
        rangeText: '17:00-21:00',
        icon: IconRegistry.UI_SUNSET,
        paletteKey: ThemePaletteId.SUNSET
      };
    }
    return {
      slotId: 'night',
      label: '星夜',
      rangeText: '21:00-05:00',
      icon: IconRegistry.UI_MOON,
      paletteKey: 'night'
    };
  }

  /**
   * 跟随时间模式下的深浅色判定：06:00-18:59 为浅色，19:00-05:59 为深色
   */
  public static isNightHourForDarkMode(hour: number): boolean {
    const safeHour: number = Number.isFinite(hour) ? hour : 12;
    const h: number = ((Math.floor(safeHour) % 24) + 24) % 24;
    return h < 6 || h >= 19;
  }

  public static getAppearanceLabel(mode: string): string {
    switch (ThemeManager.normalizeAppearanceMode(mode)) {
      case AppearanceMode.AUTO_TIME: return '跟随时间';
      case AppearanceMode.LIGHT: return '浅色模式';
      case AppearanceMode.DARK: return '深色模式';
      default: return '跟随系统';
    }
  }

  public static getPaletteName(paletteId: string): string {
    const normalized: string = ThemeManager.normalizePaletteId(paletteId);
    if (normalized === ThemePaletteId.AUTO_TIME) {
      return '随时间流转';
    }
    for (let i: number = 0; i < ThemeManager.PALETTE_PRESETS.length; i++) {
      if (ThemeManager.PALETTE_PRESETS[i].id === normalized) {
        return ThemeManager.PALETTE_PRESETS[i].name;
      }
    }
    return '薄荷青岚';
  }

  private static getColorSet(paletteKey: string, isDark: boolean): PaletteColorSet {
    if (paletteKey === 'dawn') {
      return isDark
        ? {
          primary: '#46E6C6',
          primaryDark: '#20C9A8',
          primarySoft: '#133A35',
          primaryShadow: '#5546E6C6',
          gradStart: '#0E7266',
          gradMid: '#159484',
          gradEnd: '#22B5A2'
        }
        : {
          primary: '#16BF9E',
          primaryDark: '#0FA386',
          primarySoft: '#E5FBF6',
          primaryShadow: '#4816BF9E',
          gradStart: '#18BD9C',
          gradMid: '#2BD0B2',
          gradEnd: '#5AE3CA'
        };
    }
    if (paletteKey === 'night') {
      return isDark
        ? {
          primary: '#93A5FF',
          primaryDark: '#6C82F5',
          primarySoft: '#1E254B',
          primaryShadow: '#5593A5FF',
          gradStart: '#23285C',
          gradMid: '#373F8A',
          gradEnd: '#4F59B3'
        }
        : {
          primary: '#6378F5',
          primaryDark: '#4B60E0',
          primarySoft: '#EEF1FF',
          primaryShadow: '#486378F5',
          gradStart: '#4F62E0',
          gradMid: '#687DF7',
          gradEnd: '#8FA4FF'
        };
    }
    if (paletteKey === ThemePaletteId.OCEAN) {
      return isDark
        ? {
          primary: '#60BDFF',
          primaryDark: '#3B9EFF',
          primarySoft: '#162C46',
          primaryShadow: '#5560BDFF',
          gradStart: '#1B4B8A',
          gradMid: '#2362B0',
          gradEnd: '#2E80D4'
        }
        : {
          primary: '#3B9EFF',
          primaryDark: '#257EE8',
          primarySoft: '#EBF5FF',
          primaryShadow: '#483B9EFF',
          gradStart: '#2E8BF2',
          gradMid: '#46A4FF',
          gradEnd: '#67C8FF'
        };
    }
    if (paletteKey === ThemePaletteId.SUNSET) {
      return isDark
        ? {
          primary: '#FF8F7A',
          primaryDark: '#FF6F59',
          primarySoft: '#3D201C',
          primaryShadow: '#55FF8F7A',
          gradStart: '#8C2D27',
          gradMid: '#B84237',
          gradEnd: '#D95D48'
        }
        : {
          primary: '#FF6F59',
          primaryDark: '#E8533E',
          primarySoft: '#FFF0ED',
          primaryShadow: '#48FF6F59',
          gradStart: '#F25A52',
          gradMid: '#FF755E',
          gradEnd: '#FF9E6D'
        };
    }
    if (paletteKey === ThemePaletteId.LAVENDER) {
      return isDark
        ? {
          primary: '#B29EFF',
          primaryDark: '#8B6EFF',
          primarySoft: '#271F47',
          primaryShadow: '#55B29EFF',
          gradStart: '#472D99',
          gradMid: '#5D3EC2',
          gradEnd: '#7756E0'
        }
        : {
          primary: '#8B6EFF',
          primaryDark: '#7152E8',
          primarySoft: '#F3EEFF',
          primaryShadow: '#488B6EFF',
          gradStart: '#7255EB',
          gradMid: '#8B6EFF',
          gradEnd: '#B399FF'
        };
    }
    if (paletteKey === ThemePaletteId.ROSE) {
      return isDark
        ? {
          primary: '#FF85A6',
          primaryDark: '#F45B84',
          primarySoft: '#3E1A28',
          primaryShadow: '#55FF85A6',
          gradStart: '#8A2145',
          gradMid: '#B52F5C',
          gradEnd: '#D94474'
        }
        : {
          primary: '#F45B84',
          primaryDark: '#DB3D68',
          primarySoft: '#FFF0F4',
          primaryShadow: '#48F45B84',
          gradStart: '#E24472',
          gradMid: '#F45B84',
          gradEnd: '#FF8AA8'
        };
    }
    if (paletteKey === ThemePaletteId.AMBER) {
      return isDark
        ? {
          primary: '#FFD05B',
          primaryDark: '#F09E1A',
          primarySoft: '#3B2D12',
          primaryShadow: '#55FFD05B',
          gradStart: '#8A530B',
          gradMid: '#B36E12',
          gradEnd: '#D98C1A'
        }
        : {
          primary: '#F09E1A',
          primaryDark: '#D68308',
          primarySoft: '#FFF8E6',
          primaryShadow: '#48F09E1A',
          gradStart: '#E08B10',
          gradMid: '#F2A31C',
          gradEnd: '#FFC44D'
        };
    }
    // 默认：薄荷青岚 EMERALD（呼应方案 D 薄荷马卡龙 3D 账本主视觉）
    return isDark
      ? {
        primary: '#3CE0B8',
        primaryDark: '#18C29C',
        primarySoft: '#143A33',
        primaryShadow: '#553CE0B8',
        gradStart: '#0D6E5C',
        gradMid: '#118B75',
        gradEnd: '#19A894'
      }
      : {
        primary: '#12B896',
        primaryDark: '#0A997C',
        primarySoft: '#E4FAF4',
        primaryShadow: '#4812B896',
        gradStart: '#10B290',
        gradMid: '#1AC4A4',
        gradEnd: '#32D4C6'
      };
  }

  /**
   * 根据用户配色设置、外观模式、系统深色标志与当前时间戳，解析完整响应式主题色 Token
   */
  public static resolve(
    paletteId: string,
    appearanceMode: string,
    systemIsDark: boolean,
    nowMs: number = Date.now()
  ): ResolvedThemeTokens {
    const normPalette: string = ThemeManager.normalizePaletteId(paletteId);
    const normAppearance: string = ThemeManager.normalizeAppearanceMode(appearanceMode);
    const safeNow: number = Number.isFinite(nowMs) ? nowMs : Date.now();
    const hour: number = new Date(safeNow).getHours();
    const slot: TimeSlotInfo = ThemeManager.getTimeSlotForHour(hour);

    let effectiveIsDark: boolean = systemIsDark;
    if (normAppearance === AppearanceMode.LIGHT) {
      effectiveIsDark = false;
    } else if (normAppearance === AppearanceMode.DARK) {
      effectiveIsDark = true;
    } else if (normAppearance === AppearanceMode.AUTO_TIME) {
      effectiveIsDark = ThemeManager.isNightHourForDarkMode(hour);
    }

    const effectiveKey: string = normPalette === ThemePaletteId.AUTO_TIME
      ? slot.paletteKey
      : normPalette;
    const colors: PaletteColorSet = ThemeManager.getColorSet(effectiveKey, effectiveIsDark);
    const paletteDisplayName: string = normPalette === ThemePaletteId.AUTO_TIME
      ? `随时间流转 · ${slot.label}`
      : ThemeManager.getPaletteName(normPalette);

    return {
      paletteId: normPalette,
      effectivePaletteKey: effectiveKey,
      appearanceMode: normAppearance,
      isDark: effectiveIsDark,
      timeSlotId: slot.slotId,
      timeSlotLabel: slot.label,
      timeSlotIcon: slot.icon,
      paletteDisplayName: paletteDisplayName,
      appearanceDisplayName: ThemeManager.getAppearanceLabel(normAppearance),
      primary: colors.primary,
      primaryDark: colors.primaryDark,
      primarySoft: colors.primarySoft,
      primaryShadow: colors.primaryShadow,
      gradStart: colors.gradStart,
      gradMid: colors.gradMid,
      gradEnd: colors.gradEnd
    };
  }

  private static setIfChanged<T>(key: string, value: T): void {
    if (AppStorage.get<T>(key) !== value) {
      AppStorage.setOrCreate<T>(key, value);
    }
  }

  /**
   * 将解析后的主题 Token 同步写入全局 AppStorage（仅写入发生变化的键，避免无意义的全局组件重绘）
   */
  public static publishToAppStorage(tokens: ResolvedThemeTokens): void {
    ThemeManager.setIfChanged<string>(AppConstants.KEY_THEME_PALETTE, tokens.paletteId);
    ThemeManager.setIfChanged<string>(AppConstants.KEY_THEME_APPEARANCE, tokens.appearanceMode);
    ThemeManager.setIfChanged<boolean>(AppConstants.KEY_THEME_IS_DARK, tokens.isDark);
    ThemeManager.setIfChanged<string>(AppConstants.KEY_THEME_PRIMARY, tokens.primary);
    ThemeManager.setIfChanged<string>(AppConstants.KEY_THEME_PRIMARY_DARK, tokens.primaryDark);
    ThemeManager.setIfChanged<string>(AppConstants.KEY_THEME_PRIMARY_SOFT, tokens.primarySoft);
    ThemeManager.setIfChanged<string>(AppConstants.KEY_THEME_PRIMARY_SHADOW, tokens.primaryShadow);
    ThemeManager.setIfChanged<string>(AppConstants.KEY_THEME_GRAD_START, tokens.gradStart);
    ThemeManager.setIfChanged<string>(AppConstants.KEY_THEME_GRAD_MID, tokens.gradMid);
    ThemeManager.setIfChanged<string>(AppConstants.KEY_THEME_GRAD_END, tokens.gradEnd);
    ThemeManager.setIfChanged<string>(AppConstants.KEY_THEME_TIME_SLOT_LABEL, tokens.timeSlotLabel);
    ThemeManager.setIfChanged<string>(AppConstants.KEY_THEME_TIME_SLOT_ICON, tokens.timeSlotIcon);
  }

  /**
   * 读取当前已发布在 AppStorage 中的主题 Token（供桌面卡片同步或非组件工具使用）
   */
  public static getCurrentTokens(nowMs: number = Date.now()): ResolvedThemeTokens {
    const palette: string = AppStorage.get<string>(AppConstants.KEY_THEME_PALETTE) ?? ThemePaletteId.EMERALD;
    const appearance: string = AppStorage.get<string>(AppConstants.KEY_THEME_APPEARANCE) ?? AppearanceMode.SYSTEM;
    const systemDark: boolean = AppStorage.get<boolean>(AppConstants.KEY_SYSTEM_IS_DARK) ?? false;
    return ThemeManager.resolve(palette, appearance, systemDark, nowMs);
  }
}
