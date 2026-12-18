import { Recipe } from './Recipe'

export class CookingRequest {
  id: string
  base: number
  people: number
  constructor(id: string, base: number, people: number) {
    this.id = id
    this.base = base
    this.people = people
  }
}

export class Portions {
  // Only unambiguous serving counts from the source recipes are preselected.
  static formula(r: Recipe): boolean {
    return r.ingredients.some((s: string): boolean => s.includes('份数') || /\/\s*(人|per)/.test(s))
  }

  static base(r: Recipe): number {
    if (r.name === '半成品意面') { return 2 }
    if (Portions.formula(r) || ['螺蛳粉', '速冻水饺', '速冻馄饨'].includes(r.name) || ['荷兰豆炒腊肠', '豉汁蒸白鱔', '朱雀汤', '紫菜蛋花汤', '腊八粥', '陈皮排骨汤',
      '凉粉', '微波炉腊肠煲仔饭', '炒凉粉', '凉皮'].includes(r.name)) {
      return 1
    }
    return ['清蒸鳜鱼', '老式锅包肉', '芥末罗氏虾', '豆豉鲮鱼油麦菜', '素炒豆角', '陕北熬豆角',
      '菌菇炖乳鸽', '羊排焖面'].includes(r.name) ? 2 : 0
  }

  static available(r: Recipe): boolean {
    // This batch recipe lists spice ratios separately from actual amounts.
    if (r.name === '牛油火锅底料') { return false }
    const preview: Recipe = Portions.adjust(r, Portions.base(r) || 1, 5)
    return preview.ingredients.some((line: string, i: number): boolean => line !== r.ingredients[i])
  }

  private static format(n: number): string {
    return String(Math.round(n * 100) / 100)
  }

  private static generic(line: string, ratio: number): string {
    if (ratio === 1) { return line }
    const original: string = line
    const note: RegExpMatchArray | null = line.match(/^(.+\d\s*(?:个|片|颗|根|克|只|支|g|ml))\s*（约\s*(\d+(?:\.\d+)?)\s*(g|克|ml)\s*(蛋液|\s*)）$/)
    if (note !== null) {
      const main: string = Portions.generic(note[1], ratio)
      return main === note[1] ? original : main + '（约 ' + Portions.format(Number(note[2]) * ratio) + note[3] + note[4].trim() + '）'
    }
    const ratioNote: RegExpMatchArray | null = line.match(/^(.+)(（蛋液体积的.+倍）)$/)
    if (ratioNote !== null) { return Portions.generic(ratioNote[1], ratio) + ratioNote[2] }
    const variant: RegExpMatchArray | null = line.match(/^([^（）\d]+)(（(?:或|或者)[^（）\d]+）|（用以勾芡）)(\s*=?\s*\d.*)$/)
    if (variant !== null) {
      const main: string = variant[1] + variant[3]
      const scaled: string = Portions.generic(main, ratio)
      return scaled === main ? original : scaled + variant[2]
    }
    line = line.replace(/^([^()（）\d]+)[（(](\d+(?:\.\d+)?(?:-\d+(?:\.\d+)?)?\s*(?:g|克|ml|cc|个|片))[）)]$/, '$1 $2')
      .replace(/^([一二两三四五六七八九十半])([个枚片颗根块包只瓣斤])(\S{1,8})$/, '$3 $1$2')
      .replace(/^(\S{1,8}?)\s*[（(]?([一二两三四五六七八九十半])([个枚片颗根块包只瓣斤])[）)]?$/,
        (all: string, name: string, digit: string, unit: string): string =>
          name + ' ' + [1,2,2,3,4,5,6,7,8,9,10,0.5]['一二两三四五六七八九十半'.indexOf(digit)] + unit)
      .replace(/(\d+\s*(?:个|只|颗|克|g|片))\s*[（(]约\s*\d+(?:\.\d+)?\s*(?:g|克|个|片)\s*[）)]$/, '$1')
    if (/[×*+%℃°/]|适量|少许|覆盖锅底|淹没|固定|不变|无论|每人|每份|足量|或者|根据|若干/.test(line)) {
      return original
    }
    // Scale one unambiguous ingredient amount. Leave annotations, sizes and instructions intact.
    const m: RegExpMatchArray | null = line.match(/^([^0-9（(，。]*?)(\d+(?:\.\d+)?)\s*(?:[-~～至]\s*(\d+(?:\.\d+)?)\s*)?(千克|公斤|毫升|kg|ml|克|斤|个|只|枚|盒|片|瓣|根|颗|条|块|勺|把|袋|包|杯|碗|粒|支|升|撮|cc|g|L)(.*)$/i)
    if (m === null || /[0-9]|每|约|\/|厘米/.test(m[5]) || (m[1] !== '' && !/^\s*([（(，,。].*)?$/.test(m[5]))) {
      return original
    }
    const range: string = m[3] ? '-' + Portions.format(Number(m[3]) * ratio) : ''
    const estimate: number = Number(m[2]) * ratio
    if (estimate > 0 && estimate < 0.01) { return original }
    return m[1].trimEnd() + (m[1] ? ' ' : '') + Portions.format(estimate) + range + m[4] + m[5]
  }

  private static byServing(line: string, people: number, dish: string): string {
    if (dish === '西红柿炒鸡蛋' && line.startsWith('食用油')) {
      return '食用油 ' + (4 * Math.ceil(1.5 * people)) + 'ml'
    }
    if (dish === '红烧茄子') {
      if (line.startsWith('面粉')) { return '面粉 ' + (105 * people) + '克' }
      if (line.startsWith('淀粉')) { return '淀粉 ' + Portions.format(26.25 * people) + '克' }
      if (line.startsWith('酱油')) { return '酱油 ' + Math.ceil(4.9 * people) + '克' }
    }
    if (line.includes('/三人')) {
      return Portions.generic(line.replace('/三人。', ''), people / 3)
    }
    if (/\/\s*(人|per)/.test(line)) {
      return line.replace(/的?用量(?:通常来说)?为/g, '').replace(/^[^\u4e00-\u9fff]+/, '')
        .replace('牛油一汤匙 / 人', '牛油 ' + people + '汤匙')
        .replace(/(\d+(?:\.\d+)?)\s*(?:ml)?\s*(?:[-~～]\s*(\d+(?:\.\d+)?))?\s*(ml|g|根|颗|片|只|瓣|个|包|克)\s*\/\s*(?:人|per)(?:\s*向下取整)?/g,
          (raw: string, lo: string, hi: string, unit: string): string =>
            Portions.format(Number(lo) * people) + (hi ? '-' + Portions.format(Number(hi) * people) : '') + unit)
    }
    if (!line.includes('份数')) { return line }
    if (line === '两头蒜 * 份数') { return '大蒜 ' + (people * 2) + '头' }
    if (line.includes('手抓半把')) { return '虾皮 约' + Portions.format(people / 2) + '把' }
    const plus: RegExpMatchArray | null = line.match(/^(\D+?)\s*(\d+(?:\.\d+)?)\s*(克|ml)\s*\+\s*(\d+(?:\.\d+)?)\s*(克|ml)\s*\*\s*份数/)
    if (plus !== null && plus[3] === plus[5]) {
      return plus[1].trim() + ' ' + Portions.format(Number(plus[2]) + Number(plus[4]) * people) + plus[3]
    }
    const clean: string = line.replace(/（约 180g）|（约 200g）|（大约 300g）|（一小块）/g, '')
      .replace(/（可选，|（|）|，可选/g, '').replace(/份数\s*\*\s*|\s*\*\s*份数/g, '')
      .replace(/的数量|数量|量\s*=/g, '').replace(/=/g, '').trim()
    const m: RegExpMatchArray | null = clean.match(/^([^\d]*?)(\d+(?:\.\d+)?)(?:\/(\d+))?(?:-(\d+(?:\.\d+)?))?\s*(毫升|ml|g|克|个|只|颗|瓣|粒|根)?(.*)$/)
    if (m === null) { return line }
    const name: string = (m[1].trim() || m[6].trim()).replace(/^面量$/, '面')
    let value: number = Number(m[2]) * people / (m[3] ? Number(m[3]) : 1)
    if (line.includes('向上取整')) { value = Math.ceil(value) }
    if (line.includes('向下取整')) { value = Math.floor(value) }
    const range: string = m[4] ? '-' + Portions.format(Number(m[4]) * people) : ''
    const unit: string = m[5] || (name === '鸡蛋' ? '个' : name === '白豆腐' ? '块' : '')
    return name + ' ' + Portions.format(value) + range + unit + (line.includes('可选') ? '（可选）' : '')
  }

  static adjust(r: Recipe, base: number, people: number): Recipe {
    if (!Number.isInteger(base) || !Number.isInteger(people) || base < 1 || people < 1 || base > 12 || people > 12) {
      return r
    }
    const formula: boolean = Portions.formula(r)
    const lines: string[] = r.ingredients.map((entry: string): string => formula ?
      Portions.byServing(entry, people, r.name) :
      entry.split('\n').map((line: string): string => Portions.generic(line, people / base)).join('\n'))
    const steps: string[] = r.steps.map((step: string): string => step
      .replace(/份数\s*\*\s*(\d+(?:\.\d+)?)/g, (all: string, n: string): string => Portions.format(Number(n) * people))
      .replace(/(\d+(?:\.\d+)?)\s*(g|克|ml)\s*\*\s*份数/g, (all: string, n: string, unit: string): string =>
        Portions.format(Number(n) * people) + unit))
    return new Recipe(r.id, r.name, r.category, lines, steps, r.imageUrl, r.difficulty, r.cookingTime)
  }
}
