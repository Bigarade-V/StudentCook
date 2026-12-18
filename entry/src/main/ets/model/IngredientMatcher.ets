import { Discovery } from './Discovery'
import { Recipe } from './Recipe'

const MULTI_CHAR_SEASONINGS: string[] = [
  '酱油', '生抽', '老抽', '蒸鱼豉油', '料酒', '蚝油', '香油', '麻油', '芝麻油', '食用油',
  '花生油', '菜籽油', '橄榄油', '植物油', '味精', '鸡精', '胡椒粉', '胡椒', '花椒', '八角',
  '桂皮', '香叶', '淀粉', '蜂蜜', '腐乳', '南乳', '番茄酱', '沙拉酱', '豆瓣酱', '甜面酱',
  '黄豆酱', '海鲜酱', '叉烧酱', '烧烤酱', '蒜蓉辣酱', '油辣子', '辣椒面', '辣椒粉', '辣椒油',
  '五香粉', '十三香', '孜然', '咖喱', '芥末', '小苏打', '泡打粉', '酵母', '白糖', '冰糖',
  '砂糖', '红糖', '鱼露', '高汤', '鸡精粉', '芝麻酱', '花生酱'
]

const SINGLE_CHAR_SEASONINGS: string[] = ['盐', '糖', '油', '醋', '酱']

const SKIP_MAIN_NAMES: string[] = ['水', '开水', '温水', '清水', '冰水', '热水', '凉白开', '饮用水', '食用水', '自来水', '冷水', '蒸锅', '小锅', '搅拌工具', '模具或碗', '蒸锅用水']

/**
 * 食材解析与匹配:
 * 1. 从 "鸡蛋 2 个" 这类字符串中提取食材名
 * 2. 识别调味料 (单列, 不计入主食材)
 * 3. 计算用户已有食材对菜谱主食材的覆盖率
 */
export class IngredientMatcher {
  /**
   * 提取食材名: 取首行, 截断到第一个数字/数量词之前
   */
  static parseName(entry: string): string {
    const firstLine: string = entry.replace(/^[一二两三四五六七八九十半]\s*[个枚斤颗片勺瓣根只杯袋块条盒包把碗]/, '')
      .replace(/^[^\u4e00-\u9fffa-zA-Z\d]+/, '').replace(/挽成结|用量通常来说为/g, '').replace(/^\s*[\d.]+(?:[-~至][\d.]+)?\s*(?:kg|g|克|千克|毫升|ml|个|只|枚|盒|片|瓣|根|颗|条|块|勺|把|斤|袋|包|杯|碗|两)?\s*/i, '').split('\n')[0].trim()
    if (firstLine === '') {
      return ''
    }
    let cut: number = firstLine.length
    for (let i = 0; i < firstLine.length; i++) {
      const ch: string = firstLine.charAt(i)
      if ((ch >= '0' && ch <= '9') || (ch >= '０' && ch <= '９') || ch === '(' || ch === '（') {
        cut = i
        break
      }
    }
    let name: string = firstLine.substring(0, cut)
    const quantWords: string[] = ['适量', '少许', '若干']
    for (const w of quantWords) {
      const pos: number = name.indexOf(w)
      if (pos >= 0) {
        name = name.substring(0, pos)
      }
    }
    return name.replace(/^(食用油|油|糖|盐|肉|牛肉|猪肉|面|洋葱|青椒)量\s*[=＝]?\s*$/, '$1')
      .replace(/(的用量为|用量为|的数量|用量|数量|[=＝:：\s])+$/g, '').trim()
  }

  /**
   * 是否为调味料: 多字关键词按包含匹配, 单字关键词只对短名生效 (避免 "油麦菜" 被误判)
   */
  static isSeasoning(name: string): boolean {
    for (const k of MULTI_CHAR_SEASONINGS) {
      if (name.includes(k)) {
        return true
      }
    }
    for (const c of SINGLE_CHAR_SEASONINGS) {
      if (name === c) {
        return true
      }
      if (name.length <= 2 && (name.startsWith(c) || name.endsWith(c))) {
        return true
      }
    }
    return false
  }

  /**
   * 菜谱的主食材名列表 (去调味料、去水、去重), "葱、姜、蒜" 拆为多项
   */
  private static mains: WeakMap<Recipe, string[]> = new WeakMap()
  static mainIngredientNames(recipe: Recipe): string[] {
    const cached: string[] | undefined = IngredientMatcher.mains.get(recipe)
    if (cached !== undefined) {
      return cached
    }
    const seen: Set<string> = new Set<string>()
    const names: string[] = []
    const flat: string[] = []
    for (const group of recipe.ingredients) {
      if (/^(工具\s*\n|\d+\s*寸[：:])/.test(group.trim())) { continue }
      if (group.startsWith('可选配料') || group.startsWith('进阶配料')) { continue }
      for (const line of group.split('\n')) {
        if (!/^(原料|必须配料|必备配料|用料|配料|调料|主料|辅料)[:：]?$/.test(line.trim())) { flat.push(line) }
      }
    }
    for (const entry of flat) {
      // Explicitly optional ingredients should not lower the match score.
      if (/^(香料（底料|调一个|根据|不粘锅|铁锅|江南米，|北方大米，|一碗容量|水的体积|油的质量|冷藏时间|米粥能够|中断大火)/.test(entry)) { continue }
      if (/可选|可不加|可省略|[=＝]\s*0\s*[-~至]/.test(entry)) {
        continue
      }
      const raw: string = IngredientMatcher.parseName(entry)
      if (raw === '') {
        continue
      }
      const segments: string[] = raw.split('、')
      for (const seg of segments) {
        const name: string = seg.trim()
        if (name === '' || name.length > 14 || IngredientMatcher.isSeasoning(name) || SKIP_MAIN_NAMES.indexOf(name) >= 0) {
          continue
        }
        const key: string = IngredientMatcher.normalize(name)
        if (key !== '' && !seen.has(key)) {
          seen.add(key)
          names.push(name)
        }
      }
    }
    IngredientMatcher.mains.set(recipe, names)
    return names
  }

  /**
   * 归一化: 去空白, 便于比较
   */
  static normalize(name: string): string {
    return Discovery.normalize(name.replace(/\s+/g, '')).replace(/^冷饭$|^剩饭$|^隔夜饭$|^白米饭$/, '米饭')
      .replace(/内脂豆腐/g, '内酯豆腐').replace(/^蒜瓣$|^蒜头$|^蒜$/, '大蒜')
      .replace(/^姜片$|^姜丝$|^姜$/, '生姜').replace(/^鸡胸脯肉$/, '鸡胸肉')
      .replace(/^青葱$|^香葱$|^葱花$/, '小葱').replace(/^土鸡蛋$|^鲜鸡蛋$/, '鸡蛋')
      .replace(/^肉量?$/, '猪肉').replace(/^(牛肉|猪肉|面|洋葱|青椒)量$/, '$1')
  }

  static matchesOne(owned: string, main: string): boolean {
    const actual: string = IngredientMatcher.normalize(owned)
    const needed: string = IngredientMatcher.normalize(main)
    return IngredientMatcher.matchesNormalized(actual, needed)
  }

  private static matchesNormalized(actual: string, needed: string): boolean {
    if (!actual || !needed) { return false }
    if (actual === needed) { return true }
    if (needed.includes('或')) {
      return needed.split('或').some((choice: string): boolean => choice === actual)
    }
    // Accept a specific cut for a broad requirement, never the reverse.
    if (needed === '猪肉') { return ['五花肉', '猪里脊', '猪肉末', '猪瘦肉', '猪肉馅'].includes(actual) }
    if (needed === '鸡肉') { return ['鸡胸肉', '鸡腿肉', '鸡脯肉'].includes(actual) }
    if (needed === '牛肉') { return ['牛里脊', '牛腩', '肥牛', '牛肉片'].includes(actual) }
    if (needed === '豆腐') { return ['内酯豆腐', '嫩豆腐', '老豆腐', '北豆腐', '南豆腐', '白豆腐'].includes(actual) }
    if (needed === '葱') { return ['大葱', '小葱'].includes(actual) }
    if (needed === '青椒') { return ['青辣椒', '青尖椒'].includes(actual) }
    if (needed === '鸡翅') { return ['鸡翅中', '鸡全翅', '翅中'].includes(actual) }
    return false
  }

  static parseOwned(text: string): string[] {
    const names: string[] = []
    const seen: Set<string> = new Set()
    const tokens: string[] = text.replace(/(\d)\s+(个|只|克|g|ml|片|颗|根|块|枚|盒|斤)/gi, '$1$2')
      .replace(/(^|[\s,，、;；+＋])(\d+(?:\.\d+)?(?:个|只|克|g|ml|片|颗|根|块|枚|盒|斤))\s+(?=[\u4e00-\u9fff])/gi, '$1$2')
      .split(/[\s,，、;；+＋]+/)
    for (const token of tokens) {
      const name: string = IngredientMatcher.parseName(token)
      const key: string = IngredientMatcher.normalize(name)
      if (key && !seen.has(key)) {
        names.push(name)
        seen.add(key)
      }
    }
    return names
  }

  static hasLine(owned: string[], entry: string): boolean {
    if (entry.includes('\n') || entry.includes('、')) { return false }
    const name: string = IngredientMatcher.parseName(entry)
    return owned.some((item: string): boolean => IngredientMatcher.matchesOne(item, name))
  }
  /**
   * 主食材覆盖率: 已有主食材数 ÷ 主食材总数; 无主食材返回 -1 (不可计算, 不误报 100%)
   */
  static coverage(recipe: Recipe, owned: string[]): number {
    const mains: string[] = IngredientMatcher.mainIngredientNames(recipe)
    if (mains.length === 0) {
      return -1
    }
    let matched: number = 0
    for (const main of mains) {
      for (const o of owned) {
        if (IngredientMatcher.matchesOne(o, main)) {
          matched++
          break
        }
      }
    }
    return matched / mains.length
  }

  /**
   * 缺少的主食材列表
   */
  static missingMains(recipe: Recipe, owned: string[]): string[] {
    return IngredientMatcher.missingNormalized(recipe, owned.map((food: string): string => IngredientMatcher.normalize(food)))
  }

  private static normalizedMains: WeakMap<Recipe, string[]> = new WeakMap()
  static missingNormalized(recipe: Recipe, owned: string[]): string[] {
    const mains: string[] = IngredientMatcher.mainIngredientNames(recipe)
    let keys: string[] | undefined = IngredientMatcher.normalizedMains.get(recipe)
    if (keys === undefined) {
      keys = mains.map((food: string): string => IngredientMatcher.normalize(food))
      IngredientMatcher.normalizedMains.set(recipe, keys)
    }
    const missing: string[] = []
    for (let i = 0; i < mains.length; i++) {
      let found: boolean = false
      for (const o of owned) {
        if (IngredientMatcher.matchesNormalized(o, keys[i])) {
          found = true
          break
        }
      }
      if (!found) {
        missing.push(mains[i])
      }
    }
    return missing
  }
}
