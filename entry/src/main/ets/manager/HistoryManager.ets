/**
 * PixelCraft 像素工坊 - 操作历史栈（撤销/重做）与核心像素算法引擎
 */
import {
  CanvasSnapshot,
  MirrorMode,
  PixelOpResult,
  PixelPoint,
  StickerItem,
  clonePixels,
  cloneStickers
} from '../model/PixelModels';

export class HistoryManager {
  private undoStack: CanvasSnapshot[] = [];
  private redoStack: CanvasSnapshot[] = [];
  private maxCapacity: number = 50;

  constructor(maxCapacity: number = 50) {
    this.maxCapacity = maxCapacity > 1 ? maxCapacity : 50;
  }

  /**
   * 初始化历史栈（加载作品或新建画布时调用）
   */
  public init(pixels: string[], stickers: StickerItem[], description: string = '初始状态'): void {
    this.undoStack = [{
      pixels: clonePixels(pixels),
      stickers: cloneStickers(stickers),
      description: description,
      timestamp: Date.now()
    }];
    this.redoStack = [];
  }

  /**
   * 压入新的操作快照，并清空重做栈
   */
  public pushSnapshot(pixels: string[], stickers: StickerItem[], description: string): void {
    const snap: CanvasSnapshot = {
      pixels: clonePixels(pixels),
      stickers: cloneStickers(stickers),
      description: description,
      timestamp: Date.now()
    };
    this.undoStack.push(snap);
    if (this.undoStack.length > this.maxCapacity) {
      this.undoStack.shift();
    }
    this.redoStack = [];
  }

  public canUndo(): boolean {
    return this.undoStack.length > 1;
  }

  public canRedo(): boolean {
    return this.redoStack.length > 0;
  }

  public getUndoStepsCount(): number {
    return this.undoStack.length > 0 ? this.undoStack.length - 1 : 0;
  }

  public getRedoStepsCount(): number {
    return this.redoStack.length;
  }

  public getCurrentDescription(): string {
    if (this.undoStack.length === 0) {
      return '无记录';
    }
    return this.undoStack[this.undoStack.length - 1].description;
  }

  /**
   * 执行撤销，返回上一个历史快照的深拷贝
   */
  public undo(): CanvasSnapshot | null {
    if (!this.canUndo()) {
      return null;
    }
    const popped = this.undoStack.pop();
    if (popped !== undefined) {
      this.redoStack.push(popped);
    }
    const current = this.undoStack[this.undoStack.length - 1];
    return {
      pixels: clonePixels(current.pixels),
      stickers: cloneStickers(current.stickers),
      description: current.description,
      timestamp: current.timestamp
    };
  }

  /**
   * 执行重做，返回恢复后的快照深拷贝
   */
  public redo(): CanvasSnapshot | null {
    if (!this.canRedo()) {
      return null;
    }
    const restored = this.redoStack.pop();
    if (restored === undefined) {
      return null;
    }
    this.undoStack.push(restored);
    return {
      pixels: clonePixels(restored.pixels),
      stickers: cloneStickers(restored.stickers),
      description: restored.description,
      timestamp: restored.timestamp
    };
  }

  public clear(): void {
    this.undoStack = [];
    this.redoStack = [];
  }
}

export class PixelAlgorithm {
  /**
   * 根据镜像模式计算所有受影响的坐标点（自动去重并校验边界）
   */
  public static getMirrorPoints(
    row: number,
    col: number,
    gridSize: number,
    mode: MirrorMode
  ): PixelPoint[] {
    if (gridSize <= 0 || row < 0 || row >= gridSize || col < 0 || col >= gridSize) {
      return [];
    }

    const points: PixelPoint[] = [{ row: row, col: col }];
    const mirrorCol = gridSize - 1 - col;
    const mirrorRow = gridSize - 1 - row;

    const addUnique = (r: number, c: number): void => {
      for (let i = 0; i < points.length; i++) {
        if (points[i].row === r && points[i].col === c) {
          return;
        }
      }
      points.push({ row: r, col: c });
    };

    if (mode === MirrorMode.HORIZONTAL) {
      addUnique(row, mirrorCol);
    } else if (mode === MirrorMode.VERTICAL) {
      addUnique(mirrorRow, col);
    } else if (mode === MirrorMode.QUAD) {
      addUnique(row, mirrorCol);
      addUnique(mirrorRow, col);
      addUnique(mirrorRow, mirrorCol);
    }

    return points;
  }

  /**
   * 画笔 / 橡皮擦绘制操作（color 为 '' 时即橡皮擦）
   */
  public static applyBrush(
    pixels: string[],
    gridSize: number,
    row: number,
    col: number,
    color: string,
    mirrorMode: MirrorMode
  ): PixelOpResult {
    if (gridSize <= 0 || pixels.length !== gridSize * gridSize) {
      return { changed: false, nextPixels: clonePixels(pixels), affectedCount: 0 };
    }
    const targets = PixelAlgorithm.getMirrorPoints(row, col, gridSize, mirrorMode);
    if (targets.length === 0) {
      return { changed: false, nextPixels: clonePixels(pixels), affectedCount: 0 };
    }

    const next = clonePixels(pixels);
    let affected = 0;
    for (let i = 0; i < targets.length; i++) {
      const idx = targets[i].row * gridSize + targets[i].col;
      if (next[idx] !== color) {
        next[idx] = color;
        affected++;
      }
    }

    return {
      changed: affected > 0,
      nextPixels: next,
      affectedCount: affected
    };
  }

  /**
   * 广度优先搜索（BFS）油漆桶连通区域填充算法
   */
  public static floodFill(
    pixels: string[],
    gridSize: number,
    startRow: number,
    startCol: number,
    fillColor: string
  ): PixelOpResult {
    if (
      gridSize <= 0 ||
        pixels.length !== gridSize * gridSize ||
        startRow < 0 ||
        startRow >= gridSize ||
        startCol < 0 ||
        startCol >= gridSize
    ) {
      return { changed: false, nextPixels: clonePixels(pixels), affectedCount: 0 };
    }

    const startIdx = startRow * gridSize + startCol;
    const targetColor = pixels[startIdx];
    if (targetColor === fillColor) {
      return { changed: false, nextPixels: clonePixels(pixels), affectedCount: 0 };
    }

    const next = clonePixels(pixels);
    const visited: boolean[] = [];
    for (let i = 0; i < gridSize * gridSize; i++) {
      visited.push(false);
    }

    const queue: PixelPoint[] = [{ row: startRow, col: startCol }];
    visited[startIdx] = true;
    let affected = 0;

    const dRow: number[] = [-1, 1, 0, 0];
    const dCol: number[] = [0, 0, -1, 1];

    while (queue.length > 0) {
      const curr = queue.shift();
      if (curr === undefined) {
        break;
      }
      const idx = curr.row * gridSize + curr.col;
      next[idx] = fillColor;
      affected++;

      for (let dir = 0; dir < 4; dir++) {
        const nr = curr.row + dRow[dir];
        const nc = curr.col + dCol[dir];
        if (nr >= 0 && nr < gridSize && nc >= 0 && nc < gridSize) {
          const nIdx = nr * gridSize + nc;
          if (!visited[nIdx] && next[nIdx] === targetColor) {
            visited[nIdx] = true;
            queue.push({ row: nr, col: nc });
          }
        }
      }
    }

    return {
      changed: affected > 0,
      nextPixels: next,
      affectedCount: affected
    };
  }

  /**
   * 统计已绘制的非透明像素数量
   */
  public static countPaintedPixels(pixels: string[]): number {
    let count = 0;
    for (let i = 0; i < pixels.length; i++) {
      if (pixels[i] !== '') {
        count++;
      }
    }
    return count;
  }

  /**
   * 提取画布中实际使用到的颜色集合（去重）
   */
  public static extractUsedColors(pixels: string[]): string[] {
    const colors: string[] = [];
    for (let i = 0; i < pixels.length; i++) {
      const c = pixels[i];
      if (c !== '' && colors.indexOf(c) === -1) {
        colors.push(c);
      }
    }
    return colors;
  }
}