import { Recipe } from '../model/Recipe'
import { RecipeRepository } from '../model/RecipeRepository'
import { HistoryEntry } from '../model/HistoryStore'
import { RecipeImage } from '../components/RecipeImage'

const COLOR_PRIMARY: string = '#F4511E'

@Builder
export function HistoryPageBuilder() {
  HistoryPage()
}

/**
 * 浏览历史行数据: 菜谱 + 浏览时间
 */
class HistoryRow {
  readonly recipe: Recipe
  readonly visitedAt: number

  constructor(recipe: Recipe, visitedAt: number) {
    this.recipe = recipe
    this.visitedAt = visitedAt
  }
}

/**
 * 浏览历史页: 最近浏览的菜谱列表 (最多 50 条), 点击可再次进入详情
 */
@Component
struct HistoryPage {
  @StorageProp('historyEntries') @Watch('onHistoryChanged') historyEntries: HistoryEntry[] = []
  @State rows: HistoryRow[] = []
  private repo: RecipeRepository = RecipeRepository.getInstance()
  private pathStack: NavPathStack = new NavPathStack()

  aboutToAppear(): void {
    this.refresh()
  }

  onHistoryChanged(): void {
    this.refresh()
  }

  private refresh(): void {
    const list: HistoryRow[] = []
    for (const e of this.historyEntries) {
      const r: Recipe | null = this.repo.getById(e.recipeId)
      if (r !== null) {
        list.push(new HistoryRow(r, e.visitedAt))
      }
    }
    this.rows = list
  }

  /**
   * MM-dd HH:mm 格式化浏览时间
   */
  private formatVisited(ts: number): string {
    const d: Date = new Date(ts)
    const month: number = d.getMonth() + 1
    const day: number = d.getDate()
    const hour: number = d.getHours()
    const minute: number = d.getMinutes()
    const mm: string = month < 10 ? `0${month}` : `${month}`
    const dd: string = day < 10 ? `0${day}` : `${day}`
    const hh: string = hour < 10 ? `0${hour}` : `${hour}`
    const mi: string = minute < 10 ? `0${minute}` : `${minute}`
    return `${mm}-${dd} ${hh}:${mi}`
  }

  build() {
    NavDestination() {
      if (this.rows.length === 0) {
        Column({ space: 8 }) {
          Text('暂无浏览记录')
            .fontSize(15)
            .fontColor('#86909C')
          Text('浏览过的菜谱会显示在这里')
            .fontSize(12)
            .fontColor('#A9AEB8')
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
      } else {
        List({ space: 10 }) {
          ForEach(this.rows, (row: HistoryRow) => {
            ListItem() {
              Row({ space: 10 }) {
                RecipeImage({
                  imageUrl: row.recipe.imageUrl,
                  label: row.recipe.name,
                  category: row.recipe.category,
                  imgWidth: 64,
                  imgHeight: 64,
                  radius: 8
                })
                Column({ space: 4 }) {
                  Text(row.recipe.name)
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor('#1F2329')
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(`浏览于 ${this.formatVisited(row.visitedAt)}`)
                    .fontSize(12)
                    .fontColor('#A9AEB8')
                  Row({ space: 8 }) {
                    Text(Recipe.stars(row.recipe.difficulty))
                      .fontSize(12)
                      .fontColor(COLOR_PRIMARY)
                    Text(row.recipe.cookingTime)
                      .fontSize(12)
                      .fontColor('#86909C')
                  }
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
              }
              .width('100%')
              .padding(12)
              .backgroundColor(Color.White)
              .borderRadius(12)
              .onClick(() => {
                this.pathStack.pushPathByName('DetailPage', row.recipe.id)
              })
            }
          }, (row: HistoryRow) => `${row.recipe.id}-${row.visitedAt}`)
        }
        .width('100%')
        .height('100%')
        .padding({ left: 12, right: 12, top: 12 })
        .scrollBar(BarState.Off)
      }
    }
    .title('浏览历史')
    .backgroundColor('#F5F6F8')
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
    })
  }
}
