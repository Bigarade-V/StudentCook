import { preferences } from '@kit.ArkData'
import { BusinessError } from '@kit.BasicServicesKit'
import { Context } from '@kit.AbilityKit'
import { hilog } from '@kit.PerformanceAnalysisKit'

const PREF_NAME: string = 'cooking_session_store'
const KEY_SESSION: string = 'activeSession'
const APP_STORAGE_COOKING: string = 'cookingRecipeId'
const LOG_DOMAIN: number = 0x0000
const LOG_TAG: string = 'CookingSessionStore'

/**
 * 进行中的烹饪会话: 菜谱 + 当前步骤 + 步骤计时 + 总计时 + 暂停标记
 */
export class CookingSession {
  readonly recipeId: string
  readonly stepIndex: number
  readonly stepElapsed: number
  readonly totalElapsed: number
  readonly paused: boolean
  readonly base: number
  readonly people: number

  constructor(recipeId: string, stepIndex: number, stepElapsed: number,
    totalElapsed: number, paused: boolean, base: number = 0, people: number = 0) {
    this.recipeId = recipeId
    this.stepIndex = stepIndex
    this.stepElapsed = stepElapsed
    this.totalElapsed = totalElapsed
    this.paused = paused
    this.base = base
    this.people = people
  }
}

/**
 * 烹饪会话本地持久化 (preferences),
 * 通过 AppStorage('cookingRecipeId') 向 UI 广播"有进行中的烹饪"
 */
export class CookingSessionStore {
  private static instance: CookingSessionStore | null = null
  private pref: preferences.Preferences | null = null
  private session: CookingSession | null = null

  private constructor() {
    AppStorage.setOrCreate(APP_STORAGE_COOKING, '')
  }

  /**
   * 应用启动时调用 (EntryAbility.onCreate), 传入 Context 完成同步加载
   */
  static init(context: Context): void {
    if (CookingSessionStore.instance === null) {
      CookingSessionStore.instance = new CookingSessionStore()
      CookingSessionStore.instance.load(context)
    }
  }

  /**
   * 页面侧获取已初始化的实例; 若尚未 init 返回 null (正常流程不会发生)
   */
  static peek(): CookingSessionStore | null {
    return CookingSessionStore.instance
  }

  private load(context: Context): void {
    try {
      const p: preferences.Preferences = preferences.getPreferencesSync(context, { name: PREF_NAME })
      this.pref = p
      const raw: preferences.ValueType = p.getSync(KEY_SESSION, '')
      this.session = CookingSessionStore.parse(raw)
      this.syncToAppStorage()
    } catch (error) {
      const err = error as BusinessError
      hilog.error(LOG_DOMAIN, LOG_TAG, 'load cooking session failed: %{public}s', err.message)
    }
  }

  private static parse(raw: preferences.ValueType): CookingSession | null {
    if (typeof raw !== 'string' || raw === '') {
      return null
    }
    const parts: string[] = raw.split('|')
    if (parts.length !== 5 && parts.length !== 7) {
      return null
    }
    const stepIndex: number = Number(parts[1])
    const stepElapsed: number = Number(parts[2])
    const totalElapsed: number = Number(parts[3])
    if (parts[0] === '' || Number.isNaN(stepIndex) || Number.isNaN(stepElapsed)
      || Number.isNaN(totalElapsed) || stepIndex < 0 || stepElapsed < 0 || totalElapsed < 0) {
      return null
    }
    const base: number = Number(parts[5] ?? 0)
    const people: number = Number(parts[6] ?? 0)
    const valid: boolean = Number.isInteger(base) && Number.isInteger(people) &&
      base > 0 && base <= 12 && people > 0 && people <= 12
    return new CookingSession(parts[0], stepIndex, stepElapsed, totalElapsed, parts[4] === '1',
      valid ? base : 0, valid ? people : 0)
  }

  private static encode(session: CookingSession | null): string {
    if (session === null) {
      return ''
    }
    const pausedFlag: string = session.paused ? '1' : '0'
    return `${session.recipeId}|${session.stepIndex}|${session.stepElapsed}|${session.totalElapsed}|${pausedFlag}|${session.base}|${session.people}`
  }

  getActive(): CookingSession | null {
    return this.session
  }

  update(session: CookingSession): void {
    this.session = session
    this.persist()
    this.syncToAppStorage()
  }

  clear(): void {
    this.session = null
    this.persist()
    this.syncToAppStorage()
  }

  private persist(): void {
    const p: preferences.Preferences | null = this.pref
    if (p === null) {
      return
    }
    try {
      p.putSync(KEY_SESSION, CookingSessionStore.encode(this.session))
      p.flushSync()
    } catch (error) {
      const err = error as BusinessError
      hilog.error(LOG_DOMAIN, LOG_TAG, 'persist cooking session failed: %{public}s', err.message)
    }
  }

  private syncToAppStorage(): void {
    const s: CookingSession | null = this.session
    const id: string = s === null ? '' : s.recipeId
    AppStorage.setOrCreate(APP_STORAGE_COOKING, id)
  }
}
