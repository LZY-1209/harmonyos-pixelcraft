import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';

const DOMAIN = 0x0000;

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, 'PixelCraft', '%{public}s', 'EntryAbility onCreate');
  }

  onDestroy(): void {
    hilog.info(DOMAIN, 'PixelCraft', '%{public}s', 'EntryAbility onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(DOMAIN, 'PixelCraft', '%{public}s', 'EntryAbility onWindowStageCreate');

    // 配置暗黑工坊沉浸式窗口背景与浅色状态栏图标，消除顶部白边
    windowStage.getMainWindow().then((mainWindow: window.Window) => {
      try {
        mainWindow.setWindowBackgroundColor('#080B18');
        mainWindow.setWindowSystemBarProperties({
          statusBarColor: '#080B18',
          statusBarContentColor: '#FFFFFF',
          navigationBarColor: '#090D1D',
          navigationBarContentColor: '#FFFFFF'
        }).catch(() => {});
      } catch (err) {
        // 兼容不同设备或预览环境
      }
    }).catch(() => {});

    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, 'PixelCraft', 'Failed to load content. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, 'PixelCraft', 'Succeeded in loading PixelCraft Index page.');
    });
  }

  onWindowStageDestroy(): void {
    hilog.info(DOMAIN, 'PixelCraft', '%{public}s', 'EntryAbility onWindowStageDestroy');
  }

  onForeground(): void {
    hilog.info(DOMAIN, 'PixelCraft', '%{public}s', 'EntryAbility onForeground');
  }

  onBackground(): void {
    hilog.info(DOMAIN, 'PixelCraft', '%{public}s', 'EntryAbility onBackground');
  }
}