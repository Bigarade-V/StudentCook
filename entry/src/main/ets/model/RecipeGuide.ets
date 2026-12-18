import { Recipe } from './Recipe'

export class RecipeGuide {
  static difficulty(value: number): string {
    return value <= 2 ? '简单' : value === 3 ? '中等' : '进阶'
  }

  static durationRank(time: string): number {
    if (time.includes('以上')) {
      return 41
    }
    if (time.includes('以内')) {
      return 40
    }
    return Number(time.replace(/[^0-9]/g, '')) || 42
  }

  static sorted(dishes: Recipe[], order: number): Recipe[] {
    const result: Recipe[] = dishes.slice()
    if (order === 1) {
      result.sort((a: Recipe, b: Recipe): number =>
        RecipeGuide.durationRank(a.cookingTime) - RecipeGuide.durationRank(b.cookingTime))
    } else if (order === 2) {
      result.sort((a: Recipe, b: Recipe): number => a.difficulty - b.difficulty)
    }
    return result
  }

  static toggle(flags: boolean[], index: number): boolean[] {
    const result: boolean[] = flags.slice()
    if (index >= 0 && index < flags.length) {
      result[index] = !result[index]
    }
    return result
  }

  static remaining(items: string[], ready: boolean[]): string[] {
    return items.filter((item: string, index: number): boolean => !ready[index])
  }

  static timer(seconds: number): string {
    const h: number = Math.floor(seconds / 3600)
    const m: number = Math.floor(seconds / 60) % 60
    const s: number = seconds % 60
    return (h === 0 ? '' : h + ':') + (m < 10 ? '0' : '') + m + ':' + (s < 10 ? '0' : '') + s
  }

  static displayLine(line: string): string {
    return line.replace(/\s*[=＝]\s*/g, '  ').replace(/\s*\*\s*/g, ' × ')
  }
}
