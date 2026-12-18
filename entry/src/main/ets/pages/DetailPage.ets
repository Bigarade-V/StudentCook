import { CookingRequest, Portions } from '../model/Portions'
import { CookingSessionStore, CookingSession } from '../model/CookingSessionStore'
import { IngredientMatcher } from '../model/IngredientMatcher'
import { Discovery } from '../model/Discovery'
import { Recipe } from '../model/Recipe'
import { RecipeGuide } from '../model/RecipeGuide'
import { RecipeRepository } from '../model/RecipeRepository'
import { FavoritesStore } from '../model/FavoritesStore'
import { HistoryStore } from '../model/HistoryStore'
import { ShoppingListStore } from '../model/ShoppingListStore'
import { RecipeImage } from '../components/RecipeImage'

const PRIMARY: string = '#C4431D'
const INK: string = '#362419'

@Builder
export function DetailPageBuilder() {
  DetailPage()
}

@Component
struct DetailPage {
  @State recipe: Recipe = new Recipe('', '', '', [], [], '', 0, '')
  @State ready: boolean[] = []
  @State showingSteps: boolean = false
  @State added: boolean = false
  @StorageProp('favoriteIds') favoriteIds: string[] = []
  @StorageProp('cookingRecipeId') activeId: string = ''
  private repo: RecipeRepository = RecipeRepository.getInstance()
  private pathStack: NavPathStack = new NavPathStack()

  private source: Recipe = new Recipe('', '', '', [], [], '', 0, '')
  @State base: number = 0
  @State people: number = 0
  @State draftBase: number = 0
  @State draftPeople: number = 0
  @State portionSheet: boolean = false
  @State scalable: boolean = false
  @State prefilled: boolean = false

  private openPortions(): void {
    this.draftBase = this.base || Portions.base(this.source)
    this.draftPeople = this.people || 2
    this.portionSheet = true
  }

  private applyPortions(base: number, target: number): void {
    this.base = base
    this.people = target
    this.recipe = Portions.adjust(this.source, base, target)
    this.portionSheet = false
  }

  @Builder
  picker(label: string, original: boolean) {
    Row({ space: 12 }) {
      Text(label).fontSize(16).fontWeight(FontWeight.Medium).fontColor(INK).layoutWeight(1)
      Button('−').fontColor(PRIMARY).backgroundColor('#FFE9D9').width(42).height(42).fontSize(24)
        .enabled((original ? this.draftBase : this.draftPeople) > 1)
        .onClick(() => {
          if (original) { this.draftBase-- } else { this.draftPeople-- }
        })
      Text(original && !this.draftBase ? '待选' : (original ? this.draftBase : this.draftPeople) + ' 人')
        .width(52).fontSize(17).fontWeight(FontWeight.Bold).textAlign(TextAlign.Center).fontColor(INK)
      Button('+').fontColor(PRIMARY).backgroundColor('#FFE9D9').width(42).height(42).fontSize(22)
        .enabled((original ? this.draftBase : this.draftPeople) < 12)
        .onClick(() => {
          if (original) { this.draftBase++ } else { this.draftPeople++ }
        })
    }.width('100%')
  }

  @Builder
  portions() {
    Scroll() {
      Column({ space: 18 }) {
        Text('按人数换算').fontSize(21).fontColor(INK).fontWeight(FontWeight.Bold).width('100%')
        if (!Portions.formula(this.source)) {
          this.picker('原方人数', true)
        }
        this.picker('就餐人数', false)
        Text(Portions.formula(this.source) ? '按原方每人用量或份数公式计算，暂按每人一份。固定用量不变。' :
          '请确认原方可供几人食用。只换算明确的用料，未标明数量或含复杂说明的条目保留原文。')
          .fontSize(14).lineHeight(22).fontColor('#715B4C').width('100%')
        Text('做法中的固定用量、火候和时长沿用原方。已加入清单的数量不会自动变更。')
          .fontSize(13).lineHeight(20).fontColor('#805E43').width('100%')
        Row({ space: 12 }) {
          Button('恢复原方').height(46).layoutWeight(1).fontSize(15).backgroundColor('#F3EAE0').fontColor(INK)
            .onClick(() => { this.applyPortions(0, 0) })
          Button('确认换算').height(46).layoutWeight(1.35).fontSize(16).backgroundColor(PRIMARY)
            .enabled(this.draftBase > 0).onClick(() => { this.applyPortions(this.draftBase, this.draftPeople) })
        }.width('100%')
      }.padding(20).width('100%')
    }.height('100%').width('100%').align(Alignment.Top)
  }

  private start(): void {
    if (!this.activeId || this.activeId === this.recipe.id) {
      this.pathStack.pushPathByName('CookingPage', new CookingRequest(this.recipe.id, this.base, this.people))
      return
    }
    const current: Recipe | null = this.repo.getById(this.activeId)
    this.getUIContext().showAlertDialog({
      title: '切换正在做的菜？',
      message: '开始做「' + this.recipe.name + '」会替换「' + (current?.name ?? '上一道菜') + '」的计时和步骤进度。',
      primaryButton: { value: '保留进度', action: () => {} },
      secondaryButton: { value: '切换菜谱', fontColor: PRIMARY, action: () => {
        this.pathStack.pushPathByName('CookingPage', new CookingRequest(this.recipe.id, this.base, this.people))
      }}
    })
  }

  private shop(): void {
    if (this.added) {
      this.pathStack.pushPathByName('ShoppingListPage', null)
      return
    }
    const items: string[] = RecipeGuide.remaining(this.recipe.ingredients, this.ready)
    const count: number = ShoppingListStore.peek()?.addIngredients(this.recipe.name, items) ?? 0
    this.added = count > 0
    const message: string = count > 0 ? '已加入 ' + count + ' 项用料' +
      (count < items.length ? '，已略过水或无法识别的条目' : '') : '没有可加入的用料'
    try {
      this.getUIContext().getPromptAction().showToast({ message: message })
    } catch {
      // The page may have left the foreground after the items were saved.
      console.warn('Shopping list feedback unavailable')
    }
  }

  @Builder
  cover() {
    Stack({ alignContent: Alignment.BottomStart }) {
      RecipeImage({ imageUrl: this.recipe.imageUrl, label: this.recipe.name,
        category: this.recipe.category, imgHeight: 210 })
      Column({ space: 8 }) {
        Text(this.recipe.name).fontSize(25).fontWeight(FontWeight.Bold).fontColor(Color.White)
          .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        Row({ space: 6 }) {
          SymbolGlyph($r('sys.symbol.clock')).fontSize(15).fontColor(['#FFFFFF'])
          Text(this.recipe.cookingTime + '   ·   ' + RecipeGuide.difficulty(this.recipe.difficulty) +
            '   ·   ' + this.recipe.steps.length + ' 步').fontSize(14).fontColor(Color.White)
        }
      }.height(210).width('100%').padding(16)
      .linearGradient({ direction: GradientDirection.Bottom, colors: [['#001A0C04', 0.3], ['#DE170A02', 1]] })
      .justifyContent(FlexAlign.End).alignItems(HorizontalAlign.Start)
    }.width('100%').borderRadius(20).clip(true)
    Flex({ wrap: FlexWrap.Wrap }) {
      ForEach([this.recipe.category].concat(Discovery.tags(this.recipe.id)), (tag: string) => {
        Text(tag).fontSize(13).fontWeight(FontWeight.Medium)
          .fontColor(Discovery.dimensionOf(tag) <= 1 ? '#A33C19' : '#346046')
          .padding({ left: 11, right: 11, top: 7, bottom: 7 })
          .backgroundColor(Discovery.dimensionOf(tag) <= 1 ? '#FFE6D4' : '#E6F0E7')
          .borderRadius(16).margin({ right: 7, bottom: 7 })
          .onClick(() => { this.pathStack.pushPathByName('CategoryPage', tag) })
      }, (tag: string) => tag)
    }.width('100%').margin({ top: 13 })
  }

  @Builder
  tab(label: string, steps: boolean) {
    Column({ space: 6 }) {
      Text(label).fontSize(17).fontWeight(FontWeight.Bold)
        .fontColor(this.showingSteps === steps ? PRIMARY : '#746154')
      Divider().width(26).strokeWidth(3).lineCap(LineCapStyle.Round)
        .color(this.showingSteps === steps ? PRIMARY : Color.Transparent)
    }.height(50).justifyContent(FlexAlign.Center).onClick(() => { this.showingSteps = steps })
  }

  @Builder
  ingredients() {
    Column() {
      Row() {
        Text(this.prefilled ? '已按名称勾选，请核对数量' : '勾选已有食材').fontSize(13).fontColor('#73604F')
        Blank()
        Text('已备 ' + this.ready.filter((v: boolean): boolean => v).length + ' / ' + this.ready.length)
          .fontSize(13).fontWeight(FontWeight.Medium).fontColor('#306349')
      }.width('100%').height(38)
      ForEach(this.recipe.ingredients, (line: string, i: number) => {
        Divider().color('#F1E8E0')
        Row({ space: 11 }) {
          SymbolGlyph(this.ready[i] ? $r('sys.symbol.checkmark_circle_fill') : $r('sys.symbol.circle'))
            .fontSize(21).fontColor([this.ready[i] ? '#307453' : '#AC9583'])
          Text(RecipeGuide.displayLine(line) + (this.people > 0 && this.people !== this.base && this.source.ingredients[i] === line ? '  · 原量' : '')).fontSize(15).lineHeight(23).layoutWeight(1)
            .fontColor(this.ready[i] ? '#647668' : INK)
            .decoration({ type: this.ready[i] ? TextDecorationType.LineThrough : TextDecorationType.None })
        }.width('100%').padding({ top: 12, bottom: 12 })
        .accessibilityText((this.ready[i] ? '已备 ' : '未备 ') + line)
        .onClick(() => { this.ready = RecipeGuide.toggle(this.ready, i) })
      }, (line: string, i: number) => i.toString() + '-' + line)
    }.padding({ left: 15, right: 15, top: 4, bottom: 6 }).width('100%')
    .borderRadius(18).backgroundColor(Color.White)
  }

  @Builder
  instructions() {
    Column({ space: 10 }) {
      ForEach(this.recipe.steps, (line: string, i: number) => {
        Row({ space: 12 }) {
          Text((i + 1).toString()).width(26).height(26).fontSize(14).fontWeight(FontWeight.Bold)
            .textAlign(TextAlign.Center).borderRadius(13).backgroundColor('#FFE9D9').fontColor(PRIMARY)
          Text(RecipeGuide.displayLine(line)).layoutWeight(1).fontSize(16).lineHeight(26).fontColor(INK)
        }.width('100%').alignItems(VerticalAlign.Top).padding(15).backgroundColor(Color.White).borderRadius(16)
      }, (line: string, i: number) => i.toString() + '-' + line)
    }.width('100%')
  }

  @Builder
  actions() {
    Row({ space: 10 }) {
      Column({ space: 3 }) {
        SymbolGlyph(this.favoriteIds.includes(this.recipe.id) ? $r('sys.symbol.heart_fill') : $r('sys.symbol.heart'))
          .fontSize(21).fontColor([this.favoriteIds.includes(this.recipe.id) ? PRIMARY : '#6F5345'])
        Text(this.favoriteIds.includes(this.recipe.id) ? '已收藏' : '收藏').fontSize(12).fontColor('#674838')
      }.width(48).height(48).justifyContent(FlexAlign.Center)
      .onClick(() => { FavoritesStore.peek()?.toggle(this.recipe.id) })
      Button(this.added ? '查看清单' : this.ready.every((v: boolean): boolean => v) ? '已备齐' :
        this.ready.some((v: boolean): boolean => v) ? '添加缺料' : '加入清单')
        .backgroundColor('#FFE9D9').fontColor('#A83B14').fontSize(14).layoutWeight(1).height(46)
        .enabled(this.added || this.ready.some((v: boolean): boolean => !v))
        .onClick(() => { this.shop() })
      Button(this.activeId === this.recipe.id ? '继续烹饪' : '开始烹饪')
        .fontSize(16).fontWeight(FontWeight.Bold).height(46).layoutWeight(1.15)
        .backgroundColor(PRIMARY).fontColor(Color.White)
        .enabled(this.recipe.steps.length > 0).onClick(() => { this.start() })
    }.width('100%').padding({ left: 12, right: 15, top: 9, bottom: 9 }).backgroundColor(Color.White)
    .border({ width: { top: 0.5 }, color: '#F0E3D9' })
  }

  build() {
    NavDestination() {
      if (this.recipe.id !== '') {
        Column() {
          Scroll() {
            Column() {
              this.cover()
              Row({ space: 14 }) {
                this.tab('用料 ' + this.recipe.ingredients.length, false)
                this.tab('步骤 ' + this.recipe.steps.length, true)
                Blank()
                Row({ space: 3 }) {
                  Text(!this.scalable ? '原方用量' : this.people > 0 ? this.people + ' 人份' : '人数换算')
                    .fontSize(14).fontWeight(FontWeight.Medium).fontColor(PRIMARY)
                  if (this.scalable) {
                    SymbolGlyph($r('sys.symbol.chevron_down')).fontSize(12).fontColor([PRIMARY])
                  }
                }.height(35).padding({ left: 11, right: 11 }).backgroundColor('#FFE9D9').borderRadius(18)
                .enabled(this.scalable).onClick(() => { this.openPortions() })
              }.width('100%').padding({ left: 6 })
              if (this.showingSteps) {
                this.instructions()
              } else {
                this.ingredients()
              }
            }.width('100%').padding({ left: 15, right: 15, top: 5, bottom: 16 })
          }.width('100%').layoutWeight(1).scrollBar(BarState.Off).align(Alignment.Top)
          this.actions()
        }.bindSheet($$this.portionSheet, this.portions(), { height: '60%', backgroundColor: '#FFFCF9' })
        .width('100%').height('100%')
      } else {
        Text('未找到菜谱').fontSize(16).fontColor(INK)
      }
    }
    .title('菜谱详情')
    .backgroundColor('#FBF8F4')
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const param = ctx.pathInfo.param as string | string[]
      const params: string[] = typeof param === 'string' ? [param] : param as string[]
      if (params && params.length > 0) {
        const loaded: Recipe | null = this.repo.getById(params[0])
        if (loaded !== null) {
          this.source = loaded
          this.scalable = Portions.available(loaded)
          const owned: string[] = IngredientMatcher.parseOwned(params[1] ?? '')
          this.prefilled = owned.length > 0
          this.ready = loaded.ingredients.map((line: string): boolean => IngredientMatcher.hasLine(owned, line))
          const active: CookingSession | null = CookingSessionStore.peek()?.getActive() ?? null
          const restore: boolean = active !== null && active.recipeId === loaded.id
          const base: number = restore && active ? active.base : Portions.base(loaded)
          this.applyPortions(base, restore && active ? active.people : base)
          HistoryStore.peek()?.record(loaded.id)
        }
      }
    })
  }
}
