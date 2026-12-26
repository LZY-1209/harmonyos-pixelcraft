/**
 * PixelCraft 像素工坊 - 暗黑霓虹作品库首页
 * 支持作品实时缩略图展示、搜索与收藏筛选、新建/重命名/复制/删除、拍立得快速预览与二次编辑
 */
import { router, promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import {
  FRAME_STYLES,
  FrameStyleConfig,
  FrameTheme,
  PixelArtwork,
  cloneArtwork,
  createEmptyPixels,
  formatTimestamp,
  getFrameStyleConfig
} from '../model/PixelModels';
import { PixelAlgorithm } from '../manager/HistoryManager';
import { StorageManager } from '../manager/StorageManager';
import { PixelCanvasView } from '../components/PixelCanvasView';
import { PolaroidPreviewOverlay } from '../components/PolaroidPreviewOverlay';

interface EditorRouteParams {
  artworkId: string;
}

function createPlaceholderArtwork(): PixelArtwork {
  const now = Date.now();
  return {
    id: 'placeholder',
    title: '未命名作品',
    gridSize: 16,
    pixels: createEmptyPixels(16),
    stickers: [],
    frameTheme: FrameTheme.CYBER_NEON,
    caption: '',
    isFavorite: false,
    createdAt: now,
    updatedAt: now
  };
}

@Entry
@Component
struct Index {
  @State artworks: PixelArtwork[] = [];
  @State searchKeyword: string = '';
  @State onlyFavorites: boolean = false;
  @State listVersion: number = 0;

  // 新建作品弹窗状态
  @State showCreateModal: boolean = false;
  @State newTitle: string = '';
  @State newGridSize: number = 16;
  @State newFrameTheme: FrameTheme = FrameTheme.CYBER_NEON;

  // 重命名弹窗状态
  @State showRenameModal: boolean = false;
  @State renameTargetId: string = '';
  @State renameInput: string = '';

  // 删除确认弹窗状态
  @State showDeleteModal: boolean = false;
  @State deleteTargetId: string = '';
  @State deleteTargetTitle: string = '';

  // 拍立得快捷预览弹窗状态
  @State showPreviewModal: boolean = false;
  @State previewArtwork: PixelArtwork = createPlaceholderArtwork();

  private storage: StorageManager = StorageManager.getInstance();

  async aboutToAppear(): Promise<void> {
    try {
      const ctx = getContext(this) as common.Context;
      await this.storage.init(ctx);
    } catch (err) {
      await this.storage.init();
    }
    this.refreshList();
  }

  onPageShow(): void {
    this.refreshList();
  }

  private refreshList(): void {
    this.artworks = this.storage.searchArtworks(this.searchKeyword, this.onlyFavorites);
    this.listVersion++;
  }

  private showToast(msg: string): void {
    try {
      promptAction.showToast({
        message: msg,
        duration: 1800
      });
    } catch (err) {
      // 忽略预览器弹窗异常
    }
  }

  private openEditor(artworkId: string): void {
    const params: EditorRouteParams = { artworkId: artworkId };
    try {
      router.pushUrl({
        url: 'pages/EditorPage',
        params: params
      });
    } catch (err) {
      this.showToast('跳转编辑器失败，请检查路由配置');
    }
  }

  private getTotalArtworksCount(): number {
    return this.storage.getAllArtworks().length;
  }

  private getFavoriteCount(): number {
    const all = this.storage.getAllArtworks();
    let cnt = 0;
    for (let i = 0; i < all.length; i++) {
      if (all[i].isFavorite) {
        cnt++;
      }
    }
    return cnt;
  }

  private getTotalPaintedPixels(): number {
    const all = this.storage.getAllArtworks();
    let total = 0;
    for (let i = 0; i < all.length; i++) {
      total += PixelAlgorithm.countPaintedPixels(all[i].pixels);
    }
    return total;
  }

  private async handleCreateConfirm(): Promise<void> {
    const finalTitle = this.newTitle.trim().length > 0
      ? this.newTitle.trim()
      : `像素手账 #${this.getTotalArtworksCount() + 1}`;
    const created = await this.storage.createNewArtwork(finalTitle, this.newGridSize, this.newFrameTheme);
    this.showCreateModal = false;
    this.newTitle = '';
    this.refreshList();
    this.openEditor(created.id);
  }

  private async handleRenameConfirm(): Promise<void> {
    const trimmed = this.renameInput.trim();
    if (trimmed.length === 0) {
      this.showToast('作品名称不能为空');
      return;
    }
    const ok = await this.storage.renameArtwork(this.renameTargetId, trimmed);
    this.showRenameModal = false;
    if (ok) {
      this.refreshList();
      this.showToast('已更新作品名称');
    }
  }

  private async handleDeleteConfirm(): Promise<void> {
    const ok = await this.storage.deleteArtwork(this.deleteTargetId);
    this.showDeleteModal = false;
    if (ok) {
      this.refreshList();
      this.showToast('已删除该作品');
    }
  }

  private async handleToggleFavorite(id: string): Promise<void> {
    const isFav = await this.storage.toggleFavorite(id);
    this.refreshList();
    this.showToast(isFav ? '★ 已加入收藏夹' : '已取消收藏');
  }

  private async handleDuplicate(id: string): Promise<void> {
    const copied = await this.storage.duplicateArtwork(id);
    if (copied !== null) {
      this.refreshList();
      this.showToast(`已创建副本「${copied.title}」`);
    }
  }

  private openPreview(art: PixelArtwork): void {
    this.previewArtwork = cloneArtwork(art);
    this.showPreviewModal = true;
  }

  private async handlePreviewThemeChange(theme: FrameTheme): Promise<void> {
    const updated = cloneArtwork(this.previewArtwork);
    updated.frameTheme = theme;
    this.previewArtwork = updated;
    await this.storage.saveArtwork(updated);
    this.refreshList();
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      // 主界面内容
      Column({ space: 0 }) {
        // 顶部炫彩工坊 Hero 栏
        this.buildHeroHeader()

        // 搜索栏 + 筛选切换
        this.buildSearchAndFilterBar()

        // 作品列表区
        if (this.artworks.length === 0) {
          this.buildEmptyState()
        } else {
          Scroll() {
            Grid() {
              ForEach(this.artworks, (item: PixelArtwork) => {
                GridItem() {
                  this.buildArtworkCard(item)
                }
              }, (item: PixelArtwork) => `${item.id}_${item.updatedAt}_${item.isFavorite}_${item.title}_${item.frameTheme}_${this.listVersion}`)
            }
            .columnsTemplate('1fr 1fr')
            .columnsGap(12)
            .rowsGap(14)
            .width('100%')
            .padding({ left: 16, right: 16, top: 8, bottom: 90 })
          }
          .layoutWeight(1)
          .scrollBar(BarState.Off)
        }
      }
      .width('100%')
      .height('100%')
      .linearGradient({
        angle: 180,
        colors: [['#080B18', 0.0], ['#0F152A', 0.55], ['#090D1D', 1.0]]
      })

      // 右下角悬浮霓虹新建按钮
      Row({ space: 6 }) {
        Text('＋')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
        Text('新建像素手账')
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
      }
      .padding({ left: 18, right: 20, top: 13, bottom: 13 })
      .borderRadius(26)
      .linearGradient({
        angle: 135,
        colors: [['#7C3AED', 0.0], ['#EC4899', 0.55], ['#22D3EE', 1.0]]
      })
      .shadow({
        radius: 24,
        color: 'rgba(124, 58, 237, 0.65)',
        offsetX: 0,
        offsetY: 8
      })
      .position({ x: '100%', y: '100%' })
      .markAnchor({ x: 168, y: 74 })
      .onClick(() => {
        this.newTitle = '';
        this.newGridSize = 16;
        this.newFrameTheme = FrameTheme.CYBER_NEON;
        this.showCreateModal = true;
      })

      // 弹窗层：新建作品
      if (this.showCreateModal) {
        this.buildCreateModal()
      }

      // 弹窗层：重命名
      if (this.showRenameModal) {
        this.buildRenameModal()
      }

      // 弹窗层：删除确认
      if (this.showDeleteModal) {
        this.buildDeleteModal()
      }

      // 弹窗层：拍立得成片预览
      if (this.showPreviewModal) {
        PolaroidPreviewOverlay({
          artwork: this.previewArtwork,
          renderVersion: this.listVersion,
          onClose: () => {
            this.showPreviewModal = false;
          },
          onSelectTheme: (theme: FrameTheme) => {
            this.handlePreviewThemeChange(theme);
          },
          onExportCard: () => {
            this.showToast('✨ 拍立得手账成片已保存至作品库');
            this.showPreviewModal = false;
          }
        })
      }
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  buildHeroHeader() {
    Column({ space: 12 }) {
      Row() {
        Column({ space: 3 }) {
          Row({ space: 6 }) {
            Text('PIXELCRAFT')
              .fontSize(22)
              .fontWeight(FontWeight.Bolder)
              .letterSpacing(1.5)
              .fontColor('#FFFFFF')

            Text('STUDIO')
              .fontSize(10)
              .fontWeight(FontWeight.Bold)
              .fontColor('#0F172A')
              .padding({ left: 7, right: 7, top: 2, bottom: 2 })
              .borderRadius(8)
              .linearGradient({
                angle: 90,
                colors: [['#22D3EE', 0.0], ['#A855F7', 1.0]]
              })
          }

          Text('像素工坊 · 拍立得创意手账工作室')
            .fontSize(12)
            .fontColor('#94A3B8')
        }
        .alignItems(HorizontalAlign.Start)

        Blank()

        // 右上角霓虹徽章
        Row({ space: 4 }) {
          Text('✦')
            .fontSize(12)
            .fontColor('#22D3EE')
          Text('v2.0')
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor('#CBD5E1')
        }
        .padding({ left: 10, right: 10, top: 5, bottom: 5 })
        .backgroundColor('rgba(30, 41, 59, 0.85)')
        .border({ width: 1, color: 'rgba(34, 211, 238, 0.35)', radius: 14 })
        .borderRadius(14)
      }
      .width('100%')

      // 创意数据仪表盘条
      Row({ space: 10 }) {
        this.buildStatChip('作品总数', `${this.getTotalArtworksCount()}`, '#22D3EE')
        this.buildStatChip('精选收藏', `${this.getFavoriteCount()}`, '#FACC15')
        this.buildStatChip('累计像素', `${this.getTotalPaintedPixels()}`, '#F472B6')
      }
      .width('100%')
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 18, bottom: 12 })
  }

  @Builder
  buildStatChip(label: string, value: string, accent: string) {
    Column({ space: 2 }) {
      Text(value)
        .fontSize(17)
        .fontWeight(FontWeight.Bold)
        .fontColor(accent)
      Text(label)
        .fontSize(10)
        .fontColor('#94A3B8')
    }
    .layoutWeight(1)
    .padding({ top: 9, bottom: 9 })
    .backgroundColor('rgba(19, 25, 48, 0.88)')
    .border({ width: 1, color: 'rgba(148, 163, 184, 0.16)', radius: 14 })
    .borderRadius(14)
  }

  @Builder
  buildSearchAndFilterBar() {
    Column({ space: 10 }) {
      Row({ space: 10 }) {
        // 搜索框
        Row({ space: 6 }) {
          Text('🔍')
            .fontSize(14)
          TextInput({ placeholder: '搜索作品标题或手账寄语...', text: this.searchKeyword })
            .placeholderColor('#64748B')
            .fontColor('#F8FAFC')
            .fontSize(13)
            .backgroundColor(Color.Transparent)
            .layoutWeight(1)
            .height(36)
            .padding({ left: 2, right: 4 })
            .onChange((val: string) => {
              this.searchKeyword = val;
              this.refreshList();
            })

          if (this.searchKeyword.length > 0) {
            Text('✕')
              .fontSize(12)
              .fontColor('#94A3B8')
              .padding({ left: 6, right: 6 })
              .onClick(() => {
                this.searchKeyword = '';
                this.refreshList();
              })
          }
        }
        .layoutWeight(1)
        .padding({ left: 12, right: 8 })
        .backgroundColor('#131930')
        .border({ width: 1, color: '#243056', radius: 12 })
        .borderRadius(12)
      }
      .width('100%')

      // 全部 / 收藏 筛选胶囊
      Row({ space: 10 }) {
        Text('全部作品')
          .fontSize(12)
          .fontWeight(!this.onlyFavorites ? FontWeight.Bold : FontWeight.Normal)
          .fontColor(!this.onlyFavorites ? '#0F172A' : '#94A3B8')
          .padding({ left: 14, right: 14, top: 6, bottom: 6 })
          .borderRadius(16)
          .backgroundColor(!this.onlyFavorites ? '#22D3EE' : '#131930')
          .border({ width: 1, color: !this.onlyFavorites ? '#22D3EE' : '#243056', radius: 16 })
          .onClick(() => {
            this.onlyFavorites = false;
            this.refreshList();
          })

        Text('★ 我的收藏')
          .fontSize(12)
          .fontWeight(this.onlyFavorites ? FontWeight.Bold : FontWeight.Normal)
          .fontColor(this.onlyFavorites ? '#0F172A' : '#94A3B8')
          .padding({ left: 14, right: 14, top: 6, bottom: 6 })
          .borderRadius(16)
          .backgroundColor(this.onlyFavorites ? '#FACC15' : '#131930')
          .border({ width: 1, color: this.onlyFavorites ? '#FACC15' : '#243056', radius: 16 })
          .onClick(() => {
            this.onlyFavorites = true;
            this.refreshList();
          })

        Blank()

        Text(`共 ${this.artworks.length} 件`)
          .fontSize(11)
          .fontColor('#64748B')
      }
      .width('100%')
    }
    .width('100%')
    .padding({ left: 16, right: 16, bottom: 8 })
  }

  @Builder
  buildArtworkCard(item: PixelArtwork) {
    Column({ space: 8 }) {
      // 像素实时预览封面
      Stack({ alignContent: Alignment.TopEnd }) {
        Column() {
          PixelCanvasView({
            pixels: item.pixels,
            stickers: item.stickers,
            gridSize: item.gridSize,
            canvasSize: 138,
            renderVersion: this.listVersion,
            showGrid: false,
            interactive: false,
            darkCheckerboard: true
          })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .padding({ top: 6, bottom: 6 })
        .backgroundColor('#0B0F20')
        .borderRadius(12)
        .border({ width: 1, color: getFrameStyleConfig(item.frameTheme).borderColor })
        .onClick(() => {
          this.openEditor(item.id);
        })

        // 左上角尺寸角标
        Text(`${item.gridSize}×${item.gridSize}`)
          .fontSize(9)
          .fontWeight(FontWeight.Bold)
          .fontColor('#E2E8F0')
          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
          .backgroundColor('rgba(15, 23, 42, 0.78)')
          .borderRadius(6)
          .position({ x: 8, y: 8 })

        // 右上角收藏星标按钮
        Text(item.isFavorite ? '★' : '☆')
          .fontSize(16)
          .fontColor(item.isFavorite ? '#FACC15' : '#CBD5E1')
          .width(28)
          .height(28)
          .textAlign(TextAlign.Center)
          .backgroundColor('rgba(15, 23, 42, 0.75)')
          .borderRadius(14)
          .margin({ top: 6, right: 6 })
          .onClick(() => {
            this.handleToggleFavorite(item.id);
          })
      }
      .width('100%')

      // 标题与日期
      Column({ space: 2 }) {
        Text(item.title)
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor('#F8FAFC')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')

        Row() {
          Text(getFrameStyleConfig(item.frameTheme).label)
            .fontSize(10)
            .fontColor('#22D3EE')

          Blank()

          Text(formatTimestamp(item.updatedAt).substring(5, 16))
            .fontSize(9)
            .fontColor('#64748B')
        }
        .width('100%')
      }
      .width('100%')
      .onClick(() => {
        this.openEditor(item.id);
      })

      // 底部快捷工具栏：预览 / 改名 / 复制 / 删除
      Row({ space: 4 }) {
        Text('📸')
          .fontSize(13)
          .layoutWeight(1)
          .height(28)
          .textAlign(TextAlign.Center)
          .backgroundColor('#1A2240')
          .borderRadius(8)
          .onClick(() => {
            this.openPreview(item);
          })

        Text('✏️')
          .fontSize(12)
          .layoutWeight(1)
          .height(28)
          .textAlign(TextAlign.Center)
          .backgroundColor('#1A2240')
          .borderRadius(8)
          .onClick(() => {
            this.renameTargetId = item.id;
            this.renameInput = item.title;
            this.showRenameModal = true;
          })

        Text('📋')
          .fontSize(12)
          .layoutWeight(1)
          .height(28)
          .textAlign(TextAlign.Center)
          .backgroundColor('#1A2240')
          .borderRadius(8)
          .onClick(() => {
            this.handleDuplicate(item.id);
          })

        Text('🗑️')
          .fontSize(12)
          .layoutWeight(1)
          .height(28)
          .textAlign(TextAlign.Center)
          .backgroundColor('rgba(239, 68, 68, 0.16)')
          .borderRadius(8)
          .onClick(() => {
            this.deleteTargetId = item.id;
            this.deleteTargetTitle = item.title;
            this.showDeleteModal = true;
          })
      }
      .width('100%')
    }
    .width('100%')
    .padding(10)
    .backgroundColor('#131930')
    .borderRadius(16)
    .border({ width: 1, color: '#243056' })
    .shadow({
      radius: 14,
      color: 'rgba(0, 0, 0, 0.35)',
      offsetX: 0,
      offsetY: 6
    })
  }

  @Builder
  buildEmptyState() {
    Column({ space: 12 }) {
      Text('🎨')
        .fontSize(46)
      Text(this.onlyFavorites ? '还没有收藏任何作品' : '未找到匹配的像素作品')
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor('#CBD5E1')
      Text('点击右下角「新建像素手账」开启你的第一幅创作吧')
        .fontSize(12)
        .fontColor('#64748B')
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .padding({ bottom: 60 })
  }

  @Builder
  buildCreateModal() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('rgba(4, 7, 18, 0.80)')
        .onClick(() => {
          this.showCreateModal = false;
        })

      Column({ space: 14 }) {
        Row() {
          Text('✨ 新建像素手账')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor('#F8FAFC')
          Blank()
          Text('✕')
            .fontSize(15)
            .fontColor('#94A3B8')
            .padding(6)
            .onClick(() => {
              this.showCreateModal = false;
            })
        }
        .width('100%')

        // 作品名称输入
        Column({ space: 6 }) {
          Text('作品名称')
            .fontSize(12)
            .fontColor('#94A3B8')
            .width('100%')
          TextInput({ placeholder: '例如：霓虹小猫 / 赛博徽章', text: this.newTitle })
            .placeholderColor('#64748B')
            .fontColor('#FFFFFF')
            .fontSize(14)
            .height(42)
            .backgroundColor('#0D1326')
            .border({ width: 1, color: '#334155', radius: 10 })
            .borderRadius(10)
            .padding({ left: 12, right: 12 })
            .onChange((val: string) => {
              this.newTitle = val;
            })
        }
        .width('100%')

        // 画布分辨率选择
        Column({ space: 6 }) {
          Text('画布网格规格')
            .fontSize(12)
            .fontColor('#94A3B8')
            .width('100%')

          Row({ space: 8 }) {
            this.buildGridSizeOption(8, '8×8', '极简徽章')
            this.buildGridSizeOption(12, '12×12', '复古图标')
            this.buildGridSizeOption(16, '16×16', '精致像素')
          }
          .width('100%')
        }
        .width('100%')

        // 初始相框主题
        Column({ space: 6 }) {
          Text('初始拍立得相框')
            .fontSize(12)
            .fontColor('#94A3B8')
            .width('100%')

          Row({ space: 8 }) {
            ForEach(FRAME_STYLES, (cfg: FrameStyleConfig) => {
              Column({ space: 4 }) {
                Row()
                  .width(16)
                  .height(16)
                  .borderRadius(8)
                  .backgroundColor(cfg.cardBg)
                  .border({ width: 2, color: cfg.borderColor })
                Text(cfg.label)
                  .fontSize(10)
                  .fontColor(this.newFrameTheme === cfg.theme ? '#22D3EE' : '#94A3B8')
              }
              .layoutWeight(1)
              .padding({ top: 7, bottom: 7 })
              .backgroundColor(this.newFrameTheme === cfg.theme ? '#1E293B' : '#0D1326')
              .border({
                width: this.newFrameTheme === cfg.theme ? 1.5 : 1,
                color: this.newFrameTheme === cfg.theme ? '#22D3EE' : '#243056',
                radius: 10
              })
              .borderRadius(10)
              .onClick(() => {
                this.newFrameTheme = cfg.theme;
              })
            }, (cfg: FrameStyleConfig) => cfg.theme)
          }
          .width('100%')
        }
        .width('100%')

        // 确认按钮
        Row({ space: 10 }) {
          Text('取消')
            .layoutWeight(1)
            .height(42)
            .textAlign(TextAlign.Center)
            .fontSize(14)
            .fontColor('#CBD5E1')
            .backgroundColor('#1E293B')
            .borderRadius(12)
            .onClick(() => {
              this.showCreateModal = false;
            })

          Text('立即进入画布 →')
            .layoutWeight(1.4)
            .height(42)
            .textAlign(TextAlign.Center)
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FFFFFF')
            .borderRadius(12)
            .linearGradient({
              angle: 135,
              colors: [['#7C3AED', 0.0], ['#22D3EE', 1.0]]
            })
            .onClick(() => {
              this.handleCreateConfirm();
            })
        }
        .width('100%')
        .margin({ top: 4 })
      }
      .width('88%')
      .constraintSize({ maxWidth: 340 })
      .padding(20)
      .backgroundColor('#131930')
      .borderRadius(20)
      .border({ width: 1.2, color: '#334155' })
    }
    .width('100%')
    .height('100%')
    .zIndex(80)
  }

  @Builder
  buildGridSizeOption(size: number, title: string, desc: string) {
    Column({ space: 2 }) {
      Text(title)
        .fontSize(14)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.newGridSize === size ? '#22D3EE' : '#F8FAFC')
      Text(desc)
        .fontSize(10)
        .fontColor('#94A3B8')
    }
    .layoutWeight(1)
    .padding({ top: 10, bottom: 10 })
    .backgroundColor(this.newGridSize === size ? '#1E293B' : '#0D1326')
    .border({
      width: this.newGridSize === size ? 1.5 : 1,
      color: this.newGridSize === size ? '#22D3EE' : '#243056',
      radius: 12
    })
    .borderRadius(12)
    .onClick(() => {
      this.newGridSize = size;
    })
  }

  @Builder
  buildRenameModal() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('rgba(4, 7, 18, 0.80)')
        .onClick(() => {
          this.showRenameModal = false;
        })

      Column({ space: 14 }) {
        Text('✏️ 重命名作品')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor('#F8FAFC')
          .width('100%')

        TextInput({ placeholder: '输入新作品名称', text: this.renameInput })
          .placeholderColor('#64748B')
          .fontColor('#FFFFFF')
          .fontSize(14)
          .height(42)
          .backgroundColor('#0D1326')
          .border({ width: 1, color: '#334155', radius: 10 })
          .borderRadius(10)
          .padding({ left: 12, right: 12 })
          .onChange((val: string) => {
            this.renameInput = val;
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
              this.showRenameModal = false;
            })

          Text('确认修改')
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
              this.handleRenameConfirm();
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
    .zIndex(85)
  }

  @Builder
  buildDeleteModal() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('rgba(4, 7, 18, 0.80)')
        .onClick(() => {
          this.showDeleteModal = false;
        })

      Column({ space: 14 }) {
        Text('⚠️ 确认删除作品')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor('#F87171')
          .width('100%')

        Text(`确定要永久删除「${this.deleteTargetTitle}」吗？删除后无法恢复。`)
          .fontSize(13)
          .fontColor('#CBD5E1')
          .width('100%')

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
              this.showDeleteModal = false;
            })

          Text('确认删除')
            .layoutWeight(1)
            .height(40)
            .textAlign(TextAlign.Center)
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FFFFFF')
            .backgroundColor('#EF4444')
            .borderRadius(10)
            .onClick(() => {
              this.handleDeleteConfirm();
            })
        }
        .width('100%')
      }
      .width('84%')
      .constraintSize({ maxWidth: 320 })
      .padding(20)
      .backgroundColor('#131930')
      .borderRadius(18)
      .border({ width: 1.2, color: '#7F1D1D' })
    }
    .width('100%')
    .height('100%')
    .zIndex(85)
  }
}