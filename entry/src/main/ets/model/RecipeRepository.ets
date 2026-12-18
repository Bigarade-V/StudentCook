import { Discovery } from './Discovery'
import { Recipe } from './Recipe'
import { RecipeFilter, RecipeMatch, RecipeQuery } from './RecipeQuery'
import recipesRaw from '../data/recipes.json'

export class RecipeRepository {
  private static instance: RecipeRepository | null = null
  private recipes: Recipe[] = []
  private byId: Map<string, Recipe> = new Map()

  private constructor() {
    for (let i = 0; i < recipesRaw.length; i++) {
      const item = recipesRaw[i]
      const recipe: Recipe = new Recipe(item.id, item.name, item.category, item.ingredients,
        item.steps, item.imageUrl, item.difficulty, item.cookingTime)
      this.byId.set(recipe.id, recipe)
      this.recipes.push(recipe)
    }
    Discovery.index(this.recipes)
  }

  static getInstance(): RecipeRepository {
    if (RecipeRepository.instance === null) {
      RecipeRepository.instance = new RecipeRepository()
    }
    return RecipeRepository.instance
  }

  getAll(): Recipe[] {
    return this.recipes
  }

  getById(id: string): Recipe | null {
    return this.byId.get(id) ?? null
  }

  /**
   * 组合筛选查询: 关键词 + 用时/难度/厨具条件 + 已有食材覆盖率匹配
   */
  query(keyword: string, filter: RecipeFilter): RecipeMatch[] {
    return RecipeQuery.run(this.recipes, keyword, filter)
  }
}
