import { preferences } from '@kit.ArkData'
import { BusinessError } from '@kit.BasicServicesKit'
import { Context } from '@kit.AbilityKit'
import { hilog } from '@kit.PerformanceAnalysisKit'

const PREF_NAME: string = 'history_store'
const KEY_HISTORY: string = 'visitedHistory'
const APP_STORAGE_HISTORY: string = 'historyEntries'
const MAX_ENTRIES: number = 50
const LOG_DOMAIN: number = 0x0000
const LOG_TAG: string = 'HistoryStore'

/**
 * 浏览记录条目: 菜谱 id + 浏览时间(毫秒时间戳)
 */
export class HistoryEntry {
  readonly recipeId: string
  readonly visitedAt: number

  constructor(recipeId: string, visitedAt: number) {
    this.recipeId = recipeId
    this.visitedAt = visitedAt
  }
}

/**
 * 浏览历史本地持久化 (preferences, 最多保留最近 50 条, 同一菜谱只保留最新一次),
 * 通过 AppStorage('historyEntries') 向 UI 广播变化
 */
export class HistoryStore {
  private static instance: HistoryStore | null = null
  private pref: preferences.Preferences | null = null
  private entries: HistoryEntry[] = []

  private constructor() {
    const empty: HistoryEntry[] = []
    AppStorage.setOrCreate(APP_STORAGE_HISTORY, empty)
  }

  /**
   * 应用启动时调用 (EntryAbility.onCreate), 传入 Context 完成同步加载
   */
  static init(context: Context): void {
    if (HistoryStore.instance === null) {
      HistoryStore.instance = new HistoryStore()
      HistoryStore.instance.load(context)
    }
  }

  /**
   * 页面侧获取已初始化的实例; 若尚未 init 返回 null (正常流程不会发生)
   */
  static peek(): HistoryStore | null {
    return HistoryStore.instance
  }

  private load(context: Context): void {
    try {
      const p: preferences.Preferences = preferences.getPreferencesSync(context, { name: PREF_NAME })
      this.pref = p
      const raw: preferences.ValueType = p.getSync(KEY_HISTORY, '')
      this.entries = []
      if (typeof raw === 'string' && raw !== '') {
        const parts: string[] = raw.split(';')
        for (const part of parts) {
          const sub: string[] = part.split(':')
          if (sub.length !== 2 || sub[0] === '') {
            continue
          }
          const ts: number = Number(sub[1])
          if (!Number.isNaN(ts) && ts > 0) {
            this.entries.push(new HistoryEntry(sub[0], ts))
          }
        }
      }
      this.syncToAppStorage()
    } catch (error) {
      const err = error as BusinessError
      hilog.error(LOG_DOMAIN, LOG_TAG, 'load history failed: %{public}s', err.message)
    }
  }

  /**
   * 记录一次浏览: 同一菜谱移动到最前并更新时间, 超出上限丢弃最旧记录
   */
  record(recipeId: string): void {
    const now: number = Date.now()
    const next: HistoryEntry[] = [new HistoryEntry(recipeId, now)]
    for (const e of this.entries) {
      if (e.recipeId !== recipeId) {
        next.push(e)
      }
    }
    this.entries = next.length > MAX_ENTRIES ? next.slice(0, MAX_ENTRIES) : next
    this.persist()
    this.syncToAppStorage()
  }

  getEntries(): HistoryEntry[] {
    return this.entries
  }

  clear(): void {
    this.entries = []
    this.persist()
    this.syncToAppStorage()
  }

  private persist(): void {
    const p: preferences.Preferences | null = this.pref
    if (p === null) {
      return
    }
    const parts: string[] = []
    for (const e of this.entries) {
      parts.push(`${e.recipeId}:${e.visitedAt}`)
    }
    try {
      p.putSync(KEY_HISTORY, parts.join(';'))
      p.flushSync()
    } catch (error) {
      const err = error as BusinessError
      hilog.error(LOG_DOMAIN, LOG_TAG, 'persist history failed: %{public}s', err.message)
    }
  }

  private syncToAppStorage(): void {
    AppStorage.setOrCreate(APP_STORAGE_HISTORY, this.entries.slice())
  }
}
