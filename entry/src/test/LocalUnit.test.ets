/**
 * PixelCraft 像素工坊 - 核心模块单元测试（Mock 打桩 + 正常 / 边界 / 异常三类用例）
 */
import { describe, it, expect } from '@ohos/hypium';
import {
  FrameTheme,
  MirrorMode,
  createEmptyPixels
} from '../main/ets/model/PixelModels';
import { HistoryManager, PixelAlgorithm } from '../main/ets/manager/HistoryManager';
import { StorageManager } from '../main/ets/manager/StorageManager';

export default function localUnitTest() {
  describe('PixelCraftCoreModuleTest', () => {

    // =========================================================================
    // 模块一：HistoryManager（历史快照栈撤销与重做模块）
    // =========================================================================

    it('history_normal_undo_redo', 0, () => {
      // [正常用例] 连续绘制后执行撤销与重做，验证状态准确回溯与恢复
      const history = new HistoryManager(10);
      const initPixels = createEmptyPixels(4);
      history.init(initPixels, [], '初始画布');

      const step1 = createEmptyPixels(4);
      step1[0] = '#22D3EE';
      history.pushSnapshot(step1, [], '绘制点(0,0)');

      const step2 = createEmptyPixels(4);
      step2[0] = '#22D3EE';
      step2[1] = '#7C3AED';
      history.pushSnapshot(step2, [], '绘制点(0,1)');

      expect(history.canUndo()).assertTrue();
      expect(history.getUndoStepsCount()).assertEqual(2);

      const afterUndo = history.undo();
      expect(afterUndo !== null).assertTrue();
      expect(afterUndo!.pixels[0]).assertEqual('#22D3EE');
      expect(afterUndo!.pixels[1]).assertEqual('');
      expect(history.canRedo()).assertTrue();

      const afterRedo = history.redo();
      expect(afterRedo !== null).assertTrue();
      expect(afterRedo!.pixels[1]).assertEqual('#7C3AED');
    });

    it('history_boundary_capacity_and_empty_stack', 0, () => {
      // [边界用例] 初始状态撤销/无重做栈重做返回 null；超出最大容量自动淘汰最早快照
      const history = new HistoryManager(3);
      history.init(createEmptyPixels(4), [], '初始');

      expect(history.canUndo()).assertFalse();
      expect(history.undo()).assertNull();
      expect(history.redo()).assertNull();

      for (let i = 1; i <= 5; i++) {
        const p = createEmptyPixels(4);
        p[0] = `#00000${i}`;
        history.pushSnapshot(p, [], `步骤${i}`);
      }
      // 最大容量 3，可撤销步数为 2
      expect(history.getUndoStepsCount()).assertEqual(2);
    });

    it('history_exception_clear_redo_and_deep_copy_isolation', 0, () => {
      // [异常/防护用例] 撤销后新操作必须清空重做栈；外部篡改返回值不污染内部历史栈
      const history = new HistoryManager(10);
      const p0 = createEmptyPixels(4);
      history.init(p0, [], '初始');

      const p1 = createEmptyPixels(4);
      p1[0] = '#FF0000';
      history.pushSnapshot(p1, [], '涂红');

      const undone = history.undo();
      expect(history.canRedo()).assertTrue();

      // 故意篡改返回数组，测试深拷贝隔离
      undone!.pixels[0] = '#HACKED';
      const redoSnap = history.redo();
      expect(redoSnap!.pixels[0]).assertEqual('#FF0000');

      // 再次撤销并压入新操作，旧重做分支必须被清空
      history.undo();
      const p2 = createEmptyPixels(4);
      p2[2] = '#00FF00';
      history.pushSnapshot(p2, [], '新分支涂绿');
      expect(history.canRedo()).assertFalse();
    });

    // =========================================================================
    // 模块二：PixelAlgorithm（镜像绘制与 BFS 油漆桶填充算法模块）
    // =========================================================================

    it('algorithm_normal_quad_mirror_and_bfs_fill', 0, () => {
      // [正常用例] 四象限镜像绘制 1 格同步影响 4 格；BFS 油漆桶正确填充闭合连通区域
      const empty = createEmptyPixels(4);
      const brushRes = PixelAlgorithm.applyBrush(empty, 4, 0, 0, '#22D3EE', MirrorMode.QUAD);
      expect(brushRes.changed).assertTrue();
      expect(brushRes.affectedCount).assertEqual(4);
      expect(brushRes.nextPixels[0]).assertEqual('#22D3EE');
      expect(brushRes.nextPixels[3]).assertEqual('#22D3EE');
      expect(brushRes.nextPixels[12]).assertEqual('#22D3EE');
      expect(brushRes.nextPixels[15]).assertEqual('#22D3EE');

      // 对剩余 12 个相连透明格执行油漆桶填充
      const fillRes = PixelAlgorithm.floodFill(brushRes.nextPixels, 4, 1, 1, '#7C3AED');
      expect(fillRes.changed).assertTrue();
      expect(fillRes.affectedCount).assertEqual(12);
      expect(PixelAlgorithm.countPaintedPixels(fillRes.nextPixels)).assertEqual(16);
    });

    it('algorithm_boundary_same_color_fill_and_center_dedup', 0, () => {
      // [边界用例] 填充同色区域不触发变更；奇数尺寸中心点镜像自动去重仅计数 1 格
      const grid3 = createEmptyPixels(3);
      const centerRes = PixelAlgorithm.applyBrush(grid3, 3, 1, 1, '#FACC15', MirrorMode.QUAD);
      expect(centerRes.changed).assertTrue();
      expect(centerRes.affectedCount).assertEqual(1);

      const sameFill = PixelAlgorithm.floodFill(centerRes.nextPixels, 3, 1, 1, '#FACC15');
      expect(sameFill.changed).assertFalse();
      expect(sameFill.affectedCount).assertEqual(0);
    });

    it('algorithm_exception_out_of_bounds_and_invalid_array', 0, () => {
      // [异常用例] 传入负数/越界坐标或长度不匹配的像素数组时安全拦截，不抛出异常
      const valid = createEmptyPixels(8);
      const outBrush = PixelAlgorithm.applyBrush(valid, 8, -1, 10, '#FFFFFF', MirrorMode.NONE);
      expect(outBrush.changed).assertFalse();
      expect(outBrush.affectedCount).assertEqual(0);

      const outFill = PixelAlgorithm.floodFill(valid, 8, 99, 99, '#FFFFFF');
      expect(outFill.changed).assertFalse();

      const badArrayFill = PixelAlgorithm.floodFill(['#000'], 8, 0, 0, '#FFFFFF');
      expect(badArrayFill.changed).assertFalse();
    });

    // =========================================================================
    // 模块三：StorageManager（Mock 打桩与作品库 CRUD 管理模块）
    // =========================================================================

    it('storage_normal_crud_and_search', 0, async (done: Function) => {
      // [正常用例] 通过 Mock 打桩验证新建、收藏、重命名、复制、检索、删除完整业务流
      const storage = StorageManager.getInstance();
      storage.initWithMockData([]);

      const created = await storage.createNewArtwork('测试像素画', 12, FrameTheme.CYBER_NEON);
      expect(storage.getAllArtworks().length).assertEqual(1);
      expect(created.gridSize).assertEqual(12);

      const favState = await storage.toggleFavorite(created.id);
      expect(favState).assertTrue();
      expect(storage.searchArtworks('测试', true).length).assertEqual(1);

      const renamed = await storage.renameArtwork(created.id, '霓虹新名字');
      expect(renamed).assertTrue();
      expect(storage.getArtworkById(created.id)!.title).assertEqual('霓虹新名字');

      const copied = await storage.duplicateArtwork(created.id);
      expect(copied !== null).assertTrue();
      expect(storage.getAllArtworks().length).assertEqual(2);

      const deleted = await storage.deleteArtwork(created.id);
      expect(deleted).assertTrue();
      expect(storage.getAllArtworks().length).assertEqual(1);
      done();
    });

    it('storage_boundary_blank_title_and_no_match_search', 0, async (done: Function) => {
      // [边界用例] 空白标题新建自动兜底默认名称；无匹配关键字搜索返回空列表
      const storage = StorageManager.getInstance();
      storage.initWithMockData([]);

      const art = await storage.createNewArtwork('   ', 8, FrameTheme.CLASSIC_WHITE);
      expect(art.title).assertEqual('未命名像素作品');
      expect(storage.searchArtworks('完全不存在的关键词', false).length).assertEqual(0);
      done();
    });

    it('storage_exception_invalid_params_and_missing_id', 0, async (done: Function) => {
      // [异常用例] 非法画布尺寸自动修正为 16；空名重命名及操作不存在 ID 均安全返回 false/null
      const storage = StorageManager.getInstance();
      storage.initWithMockData([]);

      const art = await storage.createNewArtwork('异常规格测试', -99, FrameTheme.RETRO_CREAM);
      expect(art.gridSize).assertEqual(16);
      expect(art.pixels.length).assertEqual(256);

      const badRename = await storage.renameArtwork(art.id, '   ');
      expect(badRename).assertFalse();

      const badDelete = await storage.deleteArtwork('non_existent_id');
      expect(badDelete).assertFalse();

      const badDuplicate = await storage.duplicateArtwork('non_existent_id');
      expect(badDuplicate).assertNull();
      done();
    });
  });
}