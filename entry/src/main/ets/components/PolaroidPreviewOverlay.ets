/**
 * PixelCraft 像素工坊 - 炫酷拍立得手账成片预览弹窗
 * 支持 4 套相框风格实时切换、作品色彩基因自动提取、像素统计与手账寄语展示
 */
import {
  FRAME_STYLES,
  FrameStyleConfig,
  FrameTheme,
  PixelArtwork,
  createEmptyPixels,
  formatTimestamp,
  getFrameStyleConfig
} from '../model/PixelModels';
import { PixelAlgorithm } from '../manager/HistoryManager';
import { PixelCanvasView } from './PixelCanvasView';

function createDefaultPreviewArtwork(): PixelArtwork {
  const now = Date.now();
  return {
    id: 'default_preview',
    title: '未命名作品',
    gridSize: 16,
    pixels: createEmptyPixels(16),
    stickers: [],
    frameTheme: FrameTheme.CYBER_NEON,
    caption: 'PixelCraft Studio',
    isFavorite: false,
    createdAt: now,
    updatedAt: now
  };
}

@Component
export struct PolaroidPreviewOverlay {
  @Prop artwork: PixelArtwork = createDefaultPreviewArtwork();
  @Prop renderVersion: number = 0;

  onClose: () => void = () => {};
  onSelectTheme: (theme: FrameTheme) => void = () => {};
  onExportCard: () => void = () => {};

  private getUsedColorsTop8(): string[] {
    const all = PixelAlgorithm.extractUsedColors(this.artwork.pixels);
    const top: string[] = [];
    const limit = all.length > 8 ? 8 : all.length;
    for (let i = 0; i < limit; i++) {
      top.push(all[i]);
    }
    return top;
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      // 半透明暗夜遮罩层
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('rgba(5, 8, 22, 0.86)')
        .onClick(() => {
          this.onClose();
        })

      // 预览主内容区
      Scroll() {
        Column({ space: 16 }) {
          // 顶栏标题与关闭按钮
          Row() {
            Row({ space: 8 }) {
              Text('📸')
                .fontSize(18)
              Text('拍立得手账预览')
                .fontSize(18)
                .fontWeight(FontWeight.Bold)
                .fontColor('#F8FAFC')
            }

            Blank()

            Text('✕')
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor('#CBD5E1')
              .width(34)
              .height(34)
              .textAlign(TextAlign.Center)
              .backgroundColor('#1E293B')
              .borderRadius(17)
              .onClick(() => {
                this.onClose();
              })
          }
          .width('100%')

          // 核心拍立得手账卡片
          this.buildPolaroidCard(getFrameStyleConfig(this.artwork.frameTheme))

          // 4 套相框风格实时切换栏
          Column({ space: 8 }) {
            Text('切换拍立得相框主题')
              .fontSize(12)
              .fontColor('#94A3B8')
              .width('100%')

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
                    .fontSize(11)
                    .fontColor(this.artwork.frameTheme === cfg.theme ? '#22D3EE' : '#CBD5E1')
                    .fontWeight(this.artwork.frameTheme === cfg.theme ? FontWeight.Bold : FontWeight.Normal)
                }
                .layoutWeight(1)
                .padding({ top: 8, bottom: 8, left: 4, right: 4 })
                .backgroundColor(this.artwork.frameTheme === cfg.theme ? '#1E293B' : '#0F172A')
                .border({
                  width: this.artwork.frameTheme === cfg.theme ? 1.5 : 1,
                  color: this.artwork.frameTheme === cfg.theme ? '#22D3EE' : '#334155',
                  radius: 12
                })
                .borderRadius(12)
                .onClick(() => {
                  this.onSelectTheme(cfg.theme);
                })
              }, (cfg: FrameStyleConfig) => cfg.theme)
            }
            .width('100%')
          }
          .width('100%')

          // 底部操作按钮组
          Row({ space: 12 }) {
            Button('返回继续创作')
              .layoutWeight(1)
              .height(44)
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor('#E2E8F0')
              .backgroundColor('#1E293B')
              .border({ width: 1, color: '#334155', radius: 12 })
              .borderRadius(12)
              .onClick(() => {
                this.onClose();
              })

            Button('✨ 保存手账成片')
              .layoutWeight(1.2)
              .height(44)
              .fontSize(14)
              .fontWeight(FontWeight.Bold)
              .fontColor('#FFFFFF')
              .borderRadius(12)
              .linearGradient({
                angle: 135,
                colors: [['#7C3AED', 0.0], ['#22D3EE', 1.0]]
              })
              .onClick(() => {
                this.onExportCard();
              })
          }
          .width('100%')
        }
        .width('90%')
        .constraintSize({ maxWidth: 360 })
        .padding({ top: 18, bottom: 24 })
      }
      .scrollBar(BarState.Off)
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
    .zIndex(99)
  }

  @Builder
  buildPolaroidCard(style: FrameStyleConfig) {
    Column({ space: 12 }) {
      // 卡片顶部元信息条
      Row() {
        Text('PIXELCRAFT STUDIO')
          .fontSize(10)
          .fontWeight(FontWeight.Bold)
          .letterSpacing(1.5)
          .fontColor(style.subTextColor)

        Blank()

        Text(`${this.artwork.gridSize}×${this.artwork.gridSize} PX`)
          .fontSize(10)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
          .padding({ left: 8, right: 8, top: 3, bottom: 3 })
          .backgroundColor(style.badgeColor)
          .borderRadius(10)
      }
      .width('100%')

      // 内嵌高清像素画框
      Stack({ alignContent: Alignment.Center }) {
        PixelCanvasView({
          pixels: this.artwork.pixels,
          stickers: this.artwork.stickers,
          gridSize: this.artwork.gridSize,
          canvasSize: 248,
          renderVersion: this.renderVersion,
          showGrid: false,
          interactive: false,
          darkCheckerboard: this.artwork.frameTheme === FrameTheme.CYBER_NEON ||
            this.artwork.frameTheme === FrameTheme.MIDNIGHT_GOLD
        })
      }
      .padding(6)
      .backgroundColor(
        this.artwork.frameTheme === FrameTheme.CLASSIC_WHITE ||
          this.artwork.frameTheme === FrameTheme.RETRO_CREAM
          ? '#E2E8F0'
          : '#090C18'
      )
      .borderRadius(14)
      .border({ width: 1, color: style.borderColor })

      // 作品色彩基因条 (Color DNA)
      Row({ space: 6 }) {
        Text('COLOR DNA')
          .fontSize(9)
          .fontWeight(FontWeight.Bold)
          .fontColor(style.subTextColor)
          .margin({ right: 4 })

        if (this.getUsedColorsTop8().length === 0) {
          Text('空白画布')
            .fontSize(10)
            .fontColor(style.subTextColor)
        } else {
          ForEach(this.getUsedColorsTop8(), (hex: string) => {
            Row()
              .width(14)
              .height(14)
              .borderRadius(7)
              .backgroundColor(hex)
              .border({ width: 1, color: style.borderColor })
          }, (hex: string) => hex)
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      // 手账标题与寄语区
      Column({ space: 4 }) {
        Row() {
          Text(this.artwork.title)
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor(style.textColor)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)

          Text(this.artwork.isFavorite ? '★ 已收藏' : '☆ 作品')
            .fontSize(11)
            .fontColor(this.artwork.isFavorite ? '#FACC15' : style.subTextColor)
        }
        .width('100%')

        Text(this.artwork.caption.length > 0 ? this.artwork.caption : '记录此刻的像素灵感')
          .fontSize(12)
          .fontColor(style.subTextColor)
          .width('100%')
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .width('100%')

      // 底部胶片编号与像素统计
      Row() {
        Text(`像素 ${PixelAlgorithm.countPaintedPixels(this.artwork.pixels)} · 贴纸 ${this.artwork.stickers.length}`)
          .fontSize(10)
          .fontColor(style.subTextColor)

        Blank()

        Text(formatTimestamp(this.artwork.updatedAt))
          .fontSize(10)
          .fontColor(style.subTextColor)
      }
      .width('100%')
      .padding({ top: 6 })
      .border({ width: { top: 0.8 }, color: style.borderColor })
    }
    .width('100%')
    .padding(16)
    .backgroundColor(style.cardBg)
    .borderRadius(20)
    .border({ width: 1.5, color: style.borderColor })
    .shadow({
      radius: 26,
      color: style.borderColor,
      offsetX: 0,
      offsetY: 6
    })
  }
}