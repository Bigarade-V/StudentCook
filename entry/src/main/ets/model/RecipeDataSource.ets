import { Recipe } from './Recipe'

/**
 * WaterFlow + LazyForEach 懒加载数据源, 实现 IDataSource 接口
 */
export class RecipeDataSource implements IDataSource {
  private listeners: DataChangeListener[] = []
  private recipes: Recipe[] = []

  constructor(recipes: Recipe[]) {
    this.recipes = recipes
  }

  totalCount(): number {
    return this.recipes.length
  }

  getData(index: number): Recipe {
    return this.recipes[index]
  }

  registerDataChangeListener(listener: DataChangeListener): void {
    if (this.listeners.indexOf(listener) < 0) {
      this.listeners.push(listener)
    }
  }

  unregisterDataChangeListener(listener: DataChangeListener): void {
    const pos: number = this.listeners.indexOf(listener)
    if (pos >= 0) {
      this.listeners.splice(pos, 1)
    }
  }

  /**
   * 整体刷新数据 (搜索过滤), 通知 LazyForEach 重载
   */
  update(recipes: Recipe[]): void {
    this.recipes = recipes
    this.reload()
  }

  protected reload(): void {
    for (const listener of this.listeners) {
      listener.onDataReloaded()
    }
  }
}

// Let the menu and the responsive recipe grid share one scrolling List.
export class RecipeRowSource extends RecipeDataSource {
  private columns: number = 2

  static columnsFor(width: number): number {
    if (width < 340) { return 1 }
    if (width < 600) { return 2 }
    return width < 840 ? 3 : 4
  }

  setColumns(count: number): void {
    if (count === this.columns || !Number.isInteger(count) || count < 1 || count > 4) { return }
    this.columns = count
    this.reload()
  }

  totalCount(): number {
    return Math.ceil(super.totalCount() / this.columns)
  }

  getData(index: number): Recipe {
    return this.at(index, 0)
  }

  rightAt(index: number): Recipe {
    return this.at(index, 1)
  }

  at(row: number, column: number): Recipe {
    return super.getData(row * this.columns + column)
  }
}
