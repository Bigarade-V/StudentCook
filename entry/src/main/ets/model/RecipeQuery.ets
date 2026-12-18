import { Discovery } from './Discovery'
import { Recipe } from './Recipe'
import { IngredientMatcher } from './IngredientMatcher'

/**
 * 单个菜谱的查询结果: 菜谱 + 主食材覆盖率(-1 表示未计算或不可计算) + 缺少的主食材
 */
export class RecipeMatch {
  readonly recipe: Recipe
  readonly coverage: number
  readonly missingMains: string[]

  constructor(recipe: Recipe, coverage: number, missingMains: string[]) {
    this.recipe = recipe
    this.coverage = coverage
    this.missingMains = missingMains
  }
}

/**
 * 筛选条件: 用时 / 难度 / 厨具(多选) / 已有食材
 * timeIndex/difficultyIndex 为 -1 表示不限, 其余值对应 OPTIONS 数组下标
 */
export class RecipeFilter {
  tags: string[] = []
  timeIndex: number = -1
  difficultyIndex: number = -1
  toolSelected: boolean[] = []
  ownedText: string = ''
  maxMissing: number = -1

  hasOwned(): boolean {
    return this.parseOwned().length > 0
  }

  /**
   * 解析用户输入的已有食材: 逗号/顿号/分号/空格/换行分隔
   */
  parseOwned(): string[] {
    return IngredientMatcher.parseOwned(this.ownedText)
  }
}

/**
 * 组合筛选查询: 关键词 + 用时 + 难度 + 厨具 + 已有食材匹配排序
 */
export class RecipeQuery {
  static readonly TIME_OPTIONS: string[] = ['15分钟内', '40分钟内', '40分钟以上']
  static readonly DIFFICULTY_OPTIONS: string[] = ['简单', '中等', '进阶']
  static readonly TOOL_OPTIONS: string[] = ['炒锅', '蒸锅', '汤锅奶锅', '烤箱', '空气炸锅',
    '电饭煲', '微波炉', '高压锅', '搅拌机']
  private static readonly TOOL_KEYWORDS: string[][] = [
    ['炒锅', '平底锅', '不粘锅'], ['蒸锅', '蒸屉', '蒸笼', '蒸架', '蒸盘'],
    ['汤锅', '奶锅', '炖锅', '砂锅', '煮锅'], ['烤箱'],
    ['空气炸锅'], ['电饭煲', '电饭锅'], ['微波炉'], ['高压锅', '压力锅', '电压力锅'],
    ['搅拌机', '料理机', '榨汁机', '破壁机', '搅拌器']
  ]
  private static readonly TOOL_NEGATIONS: string[] = ['没有', '不用', '无需', '不需', '缺少']

  /**
   * 用时分桶: 快手(约5/10/15分钟)=0, 中等(40分钟以内)=1, 较慢(40分钟以上)=2
   */
  static timeBucket(cookingTime: string): number {
    if (cookingTime.includes('以内')) {
      return 1
    }
    if (cookingTime.includes('以上')) {
      return 2
    }
    return 0
  }

  /**
   * 从用料与步骤文本中识别所需厨具 (返回 TOOL_OPTIONS 下标),
   * 被否定的提及不计入 (如 "没有烤箱也可以做" 不视为需要烤箱)
   */
  private static tools: Map<Recipe, number[]> = new Map()
  static detectTools(recipe: Recipe): number[] {
    const cached: number[] | undefined = RecipeQuery.tools.get(recipe)
    if (cached !== undefined) {
      return cached
    }
    const text: string = `${recipe.ingredients.join(' ')} ${recipe.steps.join(' ')}`
    const found: number[] = []
    for (let i = 0; i < RecipeQuery.TOOL_KEYWORDS.length; i++) {
      const keywords: string[] = RecipeQuery.TOOL_KEYWORDS[i]
      for (const k of keywords) {
        if (RecipeQuery.mentionRequires(text, k)) {
          found.push(i)
          break
        }
      }
    }
    RecipeQuery.tools.set(recipe, found)
    return found
  }

  /**
   * 关键词是否出现且该次出现未被否定词修饰
   */
  private static mentionRequires(text: string, keyword: string): boolean {
    let from: number = 0
    while (true) {
      const pos: number = text.indexOf(keyword, from)
      if (pos < 0) {
        return false
      }
      let negated: boolean = false
      for (const n of RecipeQuery.TOOL_NEGATIONS) {
        if (pos >= n.length && text.substring(pos - n.length, pos) === n) {
          negated = true
          break
        }
      }
      if (!negated) {
        return true
      }
      from = pos + keyword.length
    }
  }

  /**
   * 执行查询: 先按关键词/用时/难度/厨具过滤, 再计算覆盖率, 有食材条件时按覆盖率降序排序
   */
  static run(all: Recipe[], keyword: string, filter: RecipeFilter): RecipeMatch[] {
    const words: string[] = Discovery.normalize(keyword.trim()).split(/[\s,，、]+/)
    const owned: string[] = filter.parseOwned().map((item: string): string => IngredientMatcher.normalize(item))
    const selectedTools: number[] = []
    for (let i = 0; i < filter.toolSelected.length && i < RecipeQuery.TOOL_OPTIONS.length; i++) {
      if (filter.toolSelected[i]) {
        selectedTools.push(i)
      }
    }

    const result: RecipeMatch[] = []
    for (const recipe of all) {
      if (!Discovery.matches(recipe, words, filter.tags)) {
        continue
      }
      if (filter.timeIndex >= 0 && (filter.timeIndex === 1 ? RecipeQuery.timeBucket(recipe.cookingTime) > 1 :
        RecipeQuery.timeBucket(recipe.cookingTime) !== filter.timeIndex)) {
        continue
      }
      if (!RecipeQuery.difficultyMatch(recipe.difficulty, filter.difficultyIndex)) {
        continue
      }
      if (selectedTools.length > 0) {
        const detected: number[] = RecipeQuery.detectTools(recipe)
        let toolOk: boolean = true
        for (const t of detected) {
          if (selectedTools.indexOf(t) < 0) {
            toolOk = false
            break
          }
        }
        if (!toolOk) {
          continue
        }
      }
      let coverage: number = -1
      let missing: string[] = []
      if (owned.length > 0) {
        const names: string[] = IngredientMatcher.mainIngredientNames(recipe)
        missing = IngredientMatcher.missingNormalized(recipe, owned)
        coverage = names.length === 0 ? -1 : (names.length - missing.length) / names.length
        if (coverage <= 0 || (filter.maxMissing >= 0 && missing.length > filter.maxMissing)) {
          continue
        }
      }
      result.push(new RecipeMatch(recipe, coverage, missing))
    }

    if (owned.length > 0) {
      result.sort((a: RecipeMatch, b: RecipeMatch): number => {
        if (a.coverage !== b.coverage) {
          return b.coverage - a.coverage
        }
        const extra: number = IngredientMatcher.mainIngredientNames(b.recipe).length -
          IngredientMatcher.mainIngredientNames(a.recipe).length
        return extra || a.recipe.difficulty - b.recipe.difficulty
      })
    }
    return result
  }

  private static difficultyMatch(difficulty: number, index: number): boolean {
    if (index < 0) {
      return true
    }
    if (index === 0) {
      return difficulty <= 2
    }
    if (index === 1) {
      return difficulty === 3
    }
    return difficulty >= 4
  }
}
