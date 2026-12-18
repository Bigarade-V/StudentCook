import { IngredientMatcher } from '../model/IngredientMatcher'
import { FavoritesStore } from '../model/FavoritesStore'
import { RecipeImage } from '../components/RecipeImage'
import { Discovery } from '../model/Discovery'
import { Recipe } from '../model/Recipe'
import { RecipeRepository } from '../model/RecipeRepository'
import { RecipeRowSource } from '../model/RecipeDataSource'
import { RecipeFilter, RecipeMatch, RecipeQuery } from '../model/RecipeQuery'
import { RecipeCard } from '../components/RecipeCard'
import { PrivacyConsentStore } from '../model/PrivacyConsentStore'

const COLOR_PRIMARY: string = '#C4431D'

/**
 * 筛选面板中的单选/多选标签
 */
@Component
struct FilterChip {
  @Prop label: string = ''
  @Prop chipSelected: boolean = false
  onChipClick: () => void = () => {}

  build() {
    Text(this.label)
      .fontSize(13)
      .fontColor(this.chipSelected ? Color.White : '#584537')
      .padding({ left: 14, right: 14, top: 7, bottom: 7 })
      .backgroundColor(this.chipSelected ? COLOR_PRIMARY : '#F4ECE3')
      .borderRadius(16)
      .margin({ right: 8, bottom: 8 })
      .onClick(() => {
        this.onChipClick()
      })
  }
}

/**
 * 首页: 搜索 + 组合筛选(用时/难度/厨具) + 已有食材覆盖率匹配 + 双列菜谱列表
 */
@Entry
@Component
struct Index {
  @State panel: number = 0
  @State pantryText: string = ''
  @State pantryLimit: number = -1
  @State limit: number = -1
  @State draftPreference: string = ''
  @StorageProp('plannedIds') @Watch('refreshMenu') planned: string[] = []
  @StorageProp('mealPreference') @Watch('refreshMenu') preference: string = ''
  private ingredientOptions: string[] = ['鸡蛋', '番茄', '土豆', '米饭', '豆腐', '猪肉', '鸡胸肉', '牛肉', '鸡翅', '青椒', '茄子', '大蒜']

  private openPanel(panel: number): void {
    if (this.timer >= 0) { this.runQuery() }
    this.pantryText = this.ownedText
    this.pantryLimit = this.limit
    this.draftPreference = this.preference
    this.panel = panel
    this.showFilterSheet = true
  }

  private containsFood(item: string): boolean {
    return IngredientMatcher.parseOwned(this.pantryText).some((v: string): boolean =>
      IngredientMatcher.normalize(item) === IngredientMatcher.normalize(v))
  }

  private changeFood(item: string): void {
    const foods: string[] = IngredientMatcher.parseOwned(this.pantryText)
    this.pantryText = (this.containsFood(item) ? foods.filter((v: string): boolean =>
      IngredientMatcher.normalize(item) !== IngredientMatcher.normalize(v)) : foods.concat(item)).join('、')
  }

  @Builder
  pantry() {
    Column({ space: 13 }) {
      Text('食材找菜').fontSize(21).fontWeight(FontWeight.Bold).fontColor('#362419').width('100%')
      Scroll() {
        Column({ space: 12 }) {
          Text('手边有什么？').fontSize(16).fontWeight(FontWeight.Medium).fontColor('#49352A').width('100%')
          TextArea({ text: this.pantryText, placeholder: '输入食材，空格或逗号分隔' }).fontSize(16)
            .height(80).width('100%').borderRadius(15).backgroundColor('#F4ECE3')
            .onChange((value: string) => { this.pantryText = value })
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.ingredientOptions, (food: string) => {
              FilterChip({ label: food, chipSelected: this.containsFood(food),
                onChipClick: () => { this.changeFood(food) } })
            }, (food: string) => food)
          }.width('100%')
          Text('主食材匹配').fontSize(16).fontWeight(FontWeight.Medium).fontColor('#49352A').width('100%')
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(['至少有一种', '主料齐全', '最多缺一种'], (title: string, i: number) => {
              FilterChip({ label: title, chipSelected: this.pantryLimit === i - 1,
                onChipClick: () => { this.pantryLimit = i - 1 } })
            }, (title: string) => title)
          }.width('100%')
          Text('按主食材匹配度排序，不核算库存量。调料和可选用料请在详情页核对。')
            .fontSize(13).lineHeight(21).fontColor('#786457').width('100%')
        }.width('100%')
      }.width('100%').layoutWeight(1).align(Alignment.Top)
      Row({ space: 10 }) {
        Button('清空食材').fontColor('#644736').backgroundColor('#F4EAE0').layoutWeight(1).height(46)
          .onClick(() => {
            this.ownedText = ''
            this.limit = -1
            this.showFilterSheet = false
            this.runQuery()
          })
        Button('匹配菜谱').fontColor(Color.White).backgroundColor(COLOR_PRIMARY).layoutWeight(1.5).height(46)
          .enabled(IngredientMatcher.parseOwned(this.pantryText).length > 0)
          .onClick(() => {
            this.ownedText = IngredientMatcher.parseOwned(this.pantryText).join('、')
            this.limit = this.pantryLimit
            this.showFilterSheet = false
            this.runQuery()
          })
      }.width('100%')
    }.width('100%').height('100%').padding(18)
  }

  @Builder
  preferenceSheet() {
    Scroll() {
      Column({ space: 15 }) {
        Text('三餐偏好').fontSize(21).fontWeight(FontWeight.Bold).fontColor('#362419').width('100%')
        Text('优先推荐符合偏好的菜，再参考收藏和「想做」。某一餐没有合适选项时，会从该餐其他菜谱中搭配。')
          .fontSize(14).lineHeight(22).fontColor('#735C4E').width('100%')
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(Discovery.preferences, (tag: string, i: number) => {
            FilterChip({ label: tag, chipSelected: this.draftPreference === (i === 0 ? '' : tag),
              onChipClick: () => { this.draftPreference = i === 0 ? '' : tag } })
          }, (tag: string) => tag)
        }.width('100%')
        Button('更新今日三餐').width('100%').height(46).backgroundColor(COLOR_PRIMARY)
          .onClick(() => {
            this.round = 0
            FavoritesStore.peek()?.setPreference(this.draftPreference)
            this.refreshMenu()
            this.menuExpanded = true
            this.showFilterSheet = false
          })
      }.padding(20).width('100%')
    }.width('100%').height('100%').align(Alignment.Top)
  }

  @Builder
  sheet() {
    if (this.panel === 1) {
      this.pantry()
    } else if (this.panel === 2) {
      this.preferenceSheet()
    } else {
      this.filterSheetBuilder()
    }
  }

  @State selected: string[] = ['', '', '', '', '', '']
  @State facet: number = 1
  @State menuExpanded: boolean = true
  @State daily: Recipe[] = []
  @StorageProp('favoriteIds') @Watch('refreshMenu') favorites: string[] = []
  private round: number = 0
  private day: string = ''
  private timer: number = -1
  private queryId: number = 0
  @State columns: number = 2
  private flow: Scroller = new Scroller()
  private applied: RecipeFilter = new RecipeFilter()
  @State resultCount: number = 0
  @State keyword: string = ''
  @State timeIndex: number = -1
  @State difficultyIndex: number = -1
  @State toolSelections: boolean[] = RecipeQuery.TOOL_OPTIONS.map((): boolean => false)
  @State ownedText: string = ''
  @State showFilterSheet: boolean = false
  @State matchById: Map<string, RecipeMatch> = new Map<string, RecipeMatch>()
  @StorageProp('cookingRecipeId') cookingRecipeId: string = ''
  @StorageProp('privacyAgreed') privacyAgreed: boolean = true
  private consentDialogShowing: boolean = false
  private pathStack: NavPathStack = new NavPathStack()
  private repo: RecipeRepository = RecipeRepository.getInstance()
  private dataSource: RecipeRowSource = new RecipeRowSource(Discovery.browse(this.repo.getAll()))
  private meals: SwiperController = new SwiperController()
  @State mealIndex: number = 0
  private quickTags: string[] = ['', '15分钟快手', '下饭菜', '一人食', '新手入门', '清爽凉菜', '明日便当']

  aboutToAppear(): void {
    this.resultCount = this.repo.getAll().length
    this.applied = this.buildFilter()
  }

  refreshMenu(): void {
    const now: Date = new Date()
    if (this.day !== now.toDateString()) {
      const hour: number = now.getHours()
      this.mealIndex = hour < 10 ? 0 : hour < 16 ? 1 : 2
      this.round = 0
      this.day = now.toDateString()
    }
    this.daily = Discovery.menu(now, this.round, this.favorites, this.preference, this.planned)
  }

  aboutToDisappear(): void {
    clearTimeout(this.timer)
  }

  onPageShow(): void {
    this.refreshMenu()
    if (!this.privacyAgreed && !this.consentDialogShowing) {
      this.showPrivacyConsentDialog()
    }
  }

  /**
   * 首次启动隐私政策同意弹窗: 同意后持久化; 不同意则退出应用
   */
  private showPrivacyConsentDialog(): void {
    this.consentDialogShowing = true
    this.getUIContext().showAlertDialog({
      title: '用户协议与隐私政策',
      message: '欢迎使用《手边小厨》。使用前请了解《隐私政策》要点：\n\n' +
        '1. 本应用完全离线运行，不申请网络权限，不与任何服务器通信；\n' +
        '2. 不收集、不上传、不共享任何个人信息，无需注册登录；\n' +
        '3. 收藏、想做标记、三餐偏好、浏览历史、采购清单、烹饪进度等数据仅保存在设备本地，卸载后自动删除。「今日三餐」在本机参考偏好和收藏推荐菜品。\n\n' +
        '点击"同意"表示您已阅读并同意《隐私政策》，可在"设置-关于"中随时查看全文。',
      autoCancel: false,
      alignment: DialogAlignment.Center,
      primaryButton: {
        value: '不同意并退出',
        action: (): void => {
          const store: PrivacyConsentStore | null = PrivacyConsentStore.peek()
          if (store !== null) {
            store.exitApp()
          }
        }
      },
      secondaryButton: {
        value: '同意',
        fontColor: COLOR_PRIMARY,
        action: (): void => {
          this.consentDialogShowing = false
          const store: PrivacyConsentStore | null = PrivacyConsentStore.peek()
          if (store !== null) {
            store.agree()
          }
        }
      }
    })
  }

  /**
   * 进行中烹饪对应的菜谱名 (无会话时返回空串)
   */
  private cookingRecipeName(): string {
    if (this.cookingRecipeId === '') {
      return ''
    }
    const r: Recipe | null = this.repo.getById(this.cookingRecipeId)
    return r === null ? '' : r.name
  }

  /**
   * 当前生效的筛选条件数 (不含关键词)
   */
  private activeFilterCount(): number {
    let count: number = this.selected.filter((tag: string): boolean => tag !== '').length
    if (this.timeIndex >= 0) {
      count++
    }
    if (this.difficultyIndex >= 0) {
      count++
    }
    for (const t of this.toolSelections) {
      if (t) {
        count++
        break
      }
    }
    if (this.ownedText.trim() !== '') {
      count++
    }
    return count
  }

  private buildFilter(): RecipeFilter {
    const filter: RecipeFilter = new RecipeFilter()
    filter.tags = this.selected.slice()
    filter.timeIndex = this.timeIndex
    filter.difficultyIndex = this.difficultyIndex
    filter.toolSelected = this.toolSelections.slice()
    filter.ownedText = this.ownedText
    filter.maxMissing = this.limit
    return filter
  }

  private cancelDraft(): void {
    this.timeIndex = this.applied.timeIndex
    this.difficultyIndex = this.applied.difficultyIndex
    this.toolSelections = this.applied.toolSelected.slice()
    this.ownedText = this.applied.ownedText
    this.limit = this.applied.maxMissing
    this.selected = this.applied.tags.slice()
  }

  private runQuery(): void {
    clearTimeout(this.timer)
    this.timer = -1
    this.queryId++
    if (IngredientMatcher.parseOwned(this.ownedText).length === 0) {
      this.ownedText = ''
      this.limit = -1
    }
    this.applied = this.buildFilter()
    const matches: RecipeMatch[] = this.repo.query(this.keyword, this.applied)
    const recipes: Recipe[] = matches.map((m: RecipeMatch): Recipe => m.recipe)
    const map: Map<string, RecipeMatch> = new Map<string, RecipeMatch>()
    for (const m of matches) {
      map.set(m.recipe.id, m)
    }
    this.matchById = map
    this.resultCount = matches.length
    this.dataSource.update(this.keyword.trim() === '' && this.activeFilterCount() === 0 ?
      Discovery.browse(recipes) : recipes)
    this.flow.scrollEdge(Edge.Top)
  }

  /**
   * 筛选按钮条文案: 未选时提示可筛选项, 已选时展示条件摘要
   */
  private filterSummaryText(): string {
    const parts: string[] = this.selected.filter((tag: string): boolean => tag !== '')
    if (this.timeIndex >= 0) {
      parts.push(RecipeQuery.TIME_OPTIONS[this.timeIndex])
    }
    if (this.difficultyIndex >= 0) {
      parts.push(RecipeQuery.DIFFICULTY_OPTIONS[this.difficultyIndex])
    }
    for (let i = 0; i < this.toolSelections.length && i < RecipeQuery.TOOL_OPTIONS.length; i++) {
      if (this.toolSelections[i]) {
        parts.push(RecipeQuery.TOOL_OPTIONS[i])
      }
    }
    if (this.ownedText.trim() !== '') {
      parts.push(this.ownedText + (this.limit === 0 ? ' · 主料齐全' : this.limit === 1 ? ' · 最多缺一种' : ''))
    }
    return `已选 ${parts.length} 项：${parts.join(' · ')}`
  }

  private clearFilters(): void {
    this.resetDraft()
    this.runQuery()
  }

  private resetDraft(): void {
    this.selected = ['', '', '', '', '', '']
    this.timeIndex = -1
    this.difficultyIndex = -1
    this.toolSelections = RecipeQuery.TOOL_OPTIONS.map((): boolean => false)
    this.ownedText = ''
    this.limit = -1
  }

  private openFilters(): void {
    this.openPanel(0)
  }

  @Builder
  headerAction(symbol: Resource, name: string, page: string) {
    Row() {
      SymbolGlyph(symbol).fontSize(22).fontColor(['#46362C'])
    }.width(40).height(42).justifyContent(FlexAlign.Center).accessibilityText(name)
    .onClick(() => {
      this.pathStack.pushPathByName(page, null)
    })
  }

  @Builder
  header() {
    Row({ space: 6 }) {
      Image($r('app.media.pot_mark')).width(39).height(39).borderRadius(13)
        .backgroundColor('#FA7332').draggable(false)
      Text('手边小厨').fontSize(23).fontWeight(FontWeight.Bold).fontColor('#362419').layoutWeight(1)
        .minFontSize(16).maxLines(1).margin({ left: 3 })
      this.headerAction($r('sys.symbol.clock_arrow_2_circlepath'), '浏览历史', 'HistoryPage')
      this.headerAction($r('sys.symbol.gearshape'), '设置', 'SettingsPage')
    }.width('100%').height(58).padding({ left: 16, right: 10 })
    Row({ space: 10 }) {
      Row() {
        SymbolGlyph($r('sys.symbol.magnifyingglass')).fontSize(19).fontColor(['#8A7669'])
        TextInput({ text: this.keyword, placeholder: '搜菜名、食材或标签' })
          .layoutWeight(1).height(43).backgroundColor(Color.Transparent)
          .fontSize(15).placeholderColor('#847469').padding({ left: 8, right: 0 })
          .enterKeyType(EnterKeyType.Search)
          .onChange((value: string) => {
            this.keyword = value
            clearTimeout(this.timer)
            this.timer = setTimeout(() => { this.runQuery() }, 160)
          })
          .onSubmit(() => { this.runQuery() })
        if (this.keyword !== '') {
          SymbolGlyph($r('sys.symbol.xmark_circle_fill')).fontSize(17).fontColor(['#937F72'])
            .padding(8).accessibilityText('清空搜索')
            .onClick(() => {
              this.keyword = ''
              this.runQuery()
            })
        }
      }.layoutWeight(1).padding({ left: 14, right: 5 }).borderRadius(23)
      .backgroundColor(Color.White).border({ width: 1, color: '#EFDFD1' })
      Row({ space: 5 }) {
        SymbolGlyph($r('sys.symbol.slider_horizontal_2')).fontSize(18).fontColor(['#FFFFFF'])
        Text('筛选').fontSize(14).fontWeight(FontWeight.Medium).fontColor(Color.White)
      }.height(43).padding({ left: 14, right: 14 }).borderRadius(23).backgroundColor(COLOR_PRIMARY)
      .onClick(() => { this.openFilters() })
    }.padding({ left: 16, right: 16, top: 4, bottom: 10 }).width('100%')
  }

  @Builder
  resume() {
    Row({ space: 8 }) {
      SymbolGlyph($r('sys.symbol.play_fill')).fontSize(14).fontColor([COLOR_PRIMARY])
      Text('继续烹饪').fontSize(13).fontWeight(FontWeight.Bold).fontColor(COLOR_PRIMARY)
      Text(this.cookingRecipeName()).layoutWeight(1).fontSize(13).fontColor('#663623')
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(14).fontColor([COLOR_PRIMARY])
    }.width('100%').height(38).padding({ left: 13, right: 13 }).borderRadius(12)
    .backgroundColor('#FFE9D8')
    .onClick(() => { this.pathStack.pushPathByName('CookingPage', this.cookingRecipeId) })
  }

  @Builder
  menu() {
    Column({ space: 9 }) {
      Row() {
        Row({ space: 4 }) {
          Text('今日三餐').fontSize(19).fontWeight(FontWeight.Bold).fontColor('#30231B')
          SymbolGlyph(this.menuExpanded ? $r('sys.symbol.chevron_up') : $r('sys.symbol.chevron_down'))
            .fontSize(13).fontColor(['#8E7667'])
        }.height(36).onClick(() => { this.menuExpanded = !this.menuExpanded })
        Blank()
        Text(this.preference || '三餐偏好').fontSize(13).fontWeight(FontWeight.Medium)
          .fontColor('#37654B').backgroundColor('#E6F0E7').height(32).borderRadius(16)
          .padding({ left: 11, right: 11 }).margin({ right: 13 }).maxLines(1)
          .onClick(() => { this.openPanel(2) })
        Row({ space: 4 }) {
          SymbolGlyph($r('sys.symbol.arrow_2_circlepath')).fontSize(16).fontColor([COLOR_PRIMARY])
          Text('换一组').fontColor(COLOR_PRIMARY).fontSize(13).fontWeight(FontWeight.Medium)
        }.height(36).onClick(() => {
          this.menuExpanded = true
          this.round++
          this.refreshMenu()
        })
      }.width('100%')
      if (this.menuExpanded) {
        Stack({ alignContent: Alignment.TopStart }) {
          Swiper(this.meals) {
            ForEach(this.daily, (dish: Recipe) => {
              Stack({ alignContent: Alignment.BottomStart }) {
                RecipeImage({ imageUrl: dish.imageUrl, label: dish.name, category: dish.category, imgHeight: 188 })
                Row() {
                  Column({ space: 5 }) {
                    Text(dish.name).fontSize(23).fontWeight(FontWeight.Bold).fontColor(Color.White)
                      .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                    Text(dish.cookingTime + '   ·   ' + dish.steps.length + ' 步')
                      .fontSize(13).fontColor('#FFF8F1')
                  }.alignItems(HorizontalAlign.Start).layoutWeight(1)
                  Row({ space: 2 }) {
                    Text('看做法').fontSize(13).fontWeight(FontWeight.Bold).fontColor('#44291B')
                    SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(12).fontColor(['#44291B'])
                  }.padding({ left: 13, right: 10 }).height(34).backgroundColor('#FFF8EE').borderRadius(17)
                }.width('100%').height(188).alignItems(VerticalAlign.Bottom)
                .padding({ left: 17, right: 16, bottom: 15 })
                .linearGradient({ direction: GradientDirection.Bottom,
                  colors: [['#200F0700', 0], ['#001E1106', 0.36], ['#CE1B0D04', 1]] })
              }.width('100%').height(188).onClick(() => {
                this.pathStack.pushPathByName('DetailPage', dish.id)
              })
            }, (dish: Recipe) => dish.id)
          }.width('100%').height(188).index(this.mealIndex).indicator(false)
          .onChange((index: number) => { this.mealIndex = index })
          Row() {
            ForEach(['早餐', '午餐', '晚餐'], (name: string, slot: number) => {
              Text(name).fontSize(13).fontWeight(FontWeight.Medium)
                .fontColor(slot === this.mealIndex ? '#9F3711' : '#FFFFFF')
                .backgroundColor(slot === this.mealIndex ? '#FFF7E9' : Color.Transparent)
                .height(30).width(51).textAlign(TextAlign.Center).borderRadius(15)
                .onClick(() => { this.meals.changeIndex(slot, true) })
            }, (name: string) => name)
          }.padding(3).backgroundColor('#AA2C190B').borderRadius(18).margin(12)
        }.width('100%').height(188).borderRadius(20).clip(true)
      }
    }.width('100%')
  }

  @Builder
  shortcuts() {
    Column({ space: 10 }) {
      Row({ space: 8 }) {
        Text(this.keyword.trim() === '' && this.activeFilterCount() === 0 ? '全部菜谱' : '筛选结果')
          .fontSize(19).fontColor('#30231B').fontWeight(FontWeight.Bold)
        Text(this.resultCount + ' 道').fontSize(13).fontColor('#806E60')
        Blank()
        Row({ space: 4 }) {
          SymbolGlyph($r('sys.symbol.basket')).fontSize(17).fontColor([COLOR_PRIMARY])
          Text('食材找菜').fontSize(13).fontWeight(FontWeight.Medium).fontColor(COLOR_PRIMARY)
        }.height(34).onClick(() => { this.openPanel(1) })
        if (this.activeFilterCount() > 0) {
          Text('清空筛选').fontSize(13).fontColor(COLOR_PRIMARY).height(32)
            .onClick(() => { this.clearFilters() })
        }
      }.width('100%').height(32)
      if (this.activeFilterCount() > 1 || (this.activeFilterCount() === 1 && (this.selected[2] === '' || !this.quickTags.includes(this.selected[2])))) {
        Text(this.filterSummaryText()).fontSize(13).fontColor('#7E432A').width('100%')
          .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
          .onClick(() => { this.openFilters() })
      }
      Scroll() {
        Row({ space: 8 }) {
          ForEach(this.quickTags, (tag: string) => {
            Text(tag === '' ? '不限场景' : tag).fontSize(13).fontWeight(FontWeight.Medium)
              .fontColor(this.selected[2] === tag ? '#FFFFFF' : '#624C3F')
              .backgroundColor(this.selected[2] === tag ? '#3F3027' : '#F2EAE1')
              .height(34).padding({ left: 13, right: 13 }).borderRadius(17)
              .onClick(() => {
                const next: string[] = this.selected.slice()
                next[2] = next[2] === tag ? '' : tag
                this.selected = next
                this.runQuery()
              })
          }, (tag: string) => 'scene-' + tag)
        }
      }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).width('100%')
    }.width('100%')
  }

  @Builder
  cardCell(item: Recipe) {
    Column() {
      RecipeCard({
        recipe: item,
        matchInfo: this.matchById.get(item.id) ?? null,
        onItemClick: (r: Recipe) => { this.pathStack.pushPathByName('DetailPage', this.applied.hasOwned() ? [r.id, this.applied.ownedText] : r.id) }
      })
    }.layoutWeight(1)
  }

  @Builder
  navItem(symbol: Resource, label: string, page: string) {
    Column({ space: 3 }) {
      SymbolGlyph(symbol).fontSize(22).fontColor([page === '' ? COLOR_PRIMARY : '#746457'])
      Text(label).fontSize(12).fontWeight(FontWeight.Medium).fontColor(page === '' ? COLOR_PRIMARY : '#746457')
    }.layoutWeight(1).height(58).justifyContent(FlexAlign.Center)
    .onClick(() => {
      if (page === '') {
        this.flow.scrollEdge(Edge.Top)
      } else {
        this.pathStack.pushPathByName(page, null)
      }
    })
  }

  build() {
    Navigation(this.pathStack) {
      Column() {
        this.header()
        List({ scroller: this.flow, space: 12 }) {
          ListItem() {
            Column({ space: 12 }) {
              if (this.keyword.trim() === '' && this.activeFilterCount() === 0) {
                if (this.cookingRecipeId !== '') {
                  this.resume()
                }
                if (this.daily.length === 3) {
                  this.menu()
                }
              }
              this.shortcuts()
            }.width('100%')
          }
          if (this.resultCount === 0) {
            ListItem() {
              Column({ space: 12 }) {
                Text('没有符合条件的菜谱').fontSize(16).fontWeight(FontWeight.Medium).fontColor('#443227')
                Text('试试减少筛选条件，或换个关键词').fontSize(13).fontColor('#75604F')
                Button('查看全部菜谱').backgroundColor(COLOR_PRIMARY).fontSize(14)
                  .onClick(() => {
                    this.keyword = ''
                    this.clearFilters()
                  })
              }.width('100%').padding({ top: 36 })
            }
          }
          LazyForEach(this.dataSource, (item: Recipe, index: number) => {
            ListItem() {
              Row({ space: 12 }) {
                this.cardCell(item)
                if (this.columns > 1) {
                  if (index * this.columns + 1 < this.resultCount) {
                    this.cardCell(this.dataSource.at(index, 1))
                  } else {
                    Blank().layoutWeight(1)
                  }
                }
                if (this.columns > 2) {
                  if (index * this.columns + 2 < this.resultCount) {
                    this.cardCell(this.dataSource.at(index, 2))
                  } else {
                    Blank().layoutWeight(1)
                  }
                }
                if (this.columns > 3) {
                  if (index * this.columns + 3 < this.resultCount) {
                    this.cardCell(this.dataSource.at(index, 3))
                  } else {
                    Blank().layoutWeight(1)
                  }
                }
              }.width('100%').alignItems(VerticalAlign.Top)
            }
          }, (item: Recipe) => item.id + '-' + this.queryId)
        }.layoutWeight(1).width('100%').cachedCount(3).scrollBar(BarState.Off)
        .padding({ left: 16, right: 16 }).contentEndOffset(16)
        .onAreaChange((_old: Area, area: Area) => {
          const width: number = Number(area.width)
          if (!(width > 0)) { return }
          const count: number = RecipeRowSource.columnsFor(width)
          if (this.columns !== count) {
            this.queryId++
            this.columns = count
            this.dataSource.setColumns(count)
          }
        })
        Row() {
          this.navItem($r('sys.symbol.house_fill'), '首页', '')
          this.navItem($r('sys.symbol.square_grid_2x2'), '分类', 'CategoryPage')
          this.navItem($r('sys.symbol.heart'), '收藏', 'FavoritesPage')
          this.navItem($r('sys.symbol.cart'), '清单', 'ShoppingListPage')
        }.width('100%').backgroundColor(Color.White).border({ width: { top: 0.5 }, color: '#F0E3D9' })
      }
      .width('100%')
      .height('100%')
      .linearGradient({ direction: GradientDirection.Bottom, colors: [['#FFF1DE', 0], ['#FBF8F4', 0.30]] })
      .bindSheet($$this.showFilterSheet, this.sheet(), {
        height: this.panel === 2 ? '56%' : this.panel === 1 ? '76%' : SheetSize.LARGE,
        backgroundColor: '#FFFCF9',
        dragBar: true,
        showClose: false,
        onDisappear: () => {
          this.cancelDraft()
        }
      })
    }
    .mode(NavigationMode.Stack)
    .hideTitleBar(true)
    .backgroundColor('#FFF1DE')
  }

  @Builder
  filterSheetBuilder() {
    Column({ space: 4 }) {
      Text('筛选条件')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor('#1F2329')
        .width('100%')

      Scroll() {
        Column() {
          Row() {
            ForEach(Discovery.dimensions, (name: string, i: number) => {
              Text(name).fontSize(14).height(40).layoutWeight(1).textAlign(TextAlign.Center)
                .fontColor(this.facet === i ? COLOR_PRIMARY : '#554A42')
                .fontWeight(this.facet === i ? FontWeight.Bold : FontWeight.Normal)
                .backgroundColor(this.facet === i ? '#FCEAE2' : Color.Transparent)
                .borderRadius(16)
                .onClick(() => {
                  this.facet = i
                })
            }, (name: string) => name)
          }.width('100%').margin({ top: 8, bottom: 10 })
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(Discovery.optionsFor(this.facet), (tag: string) => {
              FilterChip({
                label: tag,
                chipSelected: this.selected[this.facet] === tag,
                onChipClick: () => {
                  const next: string[] = this.selected.slice()
                  next[this.facet] = next[this.facet] === tag ? '' : tag
                  this.selected = next
                }
              })
            }, (tag: string) => tag)
          }.width('100%')
          Text(this.selected.join('') === '' ? '每类可选一项，不同类别可组合' :
            this.selected.filter((tag: string): boolean => tag !== '').join(' · '))
            .width('100%').fontSize(13).fontColor('#25634F')
          Text('参考用时')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor('#584537')
            .width('100%')
            .margin({ top: 10 })
          Flex({ wrap: FlexWrap.Wrap }) {
            FilterChip({
              label: '不限',
              chipSelected: this.timeIndex < 0,
              onChipClick: () => {
                this.timeIndex = -1
              }
            })
            ForEach(RecipeQuery.TIME_OPTIONS, (opt: string, index: number) => {
              FilterChip({
                label: opt,
                chipSelected: this.timeIndex === index,
                onChipClick: () => {
                  this.timeIndex = this.timeIndex === index ? -1 : index
                }
              })
            }, (opt: string) => opt)
          }
          .width('100%')

          Text('难度')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor('#584537')
            .width('100%')
            .margin({ top: 10 })
          Flex({ wrap: FlexWrap.Wrap }) {
            FilterChip({
              label: '不限',
              chipSelected: this.difficultyIndex < 0,
              onChipClick: () => {
                this.difficultyIndex = -1
              }
            })
            ForEach(RecipeQuery.DIFFICULTY_OPTIONS, (opt: string, index: number) => {
              FilterChip({
                label: opt,
                chipSelected: this.difficultyIndex === index,
                onChipClick: () => {
                  this.difficultyIndex = this.difficultyIndex === index ? -1 : index
                }
              })
            }, (opt: string) => opt)
          }
          .width('100%')

          Text('现有厨具（可多选）')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor('#584537')
            .width('100%')
            .margin({ top: 10 })
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(RecipeQuery.TOOL_OPTIONS, (opt: string, index: number) => {
              FilterChip({
                label: opt,
                chipSelected: this.toolSelections[index] === true,
                onChipClick: () => {
                  const next: boolean[] = this.toolSelections.slice()
                  next[index] = !next[index]
                  this.toolSelections = next
                }
              })
            }, (opt: string, index: number) => `${opt}-${index}`)
          }
          .width('100%')

          Text('我的食材（空格或逗号分隔）')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor('#584537')
            .width('100%')
            .margin({ top: 10 })
          TextArea({ placeholder: '如：鸡蛋, 米饭, 番茄', text: this.ownedText })
            .placeholderColor('#9AA0A6')
            .fontSize(14)
            .height(72)
            .width('100%')
            .backgroundColor('#F4ECE3')
            .borderRadius(10)
            .onChange((value: string) => {
              this.ownedText = value
              this.limit = -1
            })
          Text('仅显示匹配主料的菜谱，更多条件可在首页「食材找菜」中设置')
            .fontSize(12)
            .fontColor('#736A64')
            .width('100%')

        }.width('100%')
      }.layoutWeight(1).width('100%')

      Row({ space: 12 }) {
        Button('重置')
          .fontSize(14)
          .fontColor('#584537')
          .backgroundColor('#F4ECE3')
          .borderRadius(20)
          .layoutWeight(1)
          .height(40)
          .onClick(() => {
            this.resetDraft()
          })
        Button('应用')
          .fontSize(14)
          .fontColor(Color.White)
          .backgroundColor(COLOR_PRIMARY)
          .borderRadius(20)
          .layoutWeight(1)
          .height(40)
          .onClick(() => {
            this.showFilterSheet = false
            this.runQuery()
          })
      }
      .width('100%')
      .margin({ top: 14 })
    }
    .alignItems(HorizontalAlign.Start)
    .padding(16)
    .width('100%')
    .height('100%')
  }
}
