# PixelCraft 像素工坊 · 拍立得创意手账

> 《移动应用开发基础》期末大作业 · 主题二：可视化创意编辑与作品管理系统  
> 基于 **HarmonyOS（ArkTS / ArkUI / ArkData / Ability Kit）** 独立开发的暗黑霓虹风格像素画创作、电子手账排版与作品库管理应用。

![HarmonyOS](https://img.shields.io/badge/HarmonyOS-ArkTS%20%2F%20ArkUI-0A59F7?style=flat-square)
![Storage](https://img.shields.io/badge/Persistence-ArkData%20Preferences-7C3AED?style=flat-square)
![Tests](https://img.shields.io/badge/Unit%20Tests-9%2F9%20Passed-10B981?style=flat-square)
![Mode](https://img.shields.io/badge/Development-独立完成-22D3EE?style=flat-square)

---

## 项目基本信息

| 项目要素 | 内容 |
| :--- | :--- |
| **作品名称** | PixelCraft 像素工坊 · 拍立得创意手账（`harmonyos_pixelcraft`） |
| **课程名称** | 移动应用开发基础（2026—2027 学年第一学期） |
| **指定主题** | 主题二：可视化创意编辑与作品管理系统 |
| **学院 / 专业** | 宿迁学院 信息工程学院 · 物联网工程（华为班） |
| **开发者（学号）** | 李姿瑶（20240313228）｜独立完成（小组成员：无） |
| **指导教师** | 王旗 |
| **GitHub 账号** | `LZY-1209` |
| **仓库地址** | https://github.com/LZY-1209/harmonyos-pixelcraft |
| **相关文档** | [《软件需求说明书》](./docs/软件需求说明书.md) |

---

## 实际运行演示录屏（横屏仿真）

应用完整业务流程已在 DevEco Studio 模拟器环境中录制横屏仿真演示视频，完整覆盖：**作品库浏览与筛选 → 新建像素手账 → 四象限镜像与 BFS 油漆桶绘制 → 撤销/重做操作栈 → 贴纸/文字拖拽排版 → 拍立得成片预览与换框 → 彻底关闭应用重启后数据恢复**。

- **[▶️ 点击查看 / 下载完整横屏仿真演示视频（demo_landscape.mp4）](./docs/media/demo_landscape.mp4)**

> 提示：GitHub 默认不会直接内嵌播放仓库相对路径下的 MP4 文件；如需在本页直接显示播放器，可在 GitHub 网页版编辑本文件时将压缩后的视频（≤ 10 MB）拖入编辑框生成在线播放链接。

---

## 核心功能说明

### 1. 暗黑霓虹作品库管理（`Index.ets`）
- **动态创意仪表盘**：顶部通过 `@State` 状态变量响应式展示 **作品总数**、**精选收藏** 与 **累计像素**。
- **双列实时像素作品墙**：直接复用自定义组件 `PixelCanvasView`（138vp 非交互模式）实时渲染每幅作品的真实像素阵列与叠加贴纸，杜绝静态假图。
- **关键词检索与收藏筛选**：支持按标题或手账寄语模糊实时搜索；支持 **`全部作品` / `★ 我的收藏`** 一键切换并显示当前件数。
- **作品全生命周期管理**：
  - **新建**：支持自定义标题（留空自动生成 `像素手账 #N`）、选择画布网格规格（`8×8` / `12×12` / `16×16`）与 4 套初始相框；
  - **二次编辑**：点击任意缩略图或标题，通过 `router.pushUrl` 携带 `artworkId` 路由进入编辑器；
  - **快捷操作**：支持右上角星标收藏/取消收藏、拍立得快捷预览、重命名、一键复制副本（自动生成“原名 副本”）、二次确认删除。
- **4 幅高颜值内置预设作品**：首次启动时通过字符画解析器自动生成《赛博霓虹猫》《霓虹落日海岸》《星际探索火箭》《红宝石像素心》并持久化落盘。

### 2. 专业可视化像素画与手账编辑器（`EditorPage.ets`）
- **4 大核心绘图工具**：
  - **画笔**：支持单点与连划涂色，自动同步镜像模式；
  - **橡皮擦**：擦除恢复透明棋盘格，支持镜像同步擦除；
  - **油漆桶**：基于非递归 **BFS（广度优先搜索）** 算法一键填充连通同色区域；
  - **吸管取色**：点击画布上已涂色像素自动提取色号并切回画笔。
- **4 模式镜像对称绘制**：支持 **`无镜像` / `左右镜像` / `上下镜像` / `四象限万花筒`** 实时循环切换，开启后画布绘制 `#22D3EE` 青色虚线对称辅助中轴线，并自动对奇数尺寸中心点去重。
- **50 步历史快照栈（撤销 / 重做）**：由 `HistoryManager` 管理双栈快照（`undoStack` / `redoStack`），支持深拷贝防污染、超容量自动淘汰、一笔连划仅压栈一次、撤销后新操作自动清空重做栈；顶栏实时显示可撤销/重做步数角标。
- **画布 HUD 控制**：支持网格线显示开关、`80% ~ 130%` 缩放不裁切（支持滚动查看）以及一键清空画布（可通过撤销恢复）。
- **4 套专业调色盘**：内置 **赛博霓虹、复古掌机、马卡龙手账、胶片莫兰迪**（共 4 套 × 16 色），右侧实时展示当前十六进制色值徽章。
- **贴纸与手账文字图层排版**：内置 16 款 Emoji 贴纸与自定义文字输入；采用相对比例坐标（`xRatio` / `yRatio`，安全范围 `0.06 ~ 0.94`）支持画布直接拖拽定位、`A-` / `A+` 缩放（10~48vp）、`±15°` 旋转、7 色换色与图层删除，所有图层操作均纳入历史栈。

### 3. 拍立得装裱与成片预览（`PolaroidPreviewOverlay.ets`）
- 自动隐藏网格线并以 248vp 尺寸预览成片，支持 **赛博暗夜、经典拍立得、复古奶油、黑金典藏** 4 套相框实时切换对比。
- 自动去重提取作品主色生成 **`COLOR DNA` 色彩基因条**（最多展示 8 色），并同步显示网格规格、收藏状态、手账寄语、像素与贴纸数量统计及更新时间。

### 4. 本地数据持久化与异常容错（`StorageManager.ets`）
- 基于 HarmonyOS `@kit.ArkData` 的 `preferences`（库名 `pixelcraft_studio_db`，键名 `pixelcraft_artworks_v1`）实现 JSON 序列化与 `flush()` 强刷落盘。
- 返回首页时若存在未保存修改会自动触发静默保存；彻底关闭进程重启后，全部作品、像素、贴纸、相框、寄语及收藏状态完整恢复。
- 读取异常或无上下文时自动安全降级为内存默认模板，避免启动崩溃或白屏。

---

## 运行截图展示

### 1. 作品库首页与新建弹窗
| 作品库首页（仪表盘与双列像素墙） | 新建像素手账弹窗（规格与相框选择） |
| :---: | :---: |
| <img src="./docs/media/01_home_gallery.png" width="320" alt="作品库首页" /> | <img src="./docs/media/02_create_modal.png" width="320" alt="新建像素手账弹窗" /> |

### 2. 编辑器核心交互与拍立得成片预览
| 四象限镜像绘制与霓虹调色盘 | 贴纸与手账文字图层拖拽排版 | 拍立得成片预览（含 Color DNA） |
| :---: | :---: | :---: |
| <img src="./docs/media/03_editor_draw_mirror.png" width="260" alt="四象限镜像绘制" /> | <img src="./docs/media/04_editor_sticker.png" width="260" alt="贴纸文字图层排版" /> | <img src="./docs/media/05_polaroid_preview.png" width="260" alt="拍立得成片预览" /> |

### 3. 本地持久化重启恢复验证
| 保存后（关闭应用前） | 彻底关闭进程并重启后（数据完整恢复） |
| :---: | :---: |
| <img src="./docs/media/06_persist_before.png" width="320" alt="关闭应用前作品库" /> | <img src="./docs/media/06_persist_after.png" width="320" alt="重启后数据完整恢复" /> |

---

## 系统架构与工程目录

### 四层解耦架构图

```mermaid
flowchart TB
    subgraph L1["应用入口与系统适配层 (Ability Layer)"]
        A1["EntryAbility.ets (沉浸式暗夜状态栏)"]
        A2["main_pages.json (双页面路由注册)"]
    end
    subgraph L2["页面展示与组件交互层 (Presentation Layer)"]
        P1["Index.ets (作品库首页)"]
        P2["EditorPage.ets (像素与手账编辑器)"]
        C1["PixelCanvasView.ets (Canvas画布/贴纸拖拽)"]
        C2["PolaroidPreviewOverlay.ets (拍立得预览/Color DNA)"]
    end
    subgraph L3["核心业务逻辑与算法层 (Domain & Manager Layer)"]
        M1["HistoryManager (50步双栈撤销/重做)"]
        M2["PixelAlgorithm (BFS填充/四模式镜像)"]
        M3["StorageManager (单例CRUD/检索/Mock打桩)"]
    end
    subgraph L4["数据模型与本地持久化层 (Data & Storage Layer)"]
        D1["PixelModels.ets (强类型接口/枚举/预设)"]
        D2["ArkData Preferences (pixelcraft_studio_db)"]
    end
    A1 --> P1
    A2 --> P1 & P2
    P1 <-->|"router.pushUrl / back"| P2
    P1 --> C1 & C2
    P2 --> C1 & C2
    P2 --> M1 & M2
    P1 & P2 --> M3
    M1 & M2 & M3 --> D1
    M3 --> D2
```

### 工程目录结构

```text
harmonyos_pixelcraft/
├── README.md                                  # 项目说明与展示主页
├── docs/
│   ├── 软件需求说明书.md                       # 课程规范《软件需求说明书》
│   └── media/
│       ├── demo_landscape.mp4                 # 横屏仿真完整操作录屏
│       ├── 01_home_gallery.png                # 作品库首页截图
│       ├── 02_create_modal.png                # 新建作品弹窗截图
│       ├── 03_editor_draw_mirror.png          # 四象限镜像编辑截图
│       ├── 04_editor_sticker.png              # 贴纸与文字拖拽截图
│       ├── 05_polaroid_preview.png            # 拍立得成片预览截图
│       ├── 06_persist_before.png              # 持久化验证（关闭前）
│       ├── 06_persist_after.png               # 持久化验证（重启后）
│       └── 07_unit_test_passed.png            # 单元测试通过截图
├── entry/src/main/
│   ├── ets/
│   │   ├── entryability/EntryAbility.ets      # UIAbility 入口与暗夜系统栏配置
│   │   ├── model/PixelModels.ets              # 数据模型、枚举、预设与深拷贝函数
│   │   ├── manager/
│   │   │   ├── HistoryManager.ets             # 50 步撤销重做栈 + BFS 填充 + 镜像算法
│   │   │   └── StorageManager.ets             # Preferences 持久化单例与 Mock 打桩
│   │   ├── components/
│   │   │   ├── PixelCanvasView.ets            # 高性能 Canvas 交互画布/缩略图组件
│   │   │   └── PolaroidPreviewOverlay.ets     # 拍立得成片预览与 Color DNA 组件
│   │   └── pages/
│   │       ├── Index.ets                      # 暗黑霓虹作品库首页
│   │       └── EditorPage.ets                 # 像素与拍立得手账编辑器
│   └── resources/base/profile/main_pages.json # 页面路由注册表
└── entry/src/test/LocalUnit.test.ets          # Hypium 单元测试（9 组用例）
```

---

## 开发环境

| 工具 / 组件 | 说明 |
| :--- | :--- |
| **操作系统** | Windows |
| **开发工具** | DevEco Studio |
| **开发语言 / 框架** | ArkTS、ArkUI、Ability Kit、ArkData Preferences、`@ohos/hypium` |
| **运行目标** | HarmonyOS Phone 模拟器 |
| **SDK / API 版本** | 以根目录 `build-profile.json5` 中的 `compileSdkVersion` / `compatibleSdkVersion` 为准 |

---

## 本地运行与复现步骤

### 1. 克隆仓库并导入 DevEco Studio
```bash
git clone [https://github.com/LZY-1209/harmonyos-pixelcraft.git](https://github.com/LZY-1209/harmonyos-pixelcraft.git)
```
打开 DevEco Studio，点击 **`打开(Open)`** 选择 `harmonyos_pixelcraft` 根目录，等待工程 Sync 与依赖同步完成。

### 2. 启动模拟器并运行应用
1. 点击顶部菜单 **`工具(T)` → `Device Manager`**，启动一个 HarmonyOS Phone 模拟器。
2. 等待顶部工具栏设备列表识别模拟器后，点击绿色运行按钮 **`▶`**（快捷键 `Shift + F10`）。
3. 应用安装启动后即可体验 4 幅预设像素作品、画布创作、贴纸排版、拍立得预览及持久化恢复。

### 3. 运行单元测试
1. 在左侧项目树打开 `entry/src/test/LocalUnit.test.ets`。
2. 点击 `describe('PixelCraftCoreModuleTest', ...)` 行号旁的绿色运行图标，选择 **`运行 'PixelCraftCoreModuleTest'`**。
3. 控制台将显示 **9/9 测试用例全部通过（Passed）**。

---

## 单元测试覆盖与结果（9/9 Passed）

测试基于 `@ohos/hypium` 实现，通过 `StorageManager.initWithMockData()` 进行内存 Mock 打桩隔离磁盘 I/O，对 3 个核心模块分别覆盖 **正常 / 边界 / 异常** 三类测试：

| 被测模块 | 类别 | 测试用例名称 | 验证要点 |
| :--- | :--- | :--- | :--- |
| `HistoryManager` | 正常 | `history_normal_undo_redo` | 连续压入 2 步快照后撤销回退与重做恢复准确 |
| `HistoryManager` | 边界 | `history_boundary_capacity_and_empty_stack` | 空栈撤销/重做返回 `null`；容量设为 3 压入 5 步后仅保留 2 步可撤销 |
| `HistoryManager` | 异常 | `history_exception_clear_redo_and_deep_copy_isolation` | 篡改返回值不污染内部历史栈；撤销后新分支清空重做栈 |
| `PixelAlgorithm` | 正常 | `algorithm_normal_quad_mirror_and_bfs_fill` | 四象限镜像 1 格影响 4 格；BFS 精确填充其余 12 个连通格 |
| `PixelAlgorithm` | 边界 | `algorithm_boundary_same_color_fill_and_center_dedup` | 3×3 中心点四象限镜像去重仅计 1 格；同色填充短路返回 `changed: false` |
| `PixelAlgorithm` | 异常 | `algorithm_exception_out_of_bounds_and_invalid_array` | 负坐标、越界与非法长度数组安全拦截，不抛出异常 |
| `StorageManager` | 正常 | `storage_normal_crud_and_search` | Mock 空库下完成新建、收藏、检索、重命名、复制、删除全链路 |
| `StorageManager` | 边界 | `storage_boundary_blank_title_and_no_match_search` | 空白标题自动兜底默认名；无匹配搜索返回空数组 |
| `StorageManager` | 异常 | `storage_exception_invalid_params_and_missing_id` | 非法尺寸 `-99` 自动修正为 `16`；不存在 ID 安全返回 `false`/`null` |

<p align="center">
  <img src="./docs/media/07_unit_test_passed.png" width="760" alt="9项单元测试全部通过截图" />
</p>

---

## 调试问题与修复记录

1. **组件目录命名偏差导致 `<ArkTSCheck>` 报错**：初期将 `components` 误建为 `componets`，导致导入失效；重构重命名后编译错误全部消除。
2. **严格 ArkTS 模式下 `@Prop` 复杂对象未初始化**：为 `PolaroidPreviewOverlay` 新增 `createDefaultPreviewArtwork()` 默认工厂函数，并在换框时用 `cloneArtwork()` 替换对象引用以稳定触发刷新。
3. **首页仪表盘异步加载未刷新**：将统计值由普通方法改为 `@State` 变量（`totalArtworksCount` / `favoriteArtworksCount` / `totalPixelsCount`），在 `refreshList()` 中统一重算更新。
4. **全面屏上下安全区白边问题**：在 `EntryAbility.ets` 统一配置暗夜状态栏与浅色图标，并在 `Index.ets` 与 `EditorPage.ets` 根容器补充 `.expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])`。

---

## Git 提交规范

本项目采用 Conventional Commits 规范分阶段提交（`feat` / `fix` / `docs`），完整开发历程与代码变更记录见仓库 **Commits** 页面。