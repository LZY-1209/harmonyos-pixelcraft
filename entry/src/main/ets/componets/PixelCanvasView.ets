/**
 * PixelCraft 像素工坊 - 高性能交互像素画布与贴纸叠加组件
 * 支持：连划绘制、透明棋盘格、网格线开关、镜像对称辅助线、贴纸自由拖拽与多尺寸缩略图复用
 */
import { MirrorMode, StickerItem } from '../model/PixelModels';

@Component
export struct PixelCanvasView {
  @Prop @Watch('onVisualChange') pixels: string[] = [];
  @Prop stickers: StickerItem[] = [];
  @Prop @Watch('onVisualChange') gridSize: number = 16;
  @Prop @Watch('onVisualChange') canvasSize: number = 288;
  @Prop @Watch('onVisualChange') renderVersion: number = 0;
  @Prop @Watch('onVisualChange') showGrid: boolean = true;
  @Prop @Watch('onVisualChange') mirrorMode: MirrorMode = MirrorMode.NONE;
  @Prop interactive: boolean = false;
  @Prop stickerMode: boolean = false;
  @Prop selectedStickerId: string = '';
  @Prop @Watch('onVisualChange') darkCheckerboard: boolean = true;

  onStrokeStart: () => void = () => {};
  onCellInteract: (row: number, col: number, isStart: boolean) => void = () => {};
  onStrokeEnd: () => void = () => {};
  onStickerSelect: (id: string) => void = () => {};
  onStickerMove: (id: string, xRatio: number, yRatio: number) => void = () => {};
  onStickerMoveEnd: () => void = () => {};

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private isCanvasReady: boolean = false;
  private lastRow: number = -1;
  private lastCol: number = -1;
  private isDrawing: boolean = false;
  private activeDragStickerId: string = '';

  onVisualChange(): void {
    if (this.isCanvasReady) {
      this.redraw();
    }
  }

  private redraw(): void {
    const size = this.gridSize > 0 ? this.gridSize : 16;
    const width = this.canvasSize;
    const cell = width / size;

    this.ctx.clearRect(0, 0, width, width);

    // 1. 绘制透明底棋盘格 + 像素颜色
    const lightTile = this.darkCheckerboard ? '#1E243B' : '#F1F5F9';
    const darkTile = this.darkCheckerboard ? '#151A2E' : '#E2E8F0';

    for (let r = 0; r < size; r++) {
      for (let c = 0; c < size; c++) {
        const idx = r * size + c;
        const color = idx < this.pixels.length ? this.pixels[idx] : '';
        const x = c * cell;
        const y = r * cell;

        if (color !== '') {
          this.ctx.fillStyle = color;
          // 轻微扩大 0.4vp 避免浮点缩放产生缝隙
          this.ctx.fillRect(x, y, cell + 0.4, cell + 0.4);
        } else {
          this.ctx.fillStyle = ((r + c) % 2 === 0) ? lightTile : darkTile;
          this.ctx.fillRect(x, y, cell + 0.4, cell + 0.4);
        }
      }
    }

    // 2. 绘制网格辅助线
    if (this.showGrid && this.interactive) {
      this.ctx.strokeStyle = 'rgba(148, 163, 184, 0.22)';
      this.ctx.lineWidth = 0.7;
      this.ctx.setLineDash([]);
      this.ctx.beginPath();
      for (let i = 1; i < size; i++) {
        const pos = i * cell;
        this.ctx.moveTo(pos, 0);
        this.ctx.lineTo(pos, width);
        this.ctx.moveTo(0, pos);
        this.ctx.lineTo(width, pos);
      }
      this.ctx.stroke();
    }

    // 3. 绘制镜像对称发光中轴线
    if (this.interactive && this.mirrorMode !== MirrorMode.NONE) {
      const mid = width / 2;
      this.ctx.strokeStyle = '#22D3EE';
      this.ctx.lineWidth = 1.6;
      this.ctx.setLineDash([5, 4]);
      this.ctx.beginPath();
      if (this.mirrorMode === MirrorMode.HORIZONTAL || this.mirrorMode === MirrorMode.QUAD) {
        this.ctx.moveTo(mid, 0);
        this.ctx.lineTo(mid, width);
      }
      if (this.mirrorMode === MirrorMode.VERTICAL || this.mirrorMode === MirrorMode.QUAD) {
        this.ctx.moveTo(0, mid);
        this.ctx.lineTo(width, mid);
      }
      this.ctx.stroke();
      this.ctx.setLineDash([]);
    }
  }

  private clampRatio(val: number): number {
    if (val < 0.06) {
      return 0.06;
    }
    if (val > 0.94) {
      return 0.94;
    }
    return val;
  }

  private findStickerAt(xRatio: number, yRatio: number): string {
    // 倒序遍历优先命中上层贴纸
    for (let i = this.stickers.length - 1; i >= 0; i--) {
      const s = this.stickers[i];
      const dx = Math.abs(s.xRatio - xRatio);
      const dy = Math.abs(s.yRatio - yRatio);
      const hitRadius = s.isText ? 0.18 : 0.12;
      if (dx <= hitRadius && dy <= hitRadius) {
        return s.id;
      }
    }
    return '';
  }

  private handleCanvasTouch(event: TouchEvent): void {
    if (!this.interactive || event.touches.length === 0) {
      return;
    }

    const touch = event.touches[0];
    const x = touch.x;
    const y = touch.y;

    // 贴纸/文字拖拽编辑模式
    if (this.stickerMode) {
      const xRatio = this.clampRatio(x / this.canvasSize);
      const yRatio = this.clampRatio(y / this.canvasSize);

      if (event.type === TouchType.Down) {
        const hitId = this.findStickerAt(xRatio, yRatio);
        if (hitId !== '') {
          this.activeDragStickerId = hitId;
          this.onStickerSelect(hitId);
        } else if (this.selectedStickerId !== '') {
          this.activeDragStickerId = this.selectedStickerId;
          this.onStickerMove(this.activeDragStickerId, xRatio, yRatio);
        }
      } else if (event.type === TouchType.Move) {
        if (this.activeDragStickerId !== '') {
          this.onStickerMove(this.activeDragStickerId, xRatio, yRatio);
        }
      } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
        if (this.activeDragStickerId !== '') {
          this.onStickerMoveEnd();
          this.activeDragStickerId = '';
        }
      }
      return;
    }

    // 像素画笔/橡皮擦/油漆桶/吸管交互模式
    const size = this.gridSize > 0 ? this.gridSize : 16;
    const cell = this.canvasSize / size;
    const col = Math.floor(x / cell);
    const row = Math.floor(y / cell);

    if (event.type === TouchType.Down) {
      if (row >= 0 && row < size && col >= 0 && col < size) {
        this.isDrawing = true;
        this.lastRow = row;
        this.lastCol = col;
        this.onStrokeStart();
        this.onCellInteract(row, col, true);
      }
    } else if (event.type === TouchType.Move) {
      if (this.isDrawing && row >= 0 && row < size && col >= 0 && col < size) {
        if (row !== this.lastRow || col !== this.lastCol) {
          this.lastRow = row;
          this.lastCol = col;
          this.onCellInteract(row, col, false);
        }
      }
    } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
      if (this.isDrawing) {
        this.isDrawing = false;
        this.lastRow = -1;
        this.lastCol = -1;
        this.onStrokeEnd();
      }
    }
  }

  private getScaledFontSize(baseSize: number): number {
    const scaled = Math.round(baseSize * (this.canvasSize / 288));
    return scaled < 9 ? 9 : scaled;
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Canvas(this.ctx)
        .width(this.canvasSize)
        .height(this.canvasSize)
        .onReady(() => {
          this.isCanvasReady = true;
          this.redraw();
        })
        .onAreaChange(() => {
          if (this.isCanvasReady) {
            this.redraw();
          }
        })

      // 叠加贴纸与手账文字图层
      ForEach(this.stickers, (item: StickerItem) => {
        Text(item.content)
          .fontSize(this.getScaledFontSize(item.fontSize))
          .fontWeight(item.isText ? FontWeight.Bold : FontWeight.Normal)
          .fontColor(item.color)
          .padding({
            left: item.isText ? 6 : 2,
            right: item.isText ? 6 : 2,
            top: item.isText ? 2 : 1,
            bottom: item.isText ? 2 : 1
          })
          .backgroundColor(
            this.stickerMode && this.selectedStickerId === item.id
              ? 'rgba(34, 211, 238, 0.22)'
              : (item.isText ? 'rgba(15, 23, 42, 0.45)' : Color.Transparent)
          )
          .border({
            width: this.stickerMode && this.selectedStickerId === item.id ? 1.5 : 0,
            color: '#22D3EE',
            radius: 6
          })
          .borderRadius(6)
          .rotate({ angle: item.rotation })
          .position({
            x: item.xRatio * this.canvasSize,
            y: item.yRatio * this.canvasSize
          })
          .markAnchor({ x: '50%', y: '50%' })
          .hitTestBehavior(HitTestMode.None)
      }, (item: StickerItem) => `${item.id}_${item.xRatio}_${item.yRatio}_${item.fontSize}_${item.rotation}_${item.color}_${this.selectedStickerId}`)
    }
    .width(this.canvasSize)
    .height(this.canvasSize)
    .clip(true)
    .borderRadius(this.interactive ? 14 : 10)
    .onTouch((event: TouchEvent) => {
      this.handleCanvasTouch(event);
    })
  }
}