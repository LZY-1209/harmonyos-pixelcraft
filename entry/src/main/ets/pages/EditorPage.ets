/**
 * PixelCraft 像素工坊 - 专业像素画与拍立得手账编辑器页面
 * 支持：画笔/橡皮擦/BFS油漆桶/吸管取色、四模式镜像绘制、50步撤销重做栈、
 *      画布缩放与网格控制、4套专业调色盘、贴纸与手账文字自由拖拽/旋转/调字号、拍立得预览与实时持久化
 */
import { router, promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import {
  FRAME_STYLES,
  FrameStyleConfig,
  FrameTheme,
  MirrorMode,
  PALETTE_PRESETS,
  PalettePreset,
  PixelArtwork,
  STICKER_PRESETS,
  StickerItem,
  ToolType,
  cloneArtwork,
  clonePixels,
  cloneStickers,
  createEmptyPixels
} from '../model/PixelModels';
import { HistoryManager, PixelAlgorithm } from '../manager/HistoryManager';
import { StorageManager } from '../manager/StorageManager';
import { PixelCanvasView } from '../components/PixelCanvasView';
import { PolaroidPreviewOverlay } from '../components/PolaroidPreviewOverlay';

interface EditorRouteParams {
  artworkId?: string;
}

function createInitialArtwork(): PixelArtwork {
  const now = Date.now();
  return {
    id: `art_${now}`,
    title: '未命名像素作品',
    gridSize: 16,
    pixels: createEmptyPixels(16),
    stickers: [],
    frameTheme: FrameTheme.CYBER_NEON,
    caption: 'PixelCraft Studio · 像素灵感记录',
    isFavorite: false,
    createdAt: now,
    updatedAt: now
  };
}

@Entry
@Component
struct EditorPage {
  @State artwork: PixelArtwork = createInitialArtwork();
  @State pixels: string[] = createEmptyPixels(16);
  @State stickers: StickerItem[] = [];
  @State renderVersion: number = 0;

  // 工具与画布状态
  @State currentTool: ToolType = ToolType.BRUSH;
  @State mirrorMode: MirrorMode = MirrorMode.NONE;
  @State selectedColor: string = '#22D3EE';
  @State selectedPaletteIdx: number = 0;
  @State showGrid: boolean = true;
  @State zoomScale: number = 1.0;

  // 底部功能面板切换：0=绘图调色盘，1=贴纸与文字图层，2=拍立得手账
  @State activeDockTab: number = 0;

  // 贴纸与文字编辑状态
  @State selectedStickerId: string = '';
  @State customTextInput: string = '';
  @State customTextColor: string = '#FFFFFF';

  // 撤销/重做栈可视化状态
  @State canUndo: boolean = false;
  @State canRedo: boolean = false;
  @State undoCount: number = 0;
  @State redoCount: number = 0;
  @State lastActionDesc: string = '就绪 · 点击画布开始创作';
  @State hasUnsavedChanges: boolean = false;

  // 弹窗状态
  @State showPreview: boolean = false;
  @State showTitleDialog: boolean = false;
  @State titleEditInput: string = '';

  private storage: StorageManager = StorageManager.getInstance();
  private history: HistoryManager = new HistoryManager(50);
  private strokeDirty: boolean = false;
  private stickerTextColors: string[] = ['#FFFFFF', '#22D3EE', '#FDE047', '#F472B6', '#A855F7', '#10B981', '#0F172A'];
  private captionTemplates: string[] = [
    'CYBER PIXEL · 今日份赛博灵感',
    '8-BIT MEMORY · 把瞬间定格成像素',
    'NEON NIGHT · 深夜电子手账',
    'RETRO WAVE · 复古掌机纪念卡'
  ];

  async aboutToAppear(): Promise<void> {
    try {
      const ctx = getContext(this) as common.Context;
      await this.storage.init(ctx);
    } catch (err) {
      await this.storage.init();
    }

    let targetId = '';
    try {
      const rawParams = router.getParams();
      if (rawParams !== undefined && rawParams !== null) {
        const parsed = rawParams as EditorRouteParams;
        if (parsed.artworkId !== undefined) {
          targetId = parsed.artworkId;
        }
      }
    } catch (err) {
      targetId = '';
    }

    let loaded: PixelArtwork | null = null;
    if (targetId.length > 0) {
      loaded = this.storage.getArtworkById(targetId);
    }
    if (loaded === null) {
      const all = this.storage.getAllArtworks();
      if (all.length > 0) {
        loaded = all[0];
      }
    }
    if (loaded === null) {
      loaded = await this.storage.createNewArtwork('新像素作品', 16, FrameTheme.CYBER_NEON);
    }

    this.artwork = cloneArtwork(loaded);
    this.pixels = clonePixels(loaded.pixels);
    this.stickers = cloneStickers(loaded.stickers);
    this.history.init(this.pixels, this.stickers, '加载作品');
    this.syncHistoryState();
    this.renderVersion++;
  }

  private showToast(msg: string): void {
    try {
      promptAction.showToast({ message: msg, duration: 1500 });
    } catch (err) {
      // 忽略异常
    }
  }

  private syncHistoryState(): void {
    this.canUndo = this.history.canUndo();
    this.canRedo = this.history.canRedo();
    this.undoCount = this.history.getUndoStepsCount();
    this.redoCount = this.history.getRedoStepsCount();
    this.lastActionDesc = this.history.getCurrentDescription();
  }

  private commitSnapshot(desc: string): void {
    this.history.pushSnapshot(this.pixels, this.stickers, desc);
    this.syncHistoryState();
    this.hasUnsavedChanges = true;
  }

  private syncArtworkObject(): PixelArtwork {
    const next = cloneArtwork(this.artwork);
    next.pixels = clonePixels(this.pixels);
    next.stickers = cloneStickers(this.stickers);
    this.artwork = next;
    return next;
  }

  private async handleSave(silent: boolean = false): Promise<void> {
    const toSave = this.syncArtworkObject();
    await this.storage.saveArtwork(toSave);
    this.hasUnsavedChanges = false;
    if (!silent) {
      this.showToast('💾 作品已永久保存至本地作品库');
    }
  }

  private async handleBack(): Promise<void> {
    if (this.hasUnsavedChanges) {
      await this.handleSave(true);
    }
    try {
      router.back();
    } catch (err) {
      // 忽略异常
    }
  }

  private handleUndo(): void {
    const snap = this.history.undo();
    if (snap === null) {
      return;
    }
    this.pixels = snap.pixels;
    this.stickers = snap.stickers;
    this.syncArtworkObject();
    this.syncHistoryState();
    this.renderVersion++;
    this.hasUnsavedChanges = true;
  }

  private handleRedo(): void {
    const snap = this.history.redo();
    if (snap === null) {
      return;
    }
    this.pixels = snap.pixels;
    this.stickers = snap.stickers;
    this.syncArtworkObject();
    this.syncHistoryState();
    this.renderVersion++;
    this.hasUnsavedChanges = true;
  }

  private handleStrokeStart(): void {
    this.strokeDirty = false;
  }

  private handleCellInteract(row: number, col: number, isStart: boolean): void {
    if (this.currentTool === ToolType.BRUSH) {
      const res = PixelAlgorithm.applyBrush(
        this.pixels,
        this.artwork.gridSize,
        row,
        col,
        this.selectedColor,
        this.mirrorMode
      );
      if (res.changed) {
        this.pixels = res.nextPixels;
        this.strokeDirty = true;
        this.renderVersion++;
      }
    } else if (this.currentTool === ToolType.ERASER) {
      const res = PixelAlgorithm.applyBrush(
        this.pixels,
        this.artwork.gridSize,
        row,
        col,
        '',
        this.mirrorMode
      );
      if (res.changed) {
        this.pixels = res.nextPixels;
        this.strokeDirty = true;
        this.renderVersion++;
      }
    } else if (this.currentTool === ToolType.BUCKET) {
      if (!isStart) {
        return;
      }
      const res = PixelAlgorithm.floodFill(
        this.pixels,
        this.artwork.gridSize,
        row,
        col,
        this.selectedColor
      );
      if (res.changed) {
        this.pixels = res.nextPixels;
        this.syncArtworkObject();
        this.renderVersion++;
        this.commitSnapshot(`油漆桶填充 (${res.affectedCount}格)`);
      }
    } else if (this.currentTool === ToolType.EYEDROPPER) {
      const idx = row * this.artwork.gridSize + col;
      const picked = idx >= 0 && idx < this.pixels.length ? this.pixels[idx] : '';
      if (picked !== '') {
        this.selectedColor = picked;
        this.currentTool = ToolType.BRUSH;
        this.showToast(`🎯 已吸取颜色 ${picked}，已切回画笔`);
      } else {
        this.showToast('当前格子为透明区域');
      }
    }
  }

  private handleStrokeEnd(): void {
    if (this.strokeDirty) {
      this.syncArtworkObject();
      const desc = this.currentTool === ToolType.ERASER ? '橡皮擦除' : '画笔绘制';
      this.commitSnapshot(desc);
      this.strokeDirty = false;
    }
  }

  private handleClearCanvas(): void {
    if (PixelAlgorithm.countPaintedPixels(this.pixels) === 0) {
      this.showToast('画布已经是空白状态');
      return;
    }
    this.pixels = createEmptyPixels(this.artwork.gridSize);
    this.syncArtworkObject();
    this.renderVersion++;
    this.commitSnapshot('清空画布像素');
    this.showToast('已清空画布（可点击撤销恢复）');
  }

  private cycleMirrorMode(): void {
    if (this.mirrorMode === MirrorMode.NONE) {
      this.mirrorMode = MirrorMode.HORIZONTAL;
      this.showToast('🪞 已开启：左右镜像对称');
    } else if (this.mirrorMode === MirrorMode.HORIZONTAL) {
      this.mirrorMode = MirrorMode.VERTICAL;
      this.showToast('🪞 已开启：上下镜像对称');
    } else if (this.mirrorMode === MirrorMode.VERTICAL) {
      this.mirrorMode = MirrorMode.QUAD;
      this.showToast('🪞 已开启：四象限万花筒对称');
    } else {
      this.mirrorMode = MirrorMode.NONE;
      this.showToast('已关闭镜像对称');
    }
  }

  private getMirrorLabel(): string {
    if (this.mirrorMode === MirrorMode.HORIZONTAL) {
      return '左右镜像';
    }
    if (this.mirrorMode === MirrorMode.VERTICAL) {
      return '上下镜像';
    }
    if (this.mirrorMode === MirrorMode.QUAD) {
      return '四象限';
    }
    return '无镜像';
  }

  private adjustZoom(delta: number): void {
    let next = Math.round((this.zoomScale + delta) * 10) / 10;
    if (next < 0.8) {
      next = 0.8;
    }
    if (next > 1.3) {
      next = 1.3;
    }
    this.zoomScale = next;
    this.renderVersion++;
  }

  // ==================== 贴纸与手账文字增删改查 ====================

  private addEmojiSticker(emoji: string): void {
    const offset = (this.stickers.length % 5) * 0.06;
    const item: StickerItem = {
      id: `st_${Date.now()}_${Math.floor(Math.random() * 1000)}`,
      content: emoji,
      isText: false,
      xRatio: 0.35 + offset,
      yRatio: 0.35 + offset,
      fontSize: 26,
      color: '#FFFFFF',
      rotation: 0
    };
    const next = cloneStickers(this.stickers);
    next.push(item);
    this.stickers = next;
    this.selectedStickerId = item.id;
    this.syncArtworkObject();
    this.commitSnapshot(`添加贴纸 ${emoji}`);
  }

  private addTextSticker(): void {
    const trimmed = this.customTextInput.trim();
    if (trimmed.length === 0) {
      this.showToast('请输入手账文字内容');
      return;
    }
    const item: StickerItem = {
      id: `txt_${Date.now()}_${Math.floor(Math.random() * 1000)}`,
      content: trimmed,
      isText: true,
      xRatio: 0.5,
      yRatio: 0.82,
      fontSize: 16,
      color: this.customTextColor,
      rotation: 0
    };
    const next = cloneStickers(this.stickers);
    next.push(item);
    this.stickers = next;
    this.selectedStickerId = item.id;
    this.customTextInput = '';
    this.syncArtworkObject();
    this.commitSnapshot(`添加文字「${trimmed}」`);
  }

  private getSelectedSticker(): StickerItem | null {
    for (let i = 0; i < this.stickers.length; i++) {
      if (this.stickers[i].id === this.selectedStickerId) {
        return this.stickers[i];
      }
    }
    return null;
  }

  private updateSelectedSticker(sizeDelta: number, rotDelta: number, newColor?: string): void {
    if (this.selectedStickerId === '') {
      return;
    }
    const next = cloneStickers(this.stickers);
    let updated = false;
    for (let i = 0; i < next.length; i++) {
      if (next[i].id === this.selectedStickerId) {
        let nextSize = next[i].fontSize + sizeDelta;
        if (nextSize < 10) {
          nextSize = 10;
        }
        if (nextSize > 48) {
          nextSize = 48;
        }
        next[i].fontSize = nextSize;
        next[i].rotation = (next[i].rotation + rotDelta) % 360;
        if (newColor !== undefined) {
          next[i].color = newColor;
        }
        updated = true;
        break;
      }
    }
    if (updated) {
      this.stickers = next;
      this.syncArtworkObject();
      this.commitSnapshot('调整图层样式');
    }
  }

  private deleteSelectedSticker(): void {
    if (this.selectedStickerId === '') {
      return;
    }
    const next: StickerItem[] = [];
    for (let i = 0; i < this.stickers.length; i++) {
      if (this.stickers[i].id !== this.selectedStickerId) {
        next.push(this.stickers[i]);
      }
    }
    this.stickers = next;
    this.selectedStickerId = next.length > 0 ? next[next.length - 1].id : '';
    this.syncArtworkObject();
    this.commitSnapshot('删除贴纸/文字图层');
  }

  private moveStickerPosition(id: string, xRatio: number, yRatio: number): void {
    const next = cloneStickers(this.stickers);
    for (let i = 0; i < next.length; i++) {
      if (next[i].id === id) {
        next[i].xRatio = xRatio;
        next[i].yRatio = yRatio;
        break;
      }
    }
    this.stickers = next;
  }

  private handleSelectFrameTheme(theme: FrameTheme): void {
    const next = cloneArtwork(this.artwork);
    next.frameTheme = theme;
    this.artwork = next;
    this.hasUnsavedChanges = true;
  }

  private handleCaptionChange(val: string): void {
    const next = cloneArtwork(this.artwork);
    next.caption = val;
    this.artwork = next;
    this.hasUnsavedChanges = true;
  }

  private toggleArtworkFavorite(): void {
    const next = cloneArtwork(this.artwork);
    next.isFavorite = !next.isFavorite;
    this.artwork = next;
    this.hasUnsavedChanges = true;
    this.showToast(next.isFavorite ? '★ 已标记为收藏作品' : '已取消收藏');
  }

  private getCurrentCanvasPx(): number {
    return Math.round(256 * this.zoomScale);
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column({ space: 0 }) {
        // 1. 顶部专业操作栏
        this.buildTopBar()

        // 2. 画布快捷控制 HUD 条
        this.buildCanvasHudBar()

        // 3. 中央交互像素画布舞台
        this.buildCanvasStage()

        // 4. 底部三合一创意控制坞
        this.buildBottomStudioDock()
      }
      .width('100%')
      .height('100%')
      .linearGradient({
        angle: 180,
        colors: [['#070A16', 0.0], ['#0E1429', 0.6], ['#090D1C', 1.0]]
      })

      // 修改标题弹窗
      if (this.showTitleDialog) {
        this.buildTitleEditModal()
      }

      // 拍立得成片预览弹窗
      if (this.showPreview) {
        PolaroidPreviewOverlay({
          artwork: this.artwork,
          renderVersion: this.renderVersion,
          onClose: () => {
            this.showPreview = false;
          },
          onSelectTheme: (theme: FrameTheme) => {
            this.handleSelectFrameTheme(theme);
          },
          onExportCard: async () => {
            await this.handleSave(true);
            this.showToast('✨ 拍立得手账成片已保存至作品库');
            this.showPreview = false;
          }
        })
      }
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  buildTopBar() {
    Row({ space: 8 }) {
      // 返回按钮
      Text('←')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor('#F8FAFC')
        .width(34)
        .height(34)
        .textAlign(TextAlign.Center)
        .backgroundColor('#161E38')
        .border({ width: 1, color: '#27355E', radius: 10 })
        .borderRadius(10)
        .onClick(() => {
          this.handleBack();
        })

      // 作品标题（点击可编辑）
      Column({ space: 1 }) {
        Row({ space: 4 }) {
          Text(this.artwork.title)
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor('#F8FAFC')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .constraintSize({ maxWidth: 110 })

          Text('✎')
            .fontSize(11)
            .fontColor('#22D3EE')
        }

        Text(this.hasUnsavedChanges ? '● 未保存更改' : `${this.artwork.gridSize}×${this.artwork.gridSize} · 已同步`)
          .fontSize(10)
          .fontColor(this.hasUnsavedChanges ? '#FACC15' : '#64748B')
      }
      .alignItems(HorizontalAlign.Start)
      .onClick(() => {
        this.titleEditInput = this.artwork.title;
        this.showTitleDialog = true;
      })

      Blank()

      // 撤销按钮
      Row({ space: 2 }) {
        Text('↶')
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.canUndo ? '#F8FAFC' : '#475569')
        if (this.undoCount > 0) {
          Text(`${this.undoCount}`)
            .fontSize(9)
            .fontColor('#22D3EE')
        }
      }
      .padding({ left: 8, right: 8 })
      .height(34)
      .backgroundColor(this.canUndo ? '#161E38' : '#0E1426')
      .border({ width: 1, color: this.canUndo ? '#334155' : '#1E293B', radius: 10 })
      .borderRadius(10)
      .onClick(() => {
        this.handleUndo();
      })

      // 重做按钮
      Row({ space: 2 }) {
        Text('↷')
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.canRedo ? '#F8FAFC' : '#475569')
        if (this.redoCount > 0) {
          Text(`${this.redoCount}`)
            .fontSize(9)
            .fontColor('#A855F7')
        }
      }
      .padding({ left: 8, right: 8 })
      .height(34)
      .backgroundColor(this.canRedo ? '#161E38' : '#0E1426')
      .border({ width: 1, color: this.canRedo ? '#334155' : '#1E293B', radius: 10 })
      .borderRadius(10)
      .onClick(() => {
        this.handleRedo();
      })

      // 拍立得预览按钮
      Text('📸')
        .fontSize(15)
        .width(34)
        .height(34)
        .textAlign(TextAlign.Center)
        .backgroundColor('#1E1B4B')
        .border({ width: 1, color: '#7C3AED', radius: 10 })
        .borderRadius(10)
        .onClick(() => {
          this.syncArtworkObject();
          this.showPreview = true;
        })

      // 保存按钮
      Text('保存')
        .fontSize(12)
        .fontWeight(FontWeight.Bold)
        .fontColor('#FFFFFF')
        .padding({ left: 11, right: 11 })
        .height(34)
        .textAlign(TextAlign.Center)
        .borderRadius(10)
        .linearGradient({
          angle: 135,
          colors: [['#7C3AED', 0.0], ['#22D3EE', 1.0]]
        })
        .onClick(() => {
          this.handleSave(false);
        })
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 12, bottom: 8 })
  }

  @Builder
  buildCanvasHudBar() {
    Row({ space: 6 }) {
      // 镜像对称切换按钮
      Text(`🪞 ${this.getMirrorLabel()}`)
        .fontSize(11)
        .fontWeight(this.mirrorMode !== MirrorMode.NONE ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.mirrorMode !== MirrorMode.NONE ? '#22D3EE' : '#CBD5E1')
        .padding({ left: 9, right: 9, top: 5, bottom: 5 })
        .backgroundColor(this.mirrorMode !== MirrorMode.NONE ? 'rgba(34, 211, 238, 0.14)' : '#131A32')
        .border({
          width: 1,
          color: this.mirrorMode !== MirrorMode.NONE ? '#22D3EE' : '#243056',
          radius: 10
        })
        .borderRadius(10)
        .onClick(() => {
          this.cycleMirrorMode();
        })

      // 网格开关
      Text(this.showGrid ? '▦ 网格开' : '▢ 网格关')
        .fontSize(11)
        .fontColor(this.showGrid ? '#A78BFA' : '#94A3B8')
        .padding({ left: 9, right: 9, top: 5, bottom: 5 })
        .backgroundColor('#131A32')
        .border({ width: 1, color: this.showGrid ? '#7C3AED' : '#243056', radius: 10 })
        .borderRadius(10)
        .onClick(() => {
          this.showGrid = !this.showGrid;
        })

      Blank()

      // 画布缩放控制
      Row({ space: 4 }) {
        Text('－')
          .fontSize(12)
          .fontColor('#CBD5E1')
          .width(24)
          .height(24)
          .textAlign(TextAlign.Center)
          .backgroundColor('#1E293B')
          .borderRadius(6)
          .onClick(() => {
            this.adjustZoom(-0.1);
          })

        Text(`${Math.round(this.zoomScale * 100)}%`)
          .fontSize(11)
          .fontWeight(FontWeight.Medium)
          .fontColor('#E2E8F0')
          .width(38)
          .textAlign(TextAlign.Center)

        Text('＋')
          .fontSize(12)
          .fontColor('#CBD5E1')
          .width(24)
          .height(24)
          .textAlign(TextAlign.Center)
          .backgroundColor('#1E293B')
          .borderRadius(6)
          .onClick(() => {
            this.adjustZoom(0.1);
          })
      }

      // 清空按钮
      Text('清空')
        .fontSize(11)
        .fontColor('#FCA5A5')
        .padding({ left: 8, right: 8, top: 5, bottom: 5 })
        .backgroundColor('rgba(239, 68, 68, 0.14)')
        .border({ width: 1, color: 'rgba(239, 68, 68, 0.35)', radius: 10 })
        .borderRadius(10)
        .onClick(() => {
          this.handleClearCanvas();
        })
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 2, bottom: 6 })
  }

  @Builder
  buildCanvasStage() {
    Column({ space: 6 }) {
      // 交互提示条
      Row({ space: 8 }) {
        Text(this.activeDockTab === 1 ? '✨ 图层拖拽模式：拖动贴纸/文字可自由排版' : `⚡ ${this.lastActionDesc}`)
          .fontSize(11)
          .fontColor(this.activeDockTab === 1 ? '#22D3EE' : '#94A3B8')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)

        Text(`像素 ${PixelAlgorithm.countPaintedPixels(this.pixels)}`)
          .fontSize(10)
          .fontColor('#64748B')
      }
      .width('100%')
      .padding({ left: 16, right: 16 })

      // 可滚动居中画布容器（支持放大不裁切）
      Scroll() {
        Column() {
          Stack({ alignContent: Alignment.Center }) {
            PixelCanvasView({
              pixels: this.pixels,
              stickers: this.stickers,
              gridSize: this.artwork.gridSize,
              canvasSize: this.getCurrentCanvasPx(),
              renderVersion: this.renderVersion,
              showGrid: this.showGrid,
              mirrorMode: this.mirrorMode,
              interactive: true,
              stickerMode: this.activeDockTab === 1,
              selectedStickerId: this.selectedStickerId,
              darkCheckerboard: true,
              onStrokeStart: () => {
                this.handleStrokeStart();
              },
              onCellInteract: (row: number, col: number, isStart: boolean) => {
                this.handleCellInteract(row, col, isStart);
              },
              onStrokeEnd: () => {
                this.handleStrokeEnd();
              },
              onStickerSelect: (id: string) => {
                this.selectedStickerId = id;
              },
              onStickerMove: (id: string, xRatio: number, yRatio: number) => {
                this.moveStickerPosition(id, xRatio, yRatio);
              },
              onStickerMoveEnd: () => {
                this.syncArtworkObject();
                this.commitSnapshot('移动贴纸/文字位置');
              }
            })
          }
          .padding(8)
          .backgroundColor('#0F152B')
          .borderRadius(20)
          .border({
            width: 1.5,
            color: this.activeDockTab === 1 ? '#22D3EE' : '#312E81'
          })
          .shadow({
            radius: 26,
            color: this.activeDockTab === 1 ? 'rgba(34, 211, 238, 0.35)' : 'rgba(124, 58, 237, 0.35)',
            offsetX: 0,
            offsetY: 6
          })
        }
        .width('100%')
        .constraintSize({ minHeight: 280 })
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .padding({ top: 4, bottom: 8 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .layoutWeight(1)
  }

  @Builder
  buildBottomStudioDock() {
    Column({ space: 10 }) {
      // 3大工作模式切换标签栏
      Row({ space: 8 }) {
        this.buildDockTab(0, '🎨 像素绘图')
        this.buildDockTab(1, `✨ 贴纸文字 (${this.stickers.length})`)
        this.buildDockTab(2, '📸 拍立得手账')
      }
      .width('100%')

      // 对应面板内容
      if (this.activeDockTab === 0) {
        this.buildDrawPanel()
      } else if (this.activeDockTab === 1) {
        this.buildStickerPanel()
      } else {
        this.buildPolaroidPanel()
      }
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 12, bottom: 16 })
    .backgroundColor('#10162B')
    .border({ width: { top: 1.2 }, color: '#243056' })
    .borderRadius({ topLeft: 22, topRight: 22 })
  }

  @Builder
  buildDockTab(index: number, label: string) {
    Text(label)
      .layoutWeight(1)
      .height(34)
      .textAlign(TextAlign.Center)
      .fontSize(12)
      .fontWeight(this.activeDockTab === index ? FontWeight.Bold : FontWeight.Medium)
      .fontColor(this.activeDockTab === index ? '#FFFFFF' : '#94A3B8')
      .borderRadius(12)
      .backgroundColor(this.activeDockTab === index ? '#252F54' : '#0B1021')
      .border({
        width: 1,
        color: this.activeDockTab === index ? '#22D3EE' : '#1E293B',
        radius: 12
      })
      .onClick(() => {
        this.activeDockTab = index;
      })
  }

  @Builder
  buildDrawPanel() {
    Column({ space: 10 }) {
      // 4 大核心绘图工具栏
      Row({ space: 8 }) {
        this.buildToolButton(ToolType.BRUSH, '🖌️', '画笔')
        this.buildToolButton(ToolType.ERASER, '🧽', '橡皮擦')
        this.buildToolButton(ToolType.BUCKET, '🪣', '油漆桶')
        this.buildToolButton(ToolType.EYEDROPPER, '🎯', '吸管取色')
      }
      .width('100%')

      // 4 套主题调色盘切换 + 当前色值显示
      Row({ space: 6 }) {
        Scroll() {
          Row({ space: 6 }) {
            ForEach(PALETTE_PRESETS, (preset: PalettePreset, idx: number) => {
              Text(preset.name)
                .fontSize(11)
                .fontWeight(this.selectedPaletteIdx === idx ? FontWeight.Bold : FontWeight.Normal)
                .fontColor(this.selectedPaletteIdx === idx ? '#0F172A' : '#94A3B8')
                .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                .backgroundColor(this.selectedPaletteIdx === idx ? '#22D3EE' : '#161E38')
                .borderRadius(10)
                .onClick(() => {
                  this.selectedPaletteIdx = idx;
                })
            }, (preset: PalettePreset) => preset.name)
          }
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .layoutWeight(1)

        // 当前颜色预览徽章
        Row({ space: 5 }) {
          Row()
            .width(14)
            .height(14)
            .borderRadius(7)
            .backgroundColor(this.selectedColor)
            .border({ width: 1.5, color: '#FFFFFF' })
          Text(this.selectedColor)
            .fontSize(10)
            .fontWeight(FontWeight.Medium)
            .fontColor('#E2E8F0')
        }
        .padding({ left: 7, right: 8, top: 4, bottom: 4 })
        .backgroundColor('#0B1021')
        .border({ width: 1, color: '#243056', radius: 10 })
        .borderRadius(10)
      }
      .width('100%')

      // 2×8 专业色彩矩阵
      Grid() {
        ForEach(PALETTE_PRESETS[this.selectedPaletteIdx].colors, (hex: string) => {
          GridItem() {
            Stack({ alignContent: Alignment.Center }) {
              Row()
                .width(30)
                .height(30)
                .borderRadius(9)
                .backgroundColor(hex)
                .border({
                  width: this.selectedColor === hex ? 2.5 : 1,
                  color: this.selectedColor === hex ? '#FFFFFF' : 'rgba(255, 255, 255, 0.22)'
                })
                .shadow({
                  radius: this.selectedColor === hex ? 10 : 0,
                  color: hex,
                  offsetX: 0,
                  offsetY: 0
                })
            }
            .width('100%')
            .height(34)
            .onClick(() => {
              this.selectedColor = hex;
              if (this.currentTool === ToolType.ERASER || this.currentTool === ToolType.EYEDROPPER) {
                this.currentTool = ToolType.BRUSH;
              }
            })
          }
        }, (hex: string) => `${this.selectedPaletteIdx}_${hex}`)
      }
      .columnsTemplate('1fr 1fr 1fr 1fr 1fr 1fr 1fr 1fr')
      .rowsGap(6)
      .columnsGap(4)
      .width('100%')
      .height(78)
    }
    .width('100%')
  }

  @Builder
  buildToolButton(tool: ToolType, icon: string, label: string) {
    Row({ space: 4 }) {
      Text(icon)
        .fontSize(14)
      Text(label)
        .fontSize(11)
        .fontWeight(this.currentTool === tool ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.currentTool === tool ? '#FFFFFF' : '#CBD5E1')
    }
    .layoutWeight(1)
    .height(36)
    .justifyContent(FlexAlign.Center)
    .borderRadius(11)
    .backgroundColor(this.currentTool === tool ? '#312E81' : '#161E38')
    .border({
      width: this.currentTool === tool ? 1.5 : 1,
      color: this.currentTool === tool ? '#22D3EE' : '#243056',
      radius: 11
    })
    .onClick(() => {
      this.currentTool = tool;
    })
  }

  @Builder
  buildStickerPanel() {
    Column({ space: 10 }) {
      // 添加自定义手账文字行
      Row({ space: 6 }) {
        TextInput({ placeholder: '输入手账贴纸文字（如：DAY 01）', text: this.customTextInput })
          .placeholderColor('#64748B')
          .fontColor('#FFFFFF')
          .fontSize(12)
          .height(36)
          .layoutWeight(1)
          .backgroundColor('#0B1021')
          .border({ width: 1, color: '#243056', radius: 10 })
          .borderRadius(10)
          .padding({ left: 10, right: 10 })
          .onChange((val: string) => {
            this.customTextInput = val;
          })

        Text('＋ 文字')
          .fontSize(12)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
          .padding({ left: 12, right: 12 })
          .height(36)
          .textAlign(TextAlign.Center)
          .borderRadius(10)
          .linearGradient({
            angle: 135,
            colors: [['#7C3AED', 0.0], ['#EC4899', 1.0]]
          })
          .onClick(() => {
            this.addTextSticker();
          })
      }
      .width('100%')

      // 表情贴纸库横向滚动条
      Scroll() {
        Row({ space: 8 }) {
          ForEach(STICKER_PRESETS, (emoji: string) => {
            Text(emoji)
              .fontSize(20)
              .width(38)
              .height(38)
              .textAlign(TextAlign.Center)
              .backgroundColor('#161E38')
              .border({ width: 1, color: '#243056', radius: 10 })
              .borderRadius(10)
              .onClick(() => {
                this.addEmojiSticker(emoji);
              })
          }, (emoji: string) => emoji)
        }
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .width('100%')

      // 已添加图层选择与属性微调器
      if (this.stickers.length === 0) {
        Text('点击上方贴纸或输入文字添加到画布，在画布上可直接拖拽移动位置')
          .fontSize(11)
          .fontColor('#64748B')
          .width('100%')
          .textAlign(TextAlign.Center)
          .padding({ top: 10, bottom: 10 })
      } else {
        // 图层切换胶囊
        Scroll() {
          Row({ space: 6 }) {
            ForEach(this.stickers, (s: StickerItem, index: number) => {
              Text(`#${index + 1} ${s.content}`)
                .fontSize(11)
                .fontColor(this.selectedStickerId === s.id ? '#0F172A' : '#CBD5E1')
                .fontWeight(this.selectedStickerId === s.id ? FontWeight.Bold : FontWeight.Normal)
                .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                .backgroundColor(this.selectedStickerId === s.id ? '#22D3EE' : '#161E38')
                .borderRadius(10)
                .onClick(() => {
                  this.selectedStickerId = s.id;
                })
            }, (s: StickerItem) => `${s.id}_${s.content}`)
          }
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .width('100%')

        // 选中图层操控条（缩放、旋转、换色、删除）
        if (this.getSelectedSticker() !== null) {
          Row({ space: 6 }) {
            this.buildMiniActionBtn('A-', () => this.updateSelectedSticker(-3, 0))
            this.buildMiniActionBtn('A+', () => this.updateSelectedSticker(3, 0))
            this.buildMiniActionBtn('↺ -15°', () => this.updateSelectedSticker(0, -15))
            this.buildMiniActionBtn('↻ +15°', () => this.updateSelectedSticker(0, 15))

            Row({ space: 4 }) {
              ForEach(this.stickerTextColors, (c: string) => {
                Row()
                  .width(14)
                  .height(14)
                  .borderRadius(7)
                  .backgroundColor(c)
                  .border({ width: 1, color: '#CBD5E1' })
                  .onClick(() => {
                    this.customTextColor = c;
                    this.updateSelectedSticker(0, 0, c);
                  })
              }, (c: string) => c)
            }

            Blank()

            Text('删')
              .fontSize(11)
              .fontWeight(FontWeight.Bold)
              .fontColor('#FCA5A5')
              .padding({ left: 9, right: 9, top: 5, bottom: 5 })
              .backgroundColor('rgba(239, 68, 68, 0.2)')
              .borderRadius(8)
              .onClick(() => {
                this.deleteSelectedSticker();
              })
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
        }
      }
    }
    .width('100%')
  }

  @Builder
  buildMiniActionBtn(label: string, action: () => void) {
    Text(label)
      .fontSize(10)
      .fontWeight(FontWeight.Medium)
      .fontColor('#E2E8F0')
      .padding({ left: 7, right: 7, top: 5, bottom: 5 })
      .backgroundColor('#1E293B')
      .border({ width: 1, color: '#334155', radius: 7 })
      .borderRadius(7)
      .onClick(() => {
        action();
      })
  }

  @Builder
  buildPolaroidPanel() {
    Column({ space: 10 }) {
      // 相框主题选择
      Row({ space: 8 }) {
        ForEach(FRAME_STYLES, (cfg: FrameStyleConfig) => {
          Column({ space: 4 }) {
            Row()
              .width(18)
              .height(18)
              .borderRadius(9)
              .backgroundColor(cfg.cardBg)
              .border({ width: 2, color: cfg.borderColor })

            Text(cfg.label)
              .fontSize(10)
              .fontWeight(this.artwork.frameTheme === cfg.theme ? FontWeight.Bold : FontWeight.Normal)
              .fontColor(this.artwork.frameTheme === cfg.theme ? '#22D3EE' : '#CBD5E1')
          }
          .layoutWeight(1)
          .padding({ top: 8, bottom: 8 })
          .backgroundColor(this.artwork.frameTheme === cfg.theme ? '#1E293B' : '#0B1021')
          .border({
            width: this.artwork.frameTheme === cfg.theme ? 1.5 : 1,
            color: this.artwork.frameTheme === cfg.theme ? '#22D3EE' : '#243056',
            radius: 12
          })
          .borderRadius(12)
          .onClick(() => {
            this.handleSelectFrameTheme(cfg.theme);
          })
        }, (cfg: FrameStyleConfig) => cfg.theme)
      }
      .width('100%')

      // 手账寄语输入框
      Row({ space: 8 }) {
        TextInput({ placeholder: '写一句拍立得底部手账寄语...', text: this.artwork.caption })
          .placeholderColor('#64748B')
          .fontColor('#FFFFFF')
          .fontSize(12)
          .height(36)
          .layoutWeight(1)
          .backgroundColor('#0B1021')
          .border({ width: 1, color: '#243056', radius: 10 })
          .borderRadius(10)
          .padding({ left: 10, right: 10 })
          .onChange((val: string) => {
            this.handleCaptionChange(val);
          })

        Text(this.artwork.isFavorite ? '★ 已收藏' : '☆ 收藏')
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.artwork.isFavorite ? '#0F172A' : '#FACC15')
          .padding({ left: 10, right: 10 })
          .height(36)
          .textAlign(TextAlign.Center)
          .backgroundColor(this.artwork.isFavorite ? '#FACC15' : '#161E38')
          .border({ width: 1, color: '#FACC15', radius: 10 })
          .borderRadius(10)
          .onClick(() => {
            this.toggleArtworkFavorite();
          })
      }
      .width('100%')

      // 快捷灵感文案 + 打开成片预览按钮
      Row({ space: 8 }) {
        Scroll() {
          Row({ space: 6 }) {
            ForEach(this.captionTemplates, (tpl: string) => {
              Text(tpl.split(' · ')[0])
                .fontSize(10)
                .fontColor('#94A3B8')
                .padding({ left: 8, right: 8, top: 5, bottom: 5 })
                .backgroundColor('#161E38')
                .borderRadius(8)
                .onClick(() => {
                  this.handleCaptionChange(tpl);
                })
            }, (tpl: string) => tpl)
          }
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .layoutWeight(1)

        Text('📸 成片预览')
          .fontSize(12)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
          .padding({ left: 14, right: 14, top: 7, bottom: 7 })
          .borderRadius(10)
          .linearGradient({
            angle: 135,
            colors: [['#7C3AED', 0.0], ['#22D3EE', 1.0]]
          })
          .onClick(() => {
            this.syncArtworkObject();
            this.showPreview = true;
          })
      }
      .width('100%')
    }
    .width('100%')
  }

  @Builder
  buildTitleEditModal() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('rgba(4, 7, 18, 0.78)')
        .onClick(() => {
          this.showTitleDialog = false;
        })

      Column({ space: 14 }) {
        Text('✏️ 修改作品标题')
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor('#F8FAFC')
          .width('100%')

        TextInput({ placeholder: '输入新作品标题', text: this.titleEditInput })
          .placeholderColor('#64748B')
          .fontColor('#FFFFFF')
          .fontSize(14)
          .height(42)
          .backgroundColor('#0D1326')
          .border({ width: 1, color: '#334155', radius: 10 })
          .borderRadius(10)
          .padding({ left: 12, right: 12 })
          .onChange((val: string) => {
            this.titleEditInput = val;
          })

        Row({ space: 10 }) {
          Text('取消')
            .layoutWeight(1)
            .height(40)
            .textAlign(TextAlign.Center)
            .fontSize(14)
            .fontColor('#CBD5E1')
            .backgroundColor('#1E293B')
            .borderRadius(10)
            .onClick(() => {
              this.showTitleDialog = false;
            })

          Text('确定')
            .layoutWeight(1)
            .height(40)
            .textAlign(TextAlign.Center)
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FFFFFF')
            .borderRadius(10)
            .linearGradient({
              angle: 135,
              colors: [['#7C3AED', 0.0], ['#22D3EE', 1.0]]
            })
            .onClick(() => {
              const trimmed = this.titleEditInput.trim();
              if (trimmed.length === 0) {
                this.showToast('标题不能为空');
                return;
              }
              const next = cloneArtwork(this.artwork);
              next.title = trimmed;
              this.artwork = next;
              this.hasUnsavedChanges = true;
              this.showTitleDialog = false;
            })
        }
        .width('100%')
      }
      .width('84%')
      .constraintSize({ maxWidth: 320 })
      .padding(20)
      .backgroundColor('#131930')
      .borderRadius(18)
      .border({ width: 1.2, color: '#334155' })
    }
    .width('100%')
    .height('100%')
    .zIndex(90)
  }
}