/**
 * PixelCraft 像素工坊 - 作品库持久化管理模块 (ArkData Preferences)
 */
import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import {
  FrameTheme,
  PixelArtwork,
  StickerItem,
  cloneArtwork,
  createEmptyPixels
} from '../model/PixelModels';

const STORE_NAME = 'pixelcraft_studio_db';
const KEY_ARTWORKS = 'pixelcraft_artworks_v1';

export class StorageManager {
  private static instance: StorageManager | null = null;
  private pref: preferences.Preferences | null = null;
  private artworks: PixelArtwork[] = [];
  private initialized: boolean = false;

  private constructor() {}

  public static getInstance(): StorageManager {
    if (StorageManager.instance === null) {
      StorageManager.instance = new StorageManager();
    }
    return StorageManager.instance;
  }

  /**
   * 初始化持久化存储（在 EntryAbility 或页面首次加载时调用）
   */
  public async init(context?: common.Context): Promise<void> {
    if (this.initialized && this.pref !== null) {
      return;
    }

    if (context !== undefined && context !== null) {
      try {
        this.pref = await preferences.getPreferences(context, STORE_NAME);
        const rawValue = await this.pref.get(KEY_ARTWORKS, '');
        const rawStr = typeof rawValue === 'string' ? rawValue : '';
        if (rawStr.length > 0) {
          const parsed = JSON.parse(rawStr) as PixelArtwork[];
          if (Array.isArray(parsed) && parsed.length > 0) {
            this.artworks = parsed;
            this.initialized = true;
            return;
          }
        }
      } catch (err) {
        // 持久化异常时安全降级到默认模板
        this.pref = null;
      }
    }

    if (this.artworks.length === 0) {
      this.artworks = this.createDefaultArtworks();
      await this.persistToDisk();
    }
    this.initialized = true;
  }

  /**
   * 供单元测试或预览器使用的内存初始化方法
   */
  public initWithMockData(mockList?: PixelArtwork[]): void {
    this.pref = null;
    if (mockList !== undefined) {
      const copied: PixelArtwork[] = [];
      for (let i = 0; i < mockList.length; i++) {
        copied.push(cloneArtwork(mockList[i]));
      }
      this.artworks = copied;
    } else {
      this.artworks = this.createDefaultArtworks();
    }
    this.initialized = true;
  }

  private async persistToDisk(): Promise<void> {
    if (this.pref === null) {
      return;
    }
    try {
      const serialized = JSON.stringify(this.artworks);
      await this.pref.put(KEY_ARTWORKS, serialized);
      await this.pref.flush();
    } catch (err) {
      // 忽略写入异常，避免崩溃
    }
  }

  public getAllArtworks(): PixelArtwork[] {
    const result: PixelArtwork[] = [];
    for (let i = 0; i < this.artworks.length; i++) {
      result.push(cloneArtwork(this.artworks[i]));
    }
    result.sort((a: PixelArtwork, b: PixelArtwork) => b.updatedAt - a.updatedAt);
    return result;
  }

  public getArtworkById(id: string): PixelArtwork | null {
    for (let i = 0; i < this.artworks.length; i++) {
      if (this.artworks[i].id === id) {
        return cloneArtwork(this.artworks[i]);
      }
    }
    return null;
  }

  public searchArtworks(keyword: string, onlyFavorite: boolean): PixelArtwork[] {
    const trimmed = keyword.trim().toLowerCase();
    const all = this.getAllArtworks();
    const filtered: PixelArtwork[] = [];
    for (let i = 0; i < all.length; i++) {
      const item = all[i];
      if (onlyFavorite && !item.isFavorite) {
        continue;
      }
      if (trimmed.length > 0) {
        const titleMatch = item.title.toLowerCase().indexOf(trimmed) !== -1;
        const captionMatch = item.caption.toLowerCase().indexOf(trimmed) !== -1;
        if (!titleMatch && !captionMatch) {
          continue;
        }
      }
      filtered.push(item);
    }
    return filtered;
  }

  public async createNewArtwork(
    title: string,
    gridSize: number,
    frameTheme: FrameTheme = FrameTheme.CYBER_NEON
  ): Promise<PixelArtwork> {
    const validTitle = title.trim().length > 0 ? title.trim() : '未命名像素作品';
    let validSize = 16;
    if (gridSize === 8 || gridSize === 12 || gridSize === 16) {
      validSize = gridSize;
    }
    const now = Date.now();
    const newArt: PixelArtwork = {
      id: `art_${now}_${Math.floor(Math.random() * 10000)}`,
      title: validTitle,
      gridSize: validSize,
      pixels: createEmptyPixels(validSize),
      stickers: [],
      frameTheme: frameTheme,
      caption: 'PixelCraft Studio · 像素灵感记录',
      isFavorite: false,
      createdAt: now,
      updatedAt: now
    };
    this.artworks.unshift(newArt);
    await this.persistToDisk();
    return cloneArtwork(newArt);
  }

  public async saveArtwork(artwork: PixelArtwork): Promise<void> {
    const updated = cloneArtwork(artwork);
    updated.updatedAt = Date.now();
    let found = false;
    for (let i = 0; i < this.artworks.length; i++) {
      if (this.artworks[i].id === updated.id) {
        this.artworks[i] = updated;
        found = true;
        break;
      }
    }
    if (!found) {
      this.artworks.unshift(updated);
    }
    await this.persistToDisk();
  }

  public async renameArtwork(id: string, newTitle: string): Promise<boolean> {
    const trimmed = newTitle.trim();
    if (trimmed.length === 0) {
      return false;
    }
    for (let i = 0; i < this.artworks.length; i++) {
      if (this.artworks[i].id === id) {
        this.artworks[i].title = trimmed;
        this.artworks[i].updatedAt = Date.now();
        await this.persistToDisk();
        return true;
      }
    }
    return false;
  }

  public async toggleFavorite(id: string): Promise<boolean> {
    for (let i = 0; i < this.artworks.length; i++) {
      if (this.artworks[i].id === id) {
        this.artworks[i].isFavorite = !this.artworks[i].isFavorite;
        await this.persistToDisk();
        return this.artworks[i].isFavorite;
      }
    }
    return false;
  }

  public async duplicateArtwork(id: string): Promise<PixelArtwork | null> {
    const origin = this.getArtworkById(id);
    if (origin === null) {
      return null;
    }
    const now = Date.now();
    origin.id = `art_${now}_${Math.floor(Math.random() * 10000)}`;
    origin.title = `${origin.title} 副本`;
    origin.isFavorite = false;
    origin.createdAt = now;
    origin.updatedAt = now;
    this.artworks.unshift(origin);
    await this.persistToDisk();
    return cloneArtwork(origin);
  }

  public async deleteArtwork(id: string): Promise<boolean> {
    for (let i = 0; i < this.artworks.length; i++) {
      if (this.artworks[i].id === id) {
        this.artworks.splice(i, 1);
        await this.persistToDisk();
        return true;
      }
    }
    return false;
  }

  /**
   * 辅助函数：将 16x16 字符画快速解析为像素数组
   */
  private buildPixelsFromPattern(rows: string[], colorMap: Map<string, string>): string[] {
    const result: string[] = [];
    for (let r = 0; r < rows.length; r++) {
      const line = rows[r];
      for (let c = 0; c < line.length; c++) {
        const ch = line.charAt(c);
        const mapped = colorMap.get(ch);
        result.push(mapped !== undefined ? mapped : '');
      }
    }
    return result;
  }

  /**
   * 内置 4 幅高颜值预设作品，首次进入即可体验完整作品库与二次编辑
   */
  private createDefaultArtworks(): PixelArtwork[] {
    const now = Date.now();

    // 1. 赛博霓虹猫
    const catMap = new Map<string, string>([
      ['.', '#111428'],
      ['D', '#312E81'],
      ['P', '#7C3AED'],
      ['L', '#A78BFA'],
      ['K', '#F472B6'],
      ['C', '#22D3EE'],
      ['W', '#FFFFFF']
    ]);
    const catPattern: string[] = [
      '................',
      '..DD........DD..',
      '.DPPD......DPPD.',
      '.DPKPD....DPKPD.',
      '.DPKKDDDDDDKKPD.',
      '.DPLPPPPPPPPLPD.',
      '.DPPPPPPPPPPPPD.',
      '.DPPWCPPPPWCPPD.',
      '.DPPCCP..PCCPPD.',
      '.DPPPPPKKPPPPPD.',
      '..DPPPPLLPPPPD..',
      '...DPPPPPPPPD...',
      '....DDDDDDDD....',
      '.....CCKKCC.....',
      '....DPPPPPPD....',
      '................'
    ];
    // 修正第8行中间两格为紫色毛发
    catPattern[8] = '.DPPCCP..PCCPPD.'.replace('..', 'PP');

    const catStickers: StickerItem[] = [
      {
        id: 'st_cat_1',
        content: '⚡',
        isText: false,
        xRatio: 0.84,
        yRatio: 0.16,
        fontSize: 22,
        color: '#22D3EE',
        rotation: 12
      }
    ];

    // 2. 霓虹合成波日落
    const sunsetMap = new Map<string, string>([
      ['1', '#1E1B4B'],
      ['2', '#4C1D95'],
      ['3', '#9D174D'],
      ['4', '#EC4899'],
      ['5', '#F97316'],
      ['Y', '#FDE047'],
      ['O', '#FB923C'],
      ['B', '#0F172A'],
      ['C', '#22D3EE']
    ]);
    const sunsetPattern: string[] = [
      '1111111111111111',
      '1111111111111111',
      '222222YYYY222222',
      '22222YYYYYY22222',
      '3333YYYYYYYY3333',
      '3333OOOOOOOO3333',
      '44444OOOOOO44444',
      '4444445555444444',
      '5555555555555555',
      'CCCCCCCCCCCCCCCC',
      'BBBBYYYYYYYYBBBB',
      'BBBBBOOOOOOBBBBB',
      'BBCCBB5555BBCCBB',
      'BBBBBBB44BBBBBBB',
      'BCCCBBBBBBBBCCCB',
      'BBBBBBBBBBBBBBBB'
    ];
    const sunsetStickers: StickerItem[] = [
      {
        id: 'st_sun_1',
        content: '✨',
        isText: false,
        xRatio: 0.18,
        yRatio: 0.15,
        fontSize: 20,
        color: '#FDE047',
        rotation: -10
      }
    ];

    // 3. 星际像素火箭
    const rocketMap = new Map<string, string>([
      ['.', '#0B1026'],
      ['S', '#FDE047'],
      ['W', '#F8FAFC'],
      ['G', '#94A3B8'],
      ['R', '#EF4444'],
      ['C', '#38BDF8'],
      ['O', '#F97316'],
      ['Y', '#FACC15']
    ]);
    const rocketPattern: string[] = [
      '.S............S.',
      '.......RR.......',
      '......RRRR......',
      '..S...WWWW......',
      '.....WWWWWG.....',
      '.....WWCCWG..S..',
      '.....WWCCWG.....',
      '.....WWWWWG.....',
      '....RWWWWWGR....',
      '...RRWWWWWGRR...',
      '..RRRWWWWWGRRR..',
      '..RR..GGGG..RR..',
      '......OOOO......',
      '.S....OYYO...S..',
      '.......YY.......',
      '.......OO.......'
    ];

    // 4. 红宝石像素心
    const heartMap = new Map<string, string>([
      ['.', '#1F1228'],
      ['D', '#881337'],
      ['R', '#F43F5E'],
      ['L', '#FB7185'],
      ['W', '#FFFFFF']
    ]);
    const heartPattern: string[] = [
      '................',
      '................',
      '...DDD....DDD...',
      '..DRRRD..DRRRD..',
      '.DRLLRRDDRRRRRD.',
      '.DRWLRRRRRRRRRD.',
      '.DRWLRRRRRRRRRD.',
      '.DRRRRRRRRRRRRD.',
      '.DRRRRRRRRRRRRD.',
      '..DRRRRRRRRRRD..',
      '...DRRRRRRRRD...',
      '....DRRRRRRD....',
      '.....DRRRRD.....',
      '......DRRD......',
      '.......DD.......',
      '................'
    ];

    return [
      {
        id: 'preset_cyber_cat',
        title: '赛博霓虹猫',
        gridSize: 16,
        pixels: this.buildPixelsFromPattern(catPattern, catMap),
        stickers: catStickers,
        frameTheme: FrameTheme.CYBER_NEON,
        caption: 'CYBER NEON #01 · 深夜电音小猫',
        isFavorite: true,
        createdAt: now - 3600000 * 4,
        updatedAt: now - 10000
      },
      {
        id: 'preset_synthwave',
        title: '霓虹落日海岸',
        gridSize: 16,
        pixels: this.buildPixelsFromPattern(sunsetPattern, sunsetMap),
        stickers: sunsetStickers,
        frameTheme: FrameTheme.RETRO_CREAM,
        caption: 'SYNTHWAVE 1986 · 落日海平线',
        isFavorite: true,
        createdAt: now - 3600000 * 3,
        updatedAt: now - 20000
      },
      {
        id: 'preset_rocket',
        title: '星际探索火箭',
        gridSize: 16,
        pixels: this.buildPixelsFromPattern(rocketPattern, rocketMap),
        stickers: [],
        frameTheme: FrameTheme.MIDNIGHT_GOLD,
        caption: 'APOLLO PIXEL · 向深空出发',
        isFavorite: false,
        createdAt: now - 3600000 * 2,
        updatedAt: now - 30000
      },
      {
        id: 'preset_ruby_heart',
        title: '红宝石像素心',
        gridSize: 16,
        pixels: this.buildPixelsFromPattern(heartPattern, heartMap),
        stickers: [],
        frameTheme: FrameTheme.CLASSIC_WHITE,
        caption: '8-BIT LOVE · 像素心跳纪念',
        isFavorite: false,
        createdAt: now - 3600000,
        updatedAt: now - 40000
      }
    ];
  }
}