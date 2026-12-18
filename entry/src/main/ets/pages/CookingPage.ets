import { CookingRequest, Portions } from '../model/Portions'
import { RecipeImage } from '../components/RecipeImage'
import { RecipeGuide } from '../model/RecipeGuide'
import { Recipe } from '../model/Recipe'
import { RecipeRepository } from '../model/RecipeRepository'
import { CookingSession, CookingSessionStore } from '../model/CookingSessionStore'

const COLOR_PRIMARY: string = '#C4431D'
const INK: string = '#352317'

@Builder
export function CookingPageBuilder() {
  CookingPage()
}

/**
 * 分步烹饪页: 大字号当前步骤 + 前台计时(可暂停) + 进度条,
 * 离开页面自动保存会话, 再次进入恢复进度
 */
@Component
struct CookingPage {
  @State recipe: Recipe = new Recipe('', '', '', [], [], '', 0, '')
  @State compact: boolean = false
  @State stepIndex: number = 0
  @State stepElapsed: number = 0
  @State totalElapsed: number = 0
  @State paused: boolean = false
  @State restored: boolean = false
  private recipeId: string = ''
  private base: number = 0
  @State people: number = 0
  private finished: boolean = false
  private timerId: number = -1
  private persistCounter: number = 0
  private repo: RecipeRepository = RecipeRepository.getInstance()
  private pathStack: NavPathStack = new NavPathStack()

  @State openSheet: boolean = false
  @State showList: boolean = false
  @StorageLink('cookingLargeText') large: boolean = false
  private stepScroll: Scroller = new Scroller()

  aboutToDisappear(): void {
    this.stopTimer()
  }

  private tick(): void {
    if (this.paused) {
      return
    }
    this.stepElapsed++
    this.totalElapsed++
    this.persistCounter++
    if (this.persistCounter >= 10) {
      this.persistCounter = 0
      this.persistSession()
    }
  }

  private persistSession(): void {
    const store: CookingSessionStore | null = CookingSessionStore.peek()
    if (store !== null) {
      store.update(new CookingSession(this.recipeId, this.stepIndex,
        this.stepElapsed, this.totalElapsed, this.paused, this.base, this.people))
    }
  }

  private goToStep(index: number): void {
    if (index === this.stepIndex || index < 0 || index >= this.recipe.steps.length) {
      return
    }
    this.stepIndex = index
    this.stepScroll.scrollEdge(Edge.Top)
    this.stepElapsed = 0
    this.persistCounter = 0
    this.persistSession()
  }

  private togglePause(): void {
    this.paused = !this.paused
    this.persistSession()
  }

  private completeCooking(): void {
    this.getUIContext().showAlertDialog({
      title: '完成烹饪',
      message: `共用时 ${RecipeGuide.timer(this.totalElapsed)}，确认结束本次烹饪吗？`,
      autoCancel: true,
      alignment: DialogAlignment.Center,
      primaryButton: {
        value: '继续烹饪',
        action: () => {
        }
      },
      secondaryButton: {
        value: '完成',
        fontColor: COLOR_PRIMARY,
        action: () => {
          this.finished = true
          const store: CookingSessionStore | null = CookingSessionStore.peek()
          if (store !== null) {
            store.clear()
          }
          this.pathStack.pop()
        }
      }
    })
  }

  private startTimer(): void {
    if (this.timerId >= 0) {
      return
    }
    this.timerId = setInterval(() => {
      this.tick()
    }, 1000)
  }


  private stopTimer(): void {
    if (this.timerId < 0) {
      return
    } else {
      clearInterval(this.timerId)
      this.timerId = -1
    }
    if (!this.finished && this.recipe.id !== '' && this.recipe.steps.length > 0) {
      this.persistSession()
    }
  }

  @Builder
  referenceSheet() {
    Column() {
      Row() {
        Text(this.showList ? '跳到指定步骤' : '用料清单' + (this.people ? ' · ' + this.people + ' 人份' : '')).fontSize(20).fontWeight(FontWeight.Bold).fontColor(INK)
        Blank()
        Text('关闭').height(42).fontSize(15).fontColor(COLOR_PRIMARY)
          .onClick(() => { this.openSheet = false })
      }.width('100%').margin({ bottom: 8 })
      List({ space: 8 }) {
        ForEach(this.showList ? this.recipe.steps : this.recipe.ingredients, (line: string, index: number) => {
          ListItem() {
            Row({ space: 10 }) {
              if (this.showList) {
                Text((index + 1).toString()).fontSize(14).fontWeight(FontWeight.Bold)
                  .width(27).height(27).textAlign(TextAlign.Center).borderRadius(14)
                  .backgroundColor(this.stepIndex === index ? COLOR_PRIMARY : '#FBE4D4')
                  .fontColor(this.stepIndex === index ? Color.White : COLOR_PRIMARY)
              }
              Text(RecipeGuide.displayLine(line)).fontSize(16).lineHeight(25).fontColor(INK).layoutWeight(1)
            }.alignItems(VerticalAlign.Top).width('100%').padding(14)
            .backgroundColor(this.showList && this.stepIndex === index ? '#FFEEDF' : Color.White)
            .borderRadius(16)
            .onClick(() => {
              if (this.showList) {
                this.goToStep(index)
                this.openSheet = false
              }
            })
          }
        }, (line: string, index: number) => (this.showList ? 'step-' : 'item-') + index)
      }.width('100%').layoutWeight(1).contentEndOffset(14)
    }.width('100%').height('100%').padding({ left: 16, right: 16 })
  }

  @Builder
  heading() {
    Row({ space: 11 }) {
      if (!this.compact) {
        RecipeImage({ imageUrl: this.recipe.imageUrl, label: this.recipe.name, category: this.recipe.category,
          imgHeight: 58, imgWidth: 58, radius: 15 })
      }
      Column({ space: 5 }) {
        Text(this.recipe.name).fontSize(19).fontWeight(FontWeight.Bold).fontColor(INK).maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (!this.compact) {
          Text((this.people ? this.people + ' 人份 · ' : '') + (this.restored ? '已恢复上次进度' : this.recipe.cookingTime))
            .fontSize(13).fontColor(this.restored ? '#336444' : '#776254')
        }
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      Row({ space: 5 }) {
        SymbolGlyph($r('sys.symbol.fork_knife')).fontSize(16).fontColor([COLOR_PRIMARY])
        Text('用料').fontSize(14).fontWeight(FontWeight.Medium).fontColor(COLOR_PRIMARY)
      }.height(40).padding({ left: 13, right: 13 }).borderRadius(20).backgroundColor(Color.White)
      .onClick(() => {
        this.showList = false
        this.openSheet = true
      })
    }.width('100%')
  }

  @Builder
  instruction() {
    Column({ space: this.compact ? 3 : 12 }) {
      Row() {
        Row({ space: 5 }) {
          SymbolGlyph($r('sys.symbol.list_bullet')).fontSize(19).fontColor([COLOR_PRIMARY])
          Text('第 ' + (this.stepIndex + 1) + ' / ' + this.recipe.steps.length + ' 步')
            .fontSize(16).fontWeight(FontWeight.Bold).fontColor(COLOR_PRIMARY)
          SymbolGlyph($r('sys.symbol.chevron_down')).fontSize(13).fontColor([COLOR_PRIMARY])
        }.height(38).onClick(() => {
          this.showList = true
          this.openSheet = true
        })
        Blank()
        Row({ space: 5 }) {
          SymbolGlyph($r('sys.symbol.textformat')).fontSize(18).fontColor(['#6D5547'])
          Text(this.large ? '标准字' : '大字').fontSize(14).fontColor('#6D5547')
        }.height(38).onClick(() => { this.large = !this.large })
      }.width('100%')
      Progress({ value: this.stepIndex + 1, total: this.recipe.steps.length, type: ProgressType.Linear })
        .color('#E15929').backgroundColor('#F5E9DD').width('100%').height(7)
      Scroll(this.stepScroll) {
        Column({ space: 20 }) {
          Text(RecipeGuide.displayLine(this.recipe.steps[this.stepIndex]))
            .fontSize(this.large ? 30 : 23).lineHeight(this.large ? 46 : 36)
            .fontWeight(FontWeight.Medium).fontColor(INK).width('100%')
          if (this.stepIndex + 1 < this.recipe.steps.length) {
            Column({ space: 6 }) {
              Text('下一步').fontColor('#75533B').fontSize(13).fontWeight(FontWeight.Bold)
              Text(RecipeGuide.displayLine(this.recipe.steps[this.stepIndex + 1])).fontSize(15)
                .lineHeight(23).fontColor('#765E50').maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis })
            }.padding(14).backgroundColor('#FBF6EF').alignItems(HorizontalAlign.Start).borderRadius(14).width('100%')
          }
        }.width('100%').padding({ top: 4, right: 8 })
      }.layoutWeight(1).width('100%').align(Alignment.Top)
    }.layoutWeight(1).width('100%').padding({ left: 14, right: 14, top: this.compact ? 0 : 11, bottom: this.compact ? 4 : 18 })
    .backgroundColor(Color.White).borderRadius(22)
  }

  @Builder
  controls() {
    Row({ space: 8 }) {
      Column({ space: 2 }) {
        Text(this.paused ? '本步已暂停' : '本步用时').fontSize(13).fontColor('#F8E3D0')
        Text(RecipeGuide.timer(this.stepElapsed)).fontSize(this.compact ? 20 : 32).minFontSize(16).maxLines(1)
          .fontWeight(FontWeight.Bold).fontColor(Color.White)
      }.alignItems(HorizontalAlign.Start).layoutWeight(1.2)
      Column({ space: 7 }) {
        Text('总用时').fontSize(13).fontColor('#F8E3D0')
        Text(RecipeGuide.timer(this.totalElapsed)).fontSize(19).fontWeight(FontWeight.Medium)
          .fontColor(Color.White).minFontSize(14).maxLines(1)
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      Row({ space: 5 }) {
        SymbolGlyph(this.paused ? $r('sys.symbol.play_fill') : $r('sys.symbol.pause_fill'))
          .fontSize(16).fontColor(['#472A18'])
        Text(this.paused ? '继续' : '暂停').fontSize(15).fontColor('#472A18').fontWeight(FontWeight.Bold)
      }.height(44).padding({ left: 14, right: 14 }).backgroundColor('#FFF0DA').borderRadius(22)
      .onClick(() => { this.togglePause() })
    }.width('100%').backgroundColor('#442E21').borderRadius(20).padding(this.compact ? 6 : 16)
    Row({ space: 12 }) {
      Button('上一步').fontSize(17).height(this.compact ? 42 : 54).layoutWeight(1).backgroundColor('#F1E7DC').fontColor('#674B38')
        .enabled(this.stepIndex > 0).onClick(() => { this.goToStep(this.stepIndex - 1) })
      Button(this.stepIndex === this.recipe.steps.length - 1 ? '完成烹饪' : '下一步')
        .fontSize(18).fontWeight(FontWeight.Bold).height(this.compact ? 42 : 54).layoutWeight(1.55)
        .backgroundColor(COLOR_PRIMARY).fontColor(Color.White)
        .onClick(() => {
          if (this.stepIndex === this.recipe.steps.length - 1) {
            this.completeCooking()
          } else {
            this.goToStep(this.stepIndex + 1)
          }
        })
    }.width('100%')
  }

  build() {
    NavDestination() {
      if (this.recipe.steps.length > 0) {
        Column({ space: this.compact ? 5 : 14 }) {
          this.heading()
          this.instruction()
          this.controls()
        }.padding({ left: 15, right: 15, top: 6, bottom: this.compact ? 4 : 13 }).width('100%').height('100%')
        .onAreaChange((_old: Area, area: Area) => {
          this.compact = Number(area.height) < 510
        })
        .linearGradient({ direction: GradientDirection.Bottom, colors: [['#FFF1DE', 0], ['#FAF7F2', 0.5]] })
        .bindSheet($$this.openSheet, this.referenceSheet(), { height: '70%', backgroundColor: '#FBF8F4',
          showClose: false })
      } else {
        Text('暂无烹饪步骤').fontSize(16).fontColor(INK)
      }
    }
    .title('烹饪模式')
    .backgroundColor('#FFF1DE')
    .onHidden(() => { this.stopTimer() })
    .onShown(() => {
      if (this.recipe.steps.length > 0 && !this.finished) {
        this.startTimer()
      }
    })
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const param = ctx.pathInfo.param as string | CookingRequest
      if (!param) { return }
      const request: CookingRequest | null = typeof param === 'string' ? null : param as CookingRequest
      this.recipeId = typeof param === 'string' ? param : (request?.id ?? '')
      const loaded: Recipe | null = this.repo.getById(this.recipeId)
      if (loaded === null || loaded.steps.length === 0) {
        return
      }
      const store: CookingSessionStore | null = CookingSessionStore.peek()
      const active: CookingSession | null = store === null ? null : store.getActive()
      const current: CookingSession | null = active?.recipeId === this.recipeId ? active : null
      this.base = request?.base ?? current?.base ?? 0
      this.people = request?.people ?? current?.people ?? 0
      this.recipe = Portions.adjust(loaded, this.base, this.people)
      if (current !== null && current.stepIndex < loaded.steps.length) {
        this.stepIndex = current.stepIndex
        this.stepElapsed = current.stepElapsed
        this.totalElapsed = current.totalElapsed
        this.paused = current.paused
        this.restored = true
        if (request !== null) { this.persistSession() }
      } else {
        this.stepIndex = 0
        this.stepElapsed = 0
        this.totalElapsed = 0
        this.paused = false
        this.restored = false
        this.persistSession()
      }
      this.persistCounter = 0
    })
  }
}
