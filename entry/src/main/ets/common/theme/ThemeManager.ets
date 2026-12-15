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

export interface PaletteColorSet {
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
      name: '翡翠青',
      subtitle: '清透自然',
      previewPrimary: '#0F9D7A',
      previewGradStart: '#0A7E62',
      previewGradEnd: '#14B88A'
    },
    {
      id: ThemePaletteId.OCEAN,
      name: '晴空蓝',
      subtitle: '澄澈明净',
      previewPrimary: '#2563EB',
      previewGradStart: '#1D4ED8',
      previewGradEnd: '#38BDF8'
    },
    {
      id: ThemePaletteId.SUNSET,
      name: '落日橙',
      subtitle: '暖阳元气',
      previewPrimary: '#EA580C',
      previewGradStart: '#C2410C',
      previewGradEnd: '#FB923C'
    },
    {
      id: ThemePaletteId.LAVENDER,
      name: '星雾紫',
      subtitle: '优雅静谧',
      previewPrimary: '#7C3AED',
      previewGradStart: '#5B21B6',
      previewGradEnd: '#A78BFA'
    },
    {
      id: ThemePaletteId.ROSE,
      name: '蔷薇粉',
      subtitle: '轻奢柔和',
      previewPrimary: '#E11D48',
      previewGradStart: '#BE123C',
      previewGradEnd: '#FB7185'
    },
    {
      id: ThemePaletteId.AMBER,
      name: '流光金',
      subtitle: '琥珀质感',
      previewPrimary: '#D97706',
      previewGradStart: '#92400E',
      previewGradEnd: '#F59E0B'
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
    const h: number = ((Math.floor(hour) % 24) + 24) % 24;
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
    const h: number = ((Math.floor(hour) % 24) + 24) % 24;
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
    return '翡翠青';
  }

  private static getColorSet(paletteKey: string, isDark: boolean): PaletteColorSet {
    if (paletteKey === 'dawn') {
      return isDark
        ? {
          primary: '#2DD4BF',
          primaryDark: '#14B8A6',
          primarySoft: '#113331',
          primaryShadow: '#552DD4BF',
          gradStart: '#115E59',
          gradMid: '#0F766E',
          gradEnd: '#14B8A6'
        }
        : {
          primary: '#0D9488',
          primaryDark: '#0F766E',
          primarySoft: '#E6F7F5',
          primaryShadow: '#440D9488',
          gradStart: '#0F766E',
          gradMid: '#14B8A6',
          gradEnd: '#2DD4BF'
        };
    }
    if (paletteKey === 'night') {
      return isDark
        ? {
          primary: '#818CF8',
          primaryDark: '#6366F1',
          primarySoft: '#1E1F45',
          primaryShadow: '#55818CF8',
          gradStart: '#1E1B4B',
          gradMid: '#312E81',
          gradEnd: '#4338CA'
        }
        : {
          primary: '#4F46E5',
          primaryDark: '#3730A3',
          primarySoft: '#EEF0FF',
          primaryShadow: '#444F46E5',
          gradStart: '#312E81',
          gradMid: '#4338CA',
          gradEnd: '#6366F1'
        };
    }
    if (paletteKey === ThemePaletteId.OCEAN) {
      return isDark
        ? {
          primary: '#60A5FA',
          primaryDark: '#3B82F6',
          primarySoft: '#172544',
          primaryShadow: '#5560A5FA',
          gradStart: '#1E3A8A',
          gradMid: '#1D4ED8',
          gradEnd: '#2563EB'
        }
        : {
          primary: '#2563EB',
          primaryDark: '#1D4ED8',
          primarySoft: '#EBF2FF',
          primaryShadow: '#442563EB',
          gradStart: '#1D4ED8',
          gradMid: '#2563EB',
          gradEnd: '#38BDF8'
        };
    }
    if (paletteKey === ThemePaletteId.SUNSET) {
      return isDark
        ? {
          primary: '#FB923C',
          primaryDark: '#EA580C',
          primarySoft: '#3B1F11',
          primaryShadow: '#55FB923C',
          gradStart: '#7C2D12',
          gradMid: '#B45309',
          gradEnd: '#D97706'
        }
        : {
          primary: '#EA580C',
          primaryDark: '#C2410C',
          primarySoft: '#FFF0E6',
          primaryShadow: '#44EA580C',
          gradStart: '#C2410C',
          gradMid: '#EA580C',
          gradEnd: '#FB923C'
        };
    }
    if (paletteKey === ThemePaletteId.LAVENDER) {
      return isDark
        ? {
          primary: '#A78BFA',
          primaryDark: '#8B5CF6',
          primarySoft: '#251B42',
          primaryShadow: '#55A78BFA',
          gradStart: '#3B0764',
          gradMid: '#5B21B6',
          gradEnd: '#6D28D9'
        }
        : {
          primary: '#7C3AED',
          primaryDark: '#6D28D9',
          primarySoft: '#F3EEFF',
          primaryShadow: '#447C3AED',
          gradStart: '#5B21B6',
          gradMid: '#7C3AED',
          gradEnd: '#A78BFA'
        };
    }
    if (paletteKey === ThemePaletteId.ROSE) {
      return isDark
        ? {
          primary: '#FB7185',
          primaryDark: '#F43F5E',
          primarySoft: '#3D1522',
          primaryShadow: '#55FB7185',
          gradStart: '#881337',
          gradMid: '#BE123C',
          gradEnd: '#E11D48'
        }
        : {
          primary: '#E11D48',
          primaryDark: '#BE123C',
          primarySoft: '#FFEBF0',
          primaryShadow: '#44E11D48',
          gradStart: '#BE123C',
          gradMid: '#E11D48',
          gradEnd: '#FB7185'
        };
    }
    if (paletteKey === ThemePaletteId.AMBER) {
      return isDark
        ? {
          primary: '#FBBF24',
          primaryDark: '#F59E0B',
          primarySoft: '#382910',
          primaryShadow: '#55FBBF24',
          gradStart: '#78350F',
          gradMid: '#B45309',
          gradEnd: '#D97706'
        }
        : {
          primary: '#D97706',
          primaryDark: '#B45309',
          primarySoft: '#FEF5E4',
          primaryShadow: '#44D97706',
          gradStart: '#92400E',
          gradMid: '#D97706',
          gradEnd: '#F59E0B'
        };
    }
    // 默认：翡翠青 EMERALD
    return isDark
      ? {
        primary: '#14B88A',
        primaryDark: '#0F9D7A',
        primarySoft: '#12352C',
        primaryShadow: '#5514B88A',
        gradStart: '#075341',
        gradMid: '#0B7058',
        gradEnd: '#0F8E6F'
      }
      : {
        primary: '#0F9D7A',
        primaryDark: '#0A7E62',
        primarySoft: '#E6F6F1',
        primaryShadow: '#440F9D7A',
        gradStart: '#0A7E62',
        gradMid: '#0F9D7A',
        gradEnd: '#14B88A'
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
    const hour: number = new Date(nowMs).getHours();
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

  /**
   * 将解析后的主题 Token 同步写入全局 AppStorage，驱动所有页面与组件实时无闪烁刷新
   */
  public static publishToAppStorage(tokens: ResolvedThemeTokens): void {
    AppStorage.setOrCreate<string>(AppConstants.KEY_THEME_PALETTE, tokens.paletteId);
    AppStorage.setOrCreate<string>(AppConstants.KEY_THEME_APPEARANCE, tokens.appearanceMode);
    AppStorage.setOrCreate<boolean>(AppConstants.KEY_THEME_IS_DARK, tokens.isDark);
    AppStorage.setOrCreate<string>(AppConstants.KEY_THEME_PRIMARY, tokens.primary);
    AppStorage.setOrCreate<string>(AppConstants.KEY_THEME_PRIMARY_DARK, tokens.primaryDark);
    AppStorage.setOrCreate<string>(AppConstants.KEY_THEME_PRIMARY_SOFT, tokens.primarySoft);
    AppStorage.setOrCreate<string>(AppConstants.KEY_THEME_PRIMARY_SHADOW, tokens.primaryShadow);
    AppStorage.setOrCreate<string>(AppConstants.KEY_THEME_GRAD_START, tokens.gradStart);
    AppStorage.setOrCreate<string>(AppConstants.KEY_THEME_GRAD_MID, tokens.gradMid);
    AppStorage.setOrCreate<string>(AppConstants.KEY_THEME_GRAD_END, tokens.gradEnd);
    AppStorage.setOrCreate<string>(AppConstants.KEY_THEME_TIME_SLOT_LABEL, tokens.timeSlotLabel);
    AppStorage.setOrCreate<string>(AppConstants.KEY_THEME_TIME_SLOT_ICON, tokens.timeSlotIcon);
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
