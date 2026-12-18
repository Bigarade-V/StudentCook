import { Recipe } from './Recipe'
import tagRows from '../data/recipeTags.json'

// The first group is the original category. The remaining groups follow recipeTags.json.
export class Discovery {
  static readonly dimensions: string[] = ['菜品', '菜系', '场景', '口味', '食材', '做法']
  private static groups: Map<string, string[][]> = new Map()
  private static byTag: Map<string, Recipe[]> = new Map()
  private static options: string[][] = [[], [], [], [], [], []]
  private static searchText: Map<string, string> = new Map()

  static normalize(value: string): string {
    return value.toLowerCase().replace(/番茄/g, '西红柿').replace(/马铃薯/g, '土豆')
      .replace(/洋芋/g, '土豆').replace(/西兰花/g, '西蓝花').replace(/包心菜|卷心菜/g, '包菜')
  }

  static index(recipes: Recipe[]): void {
    if (Discovery.groups.size > 0) {
      return
    }
    for (const row of tagRows) {
      Discovery.groups.set(row.id, row.groups)
    }
    for (const recipe of recipes) {
      const groups: string[][] = [[recipe.category], ...(Discovery.groups.get(recipe.id) ?? [])]
      Discovery.groups.set(recipe.id, groups)
      let keywords: string = recipe.name
      for (let i = 0; i < groups.length; i++) {
        for (const tag of groups[i]) {
          let list: Recipe[] | undefined = Discovery.byTag.get(tag)
          if (list === undefined) {
            list = []
            Discovery.byTag.set(tag, list)
            Discovery.options[i].push(tag)
          }
          list.push(recipe)
          keywords += ' ' + tag
        }
      }
      Discovery.searchText.set(recipe.id, Discovery.normalize(keywords))
    }
    for (let i = 1; i < Discovery.options.length; i++) {
      Discovery.options[i].sort((a: string, b: string): number =>
        Discovery.recipes(b).length - Discovery.recipes(a).length)
    }
  }

  static optionsFor(index: number): string[] {
    return Discovery.options[index] ?? []
  }

  static dimensionOf(tag: string): number {
    return Discovery.options.findIndex((items: string[]): boolean => items.includes(tag))
  }

  static recipes(tag: string): Recipe[] {
    return Discovery.byTag.get(tag) ?? []
  }

  static tags(id: string): string[] {
    const groups: string[][] = Discovery.groups.get(id) ?? []
    let result: string[] = []
    for (let i = 1; i < groups.length; i++) {
      result = result.concat(groups[i])
    }
    return result
  }

  // Interleave categories only on the unfiltered home feed.
  static browse(recipes: Recipe[]): Recipe[] {
    const lanes: Map<string, Recipe[]> = new Map()
    for (const name of ['素菜', '荤菜', '主食', '水产', '早餐', '汤类', '甜品', '饮品', '调料', '半成品']) {
      lanes.set(name, [])
    }
    for (const dish of recipes) {
      let lane: Recipe[] | undefined = lanes.get(dish.category)
      if (lane === undefined) {
        lane = []
        lanes.set(dish.category, lane)
      }
      if (['西红柿炒鸡蛋', '宫保鸡丁', '蛋炒饭', '清蒸鲈鱼', '柠檬水'].includes(dish.name)) {
        lane.unshift(dish)
      } else {
        lane.push(dish)
      }
    }
    const result: Recipe[] = []
    for (let i = 0; result.length < recipes.length; i++) {
      lanes.forEach((items: Recipe[]) => {
        if (items.length > i) {
          result.push(items[i])
        }
      })
    }
    return result
  }

  static caption(id: string): string {
    const groups: string[][] = Discovery.groups.get(id) ?? []
    const style: string = groups[1]?.[0] ?? groups[0]?.[0] ?? ''
    const taste: string = groups[3]?.[0] ?? ''
    return taste === '' ? style : style + ' · ' + taste
  }

  static matches(recipe: Recipe, words: string[], selected: string[]): boolean {
    const text: string = Discovery.searchText.get(recipe.id) ?? Discovery.normalize(recipe.name)
    for (const word of words) {
      if (!text.includes(word)) {
        return false
      }
    }
    const groups: string[][] = Discovery.groups.get(recipe.id) ?? []
    for (let i = 0; i < selected.length; i++) {
      if (selected[i] && !groups[i]?.includes(selected[i])) {
        return false
      }
    }
    return true
  }

  static readonly preferences: string[] = ['随心搭配', '15分钟快手', '新手入门', '一人食', '清淡', '香辣', '下饭菜', '家常风味']

  // Daily rotation through a ranked shortlist. Rank each meal separately so that
  // a preference with no breakfast matches still yields a complete menu.
  static menu(date: Date, round: number, favorites: string[], preference: string = '',
    planned: string[] = []): Recipe[] {
    const day: number = Math.floor(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()) / 86400000)
    const weights: Map<string, number> = new Map()
    for (const id of favorites) {
      const groups: string[][] = Discovery.groups.get(id) ?? []
      for (const i of [1, 3, 4]) {
        for (const tag of groups[i] ?? []) {
          weights.set(tag, (weights.get(tag) ?? 0) + 1)
        }
      }
    }
    const pools: Recipe[][] = [Discovery.recipes('早餐'), Discovery.recipes('主食'),
      Discovery.recipes('素菜').concat(Discovery.recipes('荤菜'), Discovery.recipes('水产'))]
    const menu: Recipe[] = []
    for (let slot = 0; slot < pools.length; slot++) {
      const pool: Recipe[] = pools[slot].filter((r: Recipe): boolean => r.steps.length > 0 &&
        (r.difficulty <= 3 || planned.includes(r.id)) && !['披萨饼皮', '煮锅蒸米饭', '电饭煲蒸米饭', '番茄红酱'].includes(r.name))
      if (pool.length === 0) { continue }
      const scores: Map<string, number> = new Map()
      const offset: number = (day + slot * 7) % pool.length
      const ranked: Recipe[] = pool.slice(offset).concat(pool.slice(0, offset))
      for (const dish of ranked) {
        const tags: string[] = Discovery.tags(dish.id)
        let score: number = planned.includes(dish.id) ? 60 : 0
        if (tags.includes(preference)) { score += 100 }
        for (const tag of tags) {
          score += Math.min(weights.get(tag) ?? 0, 4)
        }
        scores.set(dish.id, score)
      }
      ranked.sort((a: Recipe, b: Recipe): number => (scores.get(b.id) ?? 0) - (scores.get(a.id) ?? 0))
      const preferred: Recipe[] = ranked.filter((r: Recipe): boolean => (scores.get(r.id) ?? 0) >= 100)
      const candidates: Recipe[] = preferred.length > 1 ? preferred : ranked
      const head: number = Math.min(5, candidates.length)
      const start: number = preference && preferred.length === 1 ? 0 :
        (scores.get(candidates[0].id) ?? 0) >= 60 && planned.includes(candidates[0].id) ? 0 : day % head
      menu.push(candidates[(start + round) % candidates.length])
    }
    return menu
  }
}
