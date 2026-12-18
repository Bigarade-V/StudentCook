import { Discovery } from '../model/Discovery'
import { Recipe } from '../model/Recipe'
import { RecipeGuide } from '../model/RecipeGuide'
import { RecipeRepository } from '../model/RecipeRepository'
import { FavoritesStore } from '../model/FavoritesStore'
import { RecipeImage } from '../components/RecipeImage'

const PRIMARY: string = '#C4431D'
const INK: string = '#362419'

@Builder
export function FavoritesPageBuilder() {
  FavoritesPage()
}

@Component
struct FavoritesPage {
  @StorageProp('favoriteIds') @Watch('refresh') favoriteIds: string[] = []
  @StorageProp('plannedIds') @Watch('refresh') planned: string[] = []
  @State favRecipes: Recipe[] = []
  @State keyword: string = ''
  @State order: number = 0
  @State plannedOnly: boolean = false
  @State editing: boolean = false
  @State selected: string[] = []
  private repo: RecipeRepository = RecipeRepository.getInstance()
  private pathStack: NavPathStack = new NavPathStack()
  private list: Scroller = new Scroller()

  aboutToAppear(): void {
    this.refresh()
  }

  refresh(): void {
    const words: string[] = Discovery.normalize(this.keyword.trim()).split(/[\s,，、]+/)
    const matches: Recipe[] = []
    for (const id of this.favoriteIds.slice().reverse()) {
      const dish: Recipe | null = this.repo.getById(id)
      if (dish && (!this.plannedOnly || this.planned.includes(id)) && Discovery.matches(dish, words, [])) {
        matches.push(dish)
      }
    }
    this.favRecipes = RecipeGuide.sorted(matches, this.order)
    this.selected = []
    if (this.editing && !matches.length) { this.editing = false }
  }

  private remove(ids: string[]): void {
    this.getUIContext().showAlertDialog({
      title: '取消收藏？',
      message: '将从收藏和「想做」中移除选中的 ' + ids.length + ' 道菜，菜谱仍可从首页找到。',
      primaryButton: { value: '保留', action: () => {} },
      secondaryButton: { value: '移除', fontColor: PRIMARY, action: () => {
        FavoritesStore.peek()?.removeMany(ids)
        this.editing = false
      }}
    })
  }

  private plan(ids: string[], add: boolean): void {
    FavoritesStore.peek()?.plan(ids, add)
    this.editing = false
    this.selected = []
  }

  @Builder
  dishRow(dish: Recipe) {
    Row({ space: 10 }) {
      if (this.editing) {
        SymbolGlyph(this.selected.includes(dish.id) ? $r('sys.symbol.checkmark_circle_fill') : $r('sys.symbol.circle'))
          .fontSize(22).fontColor([this.selected.includes(dish.id) ? PRIMARY : '#A68E7C'])
      }
      RecipeImage({ imageUrl: dish.imageUrl, label: dish.name, category: dish.category,
        imgWidth: 84, imgHeight: 82, radius: 12 })
      Column({ space: 6 }) {
        Text(dish.name).fontSize(16).fontColor(INK).fontWeight(FontWeight.Bold).maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(Discovery.caption(dish.id)).fontSize(12).fontColor(PRIMARY).maxLines(1)
        Text(dish.cookingTime + ' · ' + RecipeGuide.difficulty(dish.difficulty))
          .fontSize(12).fontColor('#756051').maxLines(1)
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      if (!this.editing) {
        Column({ space: 4 }) {
          SymbolGlyph(this.planned.includes(dish.id) ? $r('sys.symbol.bookmark_fill') : $r('sys.symbol.bookmark'))
            .fontSize(18).fontColor([this.planned.includes(dish.id) ? PRIMARY : '#78614F'])
          Text(this.planned.includes(dish.id) ? '已标记' : '想做').fontSize(11)
            .fontColor(this.planned.includes(dish.id) ? PRIMARY : '#78614F')
        }.width(42).height(52).justifyContent(FlexAlign.Center)
        .onClick(() => { this.plan([dish.id], !this.planned.includes(dish.id)) })
      }
    }.width('100%').padding(10).borderRadius(17).backgroundColor(Color.White)
    .onClick(() => {
      if (this.editing) {
        this.selected = this.selected.includes(dish.id) ? this.selected.filter((id: string): boolean =>
          id !== dish.id) : this.selected.concat(dish.id)
      } else {
        this.pathStack.pushPathByName('DetailPage', dish.id)
      }
    })
  }

  build() {
    NavDestination() {
      Column({ space: 10 }) {
        Row({ space: 20 }) {
          ForEach(['全部', '想做'], (name: string, i: number) => {
            Text(name + ' ' + (i === 0 ? this.favoriteIds.length : this.planned.length))
              .fontSize(18).fontWeight(FontWeight.Bold).height(40)
              .fontColor(this.plannedOnly === (i === 1) ? PRIMARY : '#766254')
              .onClick(() => {
                this.plannedOnly = i === 1
                this.refresh()
              })
          }, (name: string) => name)
          Blank()
          Text(this.editing ? '完成' : '管理').fontColor(PRIMARY).fontSize(15).height(40)
            .enabled(this.favRecipes.length > 0).onClick(() => {
              this.selected = []
              this.editing = !this.editing
            })
        }.width('100%')
        TextInput({ text: this.keyword, placeholder: '搜索收藏的菜名或标签' })
          .height(44).fontSize(15).backgroundColor(Color.White).width('100%')
          .onChange((value: string) => {
            this.keyword = value
            this.refresh()
          })
        Row({ space: 15 }) {
          ForEach(['最近收藏', '用时短', '简单优先'], (label: string, i: number) => {
            Text(label).height(36).fontSize(13).fontColor(i === this.order ? PRIMARY : '#756155')
              .fontWeight(i === this.order ? FontWeight.Bold : FontWeight.Normal)
              .onClick(() => {
                this.order = i
                this.refresh()
                this.list.scrollEdge(Edge.Top)
              })
          }, (label: string) => label)
          Blank()
          if (this.editing) {
            Text(this.selected.length === this.favRecipes.length ? '取消全选' : '全选')
              .height(36).fontSize(14).fontColor(PRIMARY).onClick(() => {
                this.selected = this.selected.length === this.favRecipes.length ? [] :
                  this.favRecipes.map((item: Recipe): string => item.id)
              })
          }
        }.width('100%')
        if (this.favRecipes.length > 0) {
          List({ space: 10, scroller: this.list }) {
            ForEach(this.favRecipes, (dish: Recipe) => {
              ListItem() { this.dishRow(dish) }
            }, (dish: Recipe) => dish.id)
          }.width('100%').layoutWeight(1).contentEndOffset(14)
        } else {
          Column({ space: 12 }) {
            SymbolGlyph($r('sys.symbol.bookmark')).fontSize(36).fontColor(['#B3947A'])
            Text(this.keyword ? '没有匹配的收藏' : this.plannedOnly ? '还没有标记想做的菜' : '暂无收藏')
              .fontSize(17).fontWeight(FontWeight.Bold).fontColor(INK)
            Text(this.keyword ? '换个菜名或标签试试' : this.plannedOnly ?
              '在全部收藏中轻点「想做」，今日三餐会优先参考' : '轻点菜谱上的爱心，就能收藏到这里')
              .fontSize(13).fontColor('#756051').textAlign(TextAlign.Center)
          }.layoutWeight(1).width('100%').justifyContent(FlexAlign.Center)
        }
        if (this.editing) {
          Row({ space: 10 }) {
            Button('取消收藏').height(46).layoutWeight(1).backgroundColor('#F3E5DB').fontColor(PRIMARY)
              .enabled(this.selected.length > 0).onClick(() => { this.remove(this.selected.slice()) })
            Button((this.plannedOnly ? '移出想做' : '加入想做') + ' (' + this.selected.length + ')')
              .height(46).layoutWeight(1.3).backgroundColor(PRIMARY).enabled(this.selected.length > 0)
              .onClick(() => { this.plan(this.selected.slice(), !this.plannedOnly) })
          }.width('100%').padding({ bottom: 10 })
        }
      }.height('100%').width('100%').padding({ left: 15, right: 15 })
      .linearGradient({ direction: GradientDirection.Bottom, colors: [['#FFF1DE', 0], ['#FBF8F4', 0.32]] })
    }
    .title('我的收藏')
    .backgroundColor('#FFF1DE')
    .onReady((ctx: NavDestinationContext) => { this.pathStack = ctx.pathStack })
  }
}
