import { preferences } from '@kit.ArkData'
import { BusinessError } from '@kit.BasicServicesKit'
import { Context } from '@kit.AbilityKit'
import { hilog } from '@kit.PerformanceAnalysisKit'
import { Recipe } from './Recipe'

const PREF_NAME: string = 'shopping_list_store'
const KEY_ITEMS: string = 'shoppingItems'
const APP_STORAGE_SHOPPING: string = 'shoppingItems'
const LOG_DOMAIN: number = 0x0000
const LOG_TAG: string = 'ShoppingListStore'

const SKIP_NAMES: string[] = ['水', '开水', '温水', '清水', '冰水', '热水', '凉白开',
  '饮用水', '食用水', '自来水', '冷水']
const SKIP_TOOLS: string[] = ['蒸锅', '铁锅', '不粘锅', '小锅', '搅拌工具', '模具或碗', '微波炉', '烤箱', '大碗', '小碗', '平底锅', '电饭煲', '空气炸锅', '粉碎机']

/**
 * 从用料文本解析出的食材: 名称 + 单位 + 数值(-1 表示非数值) + 展示用数量文本
 */
export class ParsedIngredient {
  readonly name: string
  readonly unit: string
  readonly amount: number
  readonly amountText: string

  constructor(name: string, unit: string, amount: number, amountText: string) {
    this.name = name
    this.unit = unit
    this.amount = amount
    this.amountText = amountText
  }
}

/**
 * 采购清单条目: 同名同单位的条目合并为一条, checked 表示已购买
 */
export class ShoppingItem {
  readonly name: string
  readonly unit: string
  readonly amount: number
  readonly amountText: string
  readonly fromRecipe: string
  checked: boolean

  constructor(name: string, unit: string, amount: number, amountText: string,
    fromRecipe: string, checked: boolean) {
    this.name = name
    this.unit = unit
    this.amount = amount
    this.amountText = amountText
    this.fromRecipe = fromRecipe
    this.checked = checked
  }

  key(): string {
    return `${ShoppingListStore.normalizeName(this.name)}|${this.unit}`
  }
}

/**
 * 持久化用原始结构 (JSON 序列化)
 */
interface ShoppingItemRaw {
  name: string
  unit: string
  amount: number
  amountText: string
  fromRecipe: string
  checked: boolean
}

/**
 * 采购清单本地持久化 (preferences),
 * 通过 AppStorage('shoppingItems') 向 UI 广播变化
 */
export class ShoppingListStore {
  private static instance: ShoppingListStore | null = null
  private pref: preferences.Preferences | null = null
  private items: ShoppingItem[] = []

  private constructor() {
    const empty: ShoppingItem[] = []
    AppStorage.setOrCreate(APP_STORAGE_SHOPPING, empty)
  }

  /**
   * 应用启动时调用 (EntryAbility.onCreate), 传入 Context 完成同步加载
   */
  static init(context: Context): void {
    if (ShoppingListStore.instance === null) {
      ShoppingListStore.instance = new ShoppingListStore()
      ShoppingListStore.instance.load(context)
    }
  }

  /**
   * 页面侧获取已初始化的实例; 若尚未 init 返回 null (正常流程不会发生)
   */
  static peek(): ShoppingListStore | null {
    return ShoppingListStore.instance
  }

  private load(context: Context): void {
    try {
      const p: preferences.Preferences = preferences.getPreferencesSync(context, { name: PREF_NAME })
      this.pref = p
      const raw: preferences.ValueType = p.getSync(KEY_ITEMS, '')
      this.items = []
      if (typeof raw === 'string' && raw !== '') {
        const rawList: ShoppingItemRaw[] = JSON.parse(raw) as ShoppingItemRaw[]
        for (const r of rawList) {
          if (typeof r.name === 'string' && r.name !== '') {
            this.items.push(new ShoppingItem(r.name,
              typeof r.unit === 'string' ? r.unit : '',
              typeof r.amount === 'number' ? r.amount : -1,
              typeof r.amountText === 'string' ? r.amountText : '',
              typeof r.fromRecipe === 'string' ? r.fromRecipe : '',
              r.checked === true))
          }
        }
      }
      this.syncToAppStorage()
    } catch (error) {
      const err = error as BusinessError
      hilog.error(LOG_DOMAIN, LOG_TAG, 'load shopping list failed: %{public}s', err.message)
    }
  }

  getItems(): ShoppingItem[] {
    return this.items
  }

  /**
   * 将一道菜谱的全部用料加入清单: 同名同单位合并, 数值可加则求和
   */
  addFromRecipe(recipe: Recipe): void {
    this.addIngredients(recipe.name, recipe.ingredients)
  }

  addIngredients(recipeName: string, entries: string[]): number {
    let added: number = 0
    const lines: string[] = []
    for (const entry of entries) {
      // Size examples describe alternative cake batches, not additional groceries.
      if (/^(工具\s*\n|\d+\s*寸[：:])/.test(entry.trim())) { continue }
      for (const line of entry.split('\n')) {
        if (!/^(原料|工具|必须配料|进阶配料|可选配料|必备配料|用料|配料|调料|主料|辅料)[:：]?$/.test(line.trim())) {
          lines.push(line)
        }
      }
    }
    for (const entry of lines) {
      const parsed: ParsedIngredient | null = ShoppingListStore.parseIngredient(entry)
      if (parsed === null) {
        continue
      }
      this.mergeOne(parsed, recipeName)
      added++
    }
    if (added > 0) {
      this.persist()
      this.syncToAppStorage()
    }
    return added
  }

  addManual(text: string): boolean {
    const line: string = text.trim()
    if (line.length > 36 || /(^|[^\d])-\s*\d/.test(line.replace(/(\d)\s+-/g, '$1-')) || /[\n|，,、；;]/.test(line)) { return false }
    const parsed: ParsedIngredient | null = ShoppingListStore.parseIngredient(line)
    if (!parsed || parsed.amount === 0 || !/[\u4e00-\u9fffa-zA-Z]/.test(parsed.name)) { return false }
    this.mergeOne(parsed, '手动添加')
    this.persist()
    this.syncToAppStorage()
    return true
  }

  setChecked(key: string, checked: boolean): void {
    let changed: boolean = false
    for (let i = 0; i < this.items.length; i++) {
      const item: ShoppingItem = this.items[i]
      if (item.key() === key && item.checked !== checked) {
        this.items[i] = new ShoppingItem(item.name, item.unit, item.amount,
          item.amountText, item.fromRecipe, checked)
        changed = true
      }
    }
    if (changed) {
      this.persist()
      this.syncToAppStorage()
    }
  }

  removeItem(key: string): void {
    const next: ShoppingItem[] = []
    for (const item of this.items) {
      if (item.key() !== key) {
        next.push(item)
      }
    }
    this.items = next
    this.persist()
    this.syncToAppStorage()
  }

  clearChecked(): void {
    const next: ShoppingItem[] = []
    for (const item of this.items) {
      if (!item.checked) {
        next.push(item)
      }
    }
    this.items = next
    this.persist()
    this.syncToAppStorage()
  }

  clearAll(): void {
    this.items = []
    this.persist()
    this.syncToAppStorage()
  }

  private mergeOne(parsed: ParsedIngredient, fromRecipe: string): void {
    const name: string = ShoppingListStore.canonicalName(parsed.name)
    // Prefer an exact unit key so upgrading a legacy 克 row never duplicates an existing g row.
    let i: number = -1
    for (let j = 0; j < this.items.length; j++) {
      const candidate: ShoppingItem = this.items[j]
      if (ShoppingListStore.canonicalName(candidate.name) !== name ||
        ShoppingListStore.baseUnit(candidate.unit) !== parsed.unit) { continue }
      if (candidate.unit === parsed.unit) {
        i = j
        break
      }
      if (i < 0) { i = j }
    }
    if (i >= 0) {
      const item: ShoppingItem = this.items[i]
      const unit: string = parsed.unit
      if (item.checked) {
        // A completed purchase does not contribute to the next shopping trip.
        this.items[i] = new ShoppingItem(item.name, parsed.unit, parsed.amount,
          parsed.amountText, fromRecipe, false)
        return
      }
      let amount: number = item.amount
      let amountText: string = item.amountText
      if (item.amount >= 0 && parsed.amount >= 0) {
        amount = ShoppingListStore.round(item.amount * ShoppingListStore.factor(item.unit) + parsed.amount)
        amountText = amount.toString() + unit
      } else if (unit.startsWith('range:')) {
        const a: number[] = ShoppingListStore.bounds(item.amountText)
        const b: number[] = ShoppingListStore.bounds(parsed.amountText)
        if (a.length === 2 && b.length === 2) {
          amountText = ShoppingListStore.round(a[0] + b[0]) + '-' +
            ShoppingListStore.round(a[1] + b[1]) + unit.substring(6)
        }
      }
      const from: string = item.fromRecipe === fromRecipe ? fromRecipe :
        (item.fromRecipe === '手动添加' || fromRecipe === '手动添加' || item.fromRecipe === '多个来源' ? '多个来源' : '多道菜谱')
      this.items[i] = new ShoppingItem(item.name, unit, amount, amountText, from, false)
      return
    }
    const displayAmount: string = parsed.amountText === '' ? '适量' : parsed.amountText
    this.items.push(new ShoppingItem(parsed.name, parsed.unit, parsed.amount,
      displayAmount, fromRecipe, false))
  }

  static normalizeName(name: string): string {
    return name.replace(/\s+/g, '')
  }

  static itemKeyOf(name: string, unit: string): string {
    return `${ShoppingListStore.normalizeName(name)}|${unit}`
  }

  private static canonicalName(name: string): string {
    return ShoppingListStore.normalizeName(name).replace(/^番茄$/, '西红柿').replace(/^(洋芋|马铃薯)$/, '土豆')
      .replace(/^内脂豆腐$/, '内酯豆腐')
  }

  private static baseUnit(unit: string): string {
    if (/^(kg|g|公斤|千克|克)$/i.test(unit)) { return 'g' }
    if (/^(ml|毫升|升|l)$/i.test(unit)) { return 'ml' }
    return unit
  }

  private static factor(unit: string): number {
    return /^(kg|公斤|千克|升|l)$/i.test(unit) ? 1000 : 1
  }

  private static round(value: number): number {
    return Math.round(value * 1000000) / 1000000
  }

  private static bounds(value: string): number[] {
    const m: RegExpMatchArray | null = value.match(/^(\d+(?:\.\d+)?)-(\d+(?:\.\d+)?)/)
    return m ? [Number(m[1]), Number(m[2])] : []
  }

  static parseIngredient(entry: string): ParsedIngredient | null {
    let line: string = ShoppingListStore.toAsciiDigits(entry.split('\n')[0].trim())
      .replace(/^淀粉可准备每.+$/, '淀粉适量').replace(/～/g, '-').replace(/（[^）]*）\s*=\s*/, ' ')
    if (!line || /^(一般一个人|根据|工具|腌制百香果部分|调一个|水的体积|一碗容量|中断大火|米粥能够|冷藏时间|香料（底料|江南米，|北方大米，)/.test(line)) { return null }
    line = line.replace(/([一二两三四五六七八九十半])\s*(个|枚|斤|颗|片|勺|瓣|根|只|杯|袋|块|条|盒|包|把|碗|头|朵|汤匙|茶匙)/g,
      (text: string, digit: string, unit: string): string =>
        [1,2,2,3,4,5,6,7,8,9,10,0.5]['一二两三四五六七八九十半'.indexOf(digit)].toString() + unit)
    const prefix: RegExpMatchArray | null = line.match(/^(\d+(?:\.\d+)?(?:\s*[-~至]\s*\d+(?:\.\d+)?)?\s*(?:千克|公斤|毫升|kg|ml|克|斤|个|只|枚|盒|片|瓣|根|颗|条|块|勺|把|袋|包|杯|碗|头|粒|朵|升|汤匙|茶匙|支|g|l))\s*(.+)$/i)
    if (prefix) {
      const label: string = prefix[2].replace(/^的\s*/, '').split(/[（(，,*×]/)[0].trim()
      if (label) { line = label + ' ' + prefix[1] }
    }
    // Sum only unambiguous, same-unit additive amounts such as 米酒 10 + 25 ml.
    line = line.replace(/^([^0-9]+?)\s*(\d+(?:\.\d+)?)\s*\+\s*(\d+(?:\.\d+)?)\s*(g|ml|克|毫升)$/i,
      (text: string, food: string, a: string, b: string, unit: string): string =>
        food + ' ' + ShoppingListStore.round(Number(a) + Number(b)) + unit)
    const name: string = line.split(/[\d（(：:=＝]|几滴|适量|少许|若干/)[0]
      .replace(/(的用量为|用量为|用量|的数量|约|的质量 Mo)\s*$/, '').trim()
    if (!name || name.length > 14 || /[，,。|]|的水$|用水$/.test(name) || SKIP_NAMES.includes(name) || SKIP_TOOLS.includes(name)) {
      return null
    }
    const rest: string = line.substring(name.length).replace(/^(的用量为|用量为|用量|的数量|约|[：:=＝\s])+/, '')
      .replace(/^[（(]([^\d）)]*)[）)]\s*(?=\d)/, '').replace(/^[（(](?=\d)/, '')
    const m: RegExpMatchArray | null = rest.match(/^(\d+(?:\.\d+)?)\s*(?:[-~至]\s*(\d+(?:\.\d+)?)\s*)?(千克|公斤|毫升|汤匙|茶匙|大勺|小勺|kg|ml|cc|[gL个枚碗颗片勺瓣根只罐升滴杯袋块条张粒盒包把截段匙克斤头朵棵支撮两])(?=$|[^a-zA-Z])/i)
    if (m && !/[+*×\/]/.test(rest.substring(m[0].length).trim().charAt(0))) {
      const unit: string = ShoppingListStore.baseUnit(m[3])
      const factor: number = ShoppingListStore.factor(m[3])
      const lo: number = ShoppingListStore.round(Number(m[1]) * factor)
      if (m[2]) {
        const hi: number = ShoppingListStore.round(Number(m[2]) * factor)
        if (hi < lo || !Number.isFinite(hi)) { return null }
        return new ParsedIngredient(name, 'range:' + unit, -1, lo + '-' + hi + unit)
      }
      if (!Number.isFinite(lo)) { return null }
      return new ParsedIngredient(name, unit, lo, lo.toString() + unit)
    }
    // Never interpret a dimension, temperature, ratio or ingredient note as a weight.
    const note: string = rest.split(/[（(，,。；;]/)[0].trim()
    const label: string = note && note.length <= 18 && !/cm|分钟|份数|℃|%|尺寸/i.test(note) ? note : '适量'
    return new ParsedIngredient(name, label === '适量' ? '' : 'note:' + label, -1, label)
  }

  private static toAsciiDigits(text: string): string {
    let out: string = ''
    for (let i = 0; i < text.length; i++) {
      const ch: string = text.charAt(i)
      if (ch >= '０' && ch <= '９') {
        out += String.fromCharCode(ch.charCodeAt(0) - 0xFEE0)
      } else {
        out += ch
      }
    }
    return out
  }

  private persist(): void {
    const p: preferences.Preferences | null = this.pref
    if (p === null) {
      return
    }
    const rawList: ShoppingItemRaw[] = []
    for (const item of this.items) {
      rawList.push({
        name: item.name,
        unit: item.unit,
        amount: item.amount,
        amountText: item.amountText,
        fromRecipe: item.fromRecipe,
        checked: item.checked
      })
    }
    try {
      p.putSync(KEY_ITEMS, JSON.stringify(rawList))
      p.flushSync()
    } catch (error) {
      const err = error as BusinessError
      hilog.error(LOG_DOMAIN, LOG_TAG, 'persist shopping list failed: %{public}s', err.message)
    }
  }

  private syncToAppStorage(): void {
    AppStorage.setOrCreate(APP_STORAGE_SHOPPING, this.items.slice())
  }
}
