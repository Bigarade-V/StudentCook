import { preferences } from '@kit.ArkData'
import { BusinessError } from '@kit.BasicServicesKit'
import { common } from '@kit.AbilityKit'
import { hilog } from '@kit.PerformanceAnalysisKit'

const PREF_NAME: string = 'privacy_consent_store'
const KEY_AGREED: string = 'privacyAgreed'
const APP_STORAGE_AGREED: string = 'privacyAgreed'
const LOG_DOMAIN: number = 0x0000
const LOG_TAG: string = 'PrivacyConsentStore'

/**
 * 隐私政策同意状态持久化 (preferences), 通过 AppStorage('privacyAgreed') 向 UI 广播
 */
export class PrivacyConsentStore {
  private static instance: PrivacyConsentStore | null = null
  private pref: preferences.Preferences | null = null
  private abilityContext: common.UIAbilityContext | null = null
  private agreed: boolean = false

  private constructor() {
    AppStorage.setOrCreate(APP_STORAGE_AGREED, false)
  }

  /**
   * 应用启动时调用 (EntryAbility.onCreate)
   */
  static init(context: common.UIAbilityContext): void {
    if (PrivacyConsentStore.instance === null) {
      PrivacyConsentStore.instance = new PrivacyConsentStore()
      PrivacyConsentStore.instance.load(context)
    }
  }

  /**
   * 页面侧获取已初始化的实例; 若尚未 init 返回 null (正常流程不会发生)
   */
  static peek(): PrivacyConsentStore | null {
    return PrivacyConsentStore.instance
  }

  private load(context: common.UIAbilityContext): void {
    this.abilityContext = context
    try {
      const p: preferences.Preferences = preferences.getPreferencesSync(context, { name: PREF_NAME })
      this.pref = p
      const raw: preferences.ValueType = p.getSync(KEY_AGREED, false)
      if (typeof raw === 'boolean') {
        this.agreed = raw
      }
      AppStorage.setOrCreate(APP_STORAGE_AGREED, this.agreed)
    } catch (error) {
      const err = error as BusinessError
      hilog.error(LOG_DOMAIN, LOG_TAG, 'load privacy consent failed: %{public}s', err.message)
    }
  }

  hasAgreed(): boolean {
    return this.agreed
  }

  agree(): void {
    this.agreed = true
    AppStorage.setOrCreate(APP_STORAGE_AGREED, true)
    const p: preferences.Preferences | null = this.pref
    if (p === null) {
      return
    }
    try {
      p.putSync(KEY_AGREED, true)
      p.flushSync()
    } catch (error) {
      const err = error as BusinessError
      hilog.error(LOG_DOMAIN, LOG_TAG, 'persist privacy consent failed: %{public}s', err.message)
    }
  }

  exitApp(): void {
    const ctx: common.UIAbilityContext | null = this.abilityContext
    if (ctx === null) {
      return
    }
    try {
      ctx.terminateSelf()
    } catch (error) {
      const err = error as BusinessError
      hilog.error(LOG_DOMAIN, LOG_TAG, 'terminate self failed: %{public}s', err.message)
    }
  }
}
