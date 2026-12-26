/**
 * PixelCraft 像素工坊 - 核心数据模型与预设配置
 */

export enum ToolType {
  BRUSH = 'brush',
  ERASER = 'eraser',
  BUCKET = 'bucket',
  EYEDROPPER = 'eyedropper'
}

export enum MirrorMode {
  NONE = 'none',
  HORIZONTAL = 'horizontal',
  VERTICAL = 'vertical',
  QUAD = 'quad'
}

export enum FrameTheme {
  CLASSIC_WHITE = 'classic',
  CYBER_NEON = 'cyber',
  RETRO_CREAM = 'cream',
  MIDNIGHT_GOLD = 'midnight'
}

export interface StickerItem {
  id: string;
  content: string;
  isText: boolean;
  xRatio: number; // 0.0 ~ 1.0 相对画布水平位置
  yRatio: number; // 0.0 ~ 1.0 相对画布垂直位置
  fontSize: number;
  color: string;
  rotation: number;
}

export interface PixelArtwork {
  id: string;
  title: string;
  gridSize: number; // 支持 8 / 12 / 16
  pixels: string[]; // 长度为 gridSize * gridSize，'' 代表透明
  stickers: StickerItem[];
  frameTheme: FrameTheme;
  caption: string; // 拍立得底部手账寄语
  isFavorite: boolean;
  createdAt: number;
  updatedAt: number;
}

export interface CanvasSnapshot {
  pixels: string[];
  stickers: StickerItem[];
  description: string;
  timestamp: number;
}

export interface PixelPoint {
  row: number;
  col: number;
}

export interface PixelOpResult {
  changed: boolean;
  nextPixels: string[];
  affectedCount: number;
}

export interface PalettePreset {
  name: string;
  colors: string[];
}

export interface FrameStyleConfig {
  theme: FrameTheme;
  label: string;
  cardBg: string;
  borderColor: string;
  textColor: string;
  subTextColor: string;
  badgeColor: string;
}

export const PALETTE_PRESETS: PalettePreset[] = [
  {
    name: '赛博霓虹',
    colors: [
      '#FF2A85', '#FF6B9D', '#A855F7', '#7C3AED',
      '#3B82F6', '#22D3EE', '#10B981', '#FDE047',
      '#F97316', '#EF4444', '#FFFFFF', '#94A3B8',
      '#334155', '#1E1B4B', '#0F172A', '#000000'
    ]
  },
  {
    name: '复古掌机',
    colors: [
      '#1D2B53', '#7E2553', '#008751', '#AB5236',
      '#5F574F', '#C2C3C7', '#FFF1E8', '#FF004D',
      '#FFA300', '#FFEC27', '#00E436', '#29ADFF',
      '#83769C', '#FF77A8', '#FFCCAA', '#000000'
    ]
  },
  {
    name: '马卡龙手账',
    colors: [
      '#FDA4AF', '#F9A8D4', '#D8B4FE', '#C4B5FD',
      '#93C5FD', '#67E8F9', '#6EE7B7', '#BEF264',
      '#FDE68A', '#FDBA74', '#FCA5A5', '#FFFBEB',
      '#F1F5F9', '#CBD5E1', '#64748B', '#334155'
    ]
  },
  {
    name: '胶片莫兰迪',
    colors: [
      '#D6A2AD', '#C3B1E1', '#A2C4C9', '#B6D7A8',
      '#E6B8AF', '#D9D2E9', '#CFE2F3', '#FCE5CD',
      '#B4A7D6', '#76A5AF', '#93C47D', '#E06666',
      '#8E7CC3', '#6D9EEB', '#434343', '#1C1C1C'
    ]
  }
];

export const STICKER_PRESETS: string[] = [
  '✨', '⚡', '❤️', '🔥', '🌈', '👾',
  '🌙', '⭐', '🎀', '🍀', '🎵', '📸',
  '💎', '🚀', '🐱', '🌸'
];

export const FRAME_STYLES: FrameStyleConfig[] = [
  {
    theme: FrameTheme.CYBER_NEON,
    label: '赛博暗夜',
    cardBg: '#131629',
    borderColor: '#22D3EE',
    textColor: '#F8FAFC',
    subTextColor: '#22D3EE',
    badgeColor: '#7C3AED'
  },
  {
    theme: FrameTheme.CLASSIC_WHITE,
    label: '经典拍立得',
    cardBg: '#FFFFFF',
    borderColor: '#E2E8F0',
    textColor: '#1E293B',
    subTextColor: '#64748B',
    badgeColor: '#F43F5E'
  },
  {
    theme: FrameTheme.RETRO_CREAM,
    label: '复古奶油',
    cardBg: '#FDF6E3',
    borderColor: '#E6CCB2',
    textColor: '#5C4033',
    subTextColor: '#9C6644',
    badgeColor: '#D97706'
  },
  {
    theme: FrameTheme.MIDNIGHT_GOLD,
    label: '黑金典藏',
    cardBg: '#0B0D14',
    borderColor: '#F59E0B',
    textColor: '#FEF3C7',
    subTextColor: '#F59E0B',
    badgeColor: '#B45309'
  }
];

export function getFrameStyleConfig(theme: FrameTheme): FrameStyleConfig {
  for (let i = 0; i < FRAME_STYLES.length; i++) {
    if (FRAME_STYLES[i].theme === theme) {
      return FRAME_STYLES[i];
    }
  }
  return FRAME_STYLES[0];
}

export function cloneSticker(s: StickerItem): StickerItem {
  return {
    id: s.id,
    content: s.content,
    isText: s.isText,
    xRatio: s.xRatio,
    yRatio: s.yRatio,
    fontSize: s.fontSize,
    color: s.color,
    rotation: s.rotation
  };
}

export function cloneStickers(list: StickerItem[]): StickerItem[] {
  const result: StickerItem[] = [];
  for (let i = 0; i < list.length; i++) {
    result.push(cloneSticker(list[i]));
  }
  return result;
}

export function clonePixels(pixels: string[]): string[] {
  const result: string[] = [];
  for (let i = 0; i < pixels.length; i++) {
    result.push(pixels[i]);
  }
  return result;
}

export function cloneArtwork(art: PixelArtwork): PixelArtwork {
  return {
    id: art.id,
    title: art.title,
    gridSize: art.gridSize,
    pixels: clonePixels(art.pixels),
    stickers: cloneStickers(art.stickers),
    frameTheme: art.frameTheme,
    caption: art.caption,
    isFavorite: art.isFavorite,
    createdAt: art.createdAt,
    updatedAt: art.updatedAt
  };
}

export function createEmptyPixels(gridSize: number): string[] {
  const safeSize = gridSize > 0 ? gridSize : 16;
  const total = safeSize * safeSize;
  const arr: string[] = [];
  for (let i = 0; i < total; i++) {
    arr.push('');
  }
  return arr;
}

export function formatTimestamp(ts: number): string {
  const d = new Date(ts);
  const year = d.getFullYear();
  const month = (d.getMonth() + 1).toString().padStart(2, '0');
  const day = d.getDate().toString().padStart(2, '0');
  const hour = d.getHours().toString().padStart(2, '0');
  const min = d.getMinutes().toString().padStart(2, '0');
  return `${year}.${month}.${day} ${hour}:${min}`;
}