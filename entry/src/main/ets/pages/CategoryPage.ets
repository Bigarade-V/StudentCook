import { Discovery } from '../model/Discovery'
import { Recipe } from '../model/Recipe'
import { RecipeGuide } from '../model/RecipeGuide'
import { RecipeDataSource } from '../model/RecipeDataSource'
import { RecipeImage } from '../components/RecipeImage'
import { FavoritesStore } from '../model/FavoritesStore'

const PRIMARY: string = '#C4431D'
const INK: string = '#362419'

@Builder
export function CategoryPageBuilder() {
  CategoryPage()
}

@Component
struct CategoryPage {
  @State dimension: number = 0
  @State currentTag: string = ''
  @State order: number = 0
  @State showTags: boolean = false
  @StorageProp('favoriteIds') favorites: string[] = []
  private data: RecipeDataSource = new RecipeDataSource([])
  private strip: Scroller = new Scroller()
  private list: Scroller = new Scroller()
  private pathStack: NavPathStack = new NavPathStack()

  private refresh(): void {
    this.data.update(RecipeGuide.sorted(Discovery.recipes(this.currentTag), this.order))
    this.list.scrollEdge(Edge.Top)
  }

  private select(dimension: number, tag: string = ''): void {
    this.dimension = dimension
    this.currentTag = tag || Discovery.optionsFor(dimension)[0]
    this.refresh()
  }

  private reveal(): void {
    const index: number = Discovery.optionsFor(this.dimension).indexOf(this.currentTag)
    if (index >= 0) {
      this.strip.scrollToIndex(index, false, ScrollAlign.CENTER)
    }
  }

  @Builder
  tagChip(tag: string, sheet: boolean) {
    Text(tag).fontSize(14).fontWeight(this.currentTag === tag ? FontWeight.Bold : FontWeight.Medium)
      .fontColor(this.currentTag === tag ? Color.White : '#604A3B')
      .backgroundColor(this.currentTag === tag ? PRIMARY : '#F1E9E0')
      .height(36).borderRadius(18).padding({ left: 14, right: 14 })
      .margin({ right: sheet ? 8 : 0, bottom: sheet ? 10 : 0 })
      .onClick(() => {
        this.select(this.dimension, tag)
        this.showTags = false
        this.reveal()
      })
  }

  @Builder
  tagSheet() {
    Column({ space: 16 }) {
      Text('选择' + Discovery.dimensions[this.dimension]).fontSize(20).fontWeight(FontWeight.Bold)
        .fontColor(INK).width('100%')
      Scroll() {
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(Discovery.optionsFor(this.dimension), (tag: string) => {
            this.tagChip(tag, true)
          }, (tag: string) => tag)
        }.width('100%')
      }.layoutWeight(1).width('100%').align(Alignment.Top)
    }.width('100%').height('100%').padding(18)
  }

  @Builder
  recipeRow(item: Recipe) {
    Row({ space: 12 }) {
      RecipeImage({ imageUrl: item.imageUrl, label: item.name, category: item.category,
        imgWidth: 102, imgHeight: 96, radius: 13 })
      Column({ space: 7 }) {
        Text(item.name).fontSize(17).fontWeight(FontWeight.Bold).fontColor(INK)
          .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(Discovery.caption(item.id)).fontSize(13).fontColor(PRIMARY)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(item.cookingTime + ' · ' + RecipeGuide.difficulty(item.difficulty))
          .fontSize(12).fontColor('#736254').maxLines(1).minFontSize(10)
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      Row() {
        SymbolGlyph(this.favorites.includes(item.id) ? $r('sys.symbol.heart_fill') : $r('sys.symbol.heart'))
          .fontSize(20).fontColor([this.favorites.includes(item.id) ? PRIMARY : '#816B5D'])
      }.height(44).width(36).justifyContent(FlexAlign.Center)
      .accessibilityText((this.favorites.includes(item.id) ? '取消收藏' : '收藏') + item.name)
      .onClick(() => { FavoritesStore.peek()?.toggle(item.id) })
    }.width('100%').padding(9).borderRadius(18).backgroundColor(Color.White)
    .onClick(() => { this.pathStack.pushPathByName('DetailPage', item.id) })
  }

  build() {
    NavDestination() {
      Column() {
        Row() {
          ForEach(Discovery.dimensions, (name: string, i: number) => {
            Column({ space: 6 }) {
              Text(name).fontSize(16).fontColor(i === this.dimension ? PRIMARY : '#614C3D')
                .fontWeight(i === this.dimension ? FontWeight.Bold : FontWeight.Medium)
              Divider().width(22).strokeWidth(3).lineCap(LineCapStyle.Round)
                .color(i === this.dimension ? PRIMARY : Color.Transparent)
            }.height(46).justifyContent(FlexAlign.Center).layoutWeight(1)
            .onClick(() => {
              this.select(i)
              this.strip.scrollEdge(Edge.Start)
            })
          }, (name: string) => name)
        }.width('100%').padding({ left: 6, right: 6 })
        Row({ space: 6 }) {
          List({ scroller: this.strip, space: 8 }) {
            ForEach(Discovery.optionsFor(this.dimension), (tag: string) => {
              ListItem() { this.tagChip(tag, false) }
            }, (tag: string) => tag)
          }.listDirection(Axis.Horizontal).height(44).layoutWeight(1).scrollBar(BarState.Off)
          Row() {
            SymbolGlyph($r('sys.symbol.chevron_down')).fontSize(17).fontColor([INK])
          }.height(36).width(36).borderRadius(18).backgroundColor(Color.White)
          .justifyContent(FlexAlign.Center).accessibilityText('展开全部标签')
          .onClick(() => { this.showTags = true })
        }.width('100%').padding({ left: 16, right: 16 })
        Row({ space: 12 }) {
          Text(this.currentTag + ' · ' + Discovery.recipes(this.currentTag).length + ' 道')
            .layoutWeight(1).fontSize(15).fontWeight(FontWeight.Bold).fontColor(INK)
            .minFontSize(12).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          ForEach(['默认', '用时短', '简单优先'], (name: string, i: number) => {
            Text(name).fontSize(13).fontWeight(this.order === i ? FontWeight.Bold : FontWeight.Normal)
              .height(44).fontColor(this.order === i ? PRIMARY : '#796456')
              .onClick(() => {
                this.order = i
                this.refresh()
              })
          }, (name: string) => name)
        }.padding({ left: 17, right: 17 }).width('100%').height(52)
        List({ scroller: this.list, space: 12 }) {
          LazyForEach(this.data, (item: Recipe) => {
            ListItem() { this.recipeRow(item) }
          }, (item: Recipe) => item.id)
        }.layoutWeight(1).width('100%').padding({ left: 14, right: 14 }).cachedCount(3)
        .contentEndOffset(16).scrollBar(BarState.Off)
      }.width('100%').height('100%')
      .linearGradient({ direction: GradientDirection.Bottom, colors: [['#FFF1DE', 0], ['#FBF8F4', 0.3]] })
      .bindSheet($$this.showTags, this.tagSheet(), { height: '62%', backgroundColor: '#FFFCF9' })
    }
    .title('全部分类')
    .backgroundColor('#FFF1DE')
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
      const tag: string = typeof ctx.pathInfo.param === 'string' ? ctx.pathInfo.param : ''
      const group: number = Discovery.dimensionOf(tag)
      this.select(group >= 0 ? group : 0, group >= 0 ? tag : '')
    })
    .onShown(() => { this.reveal() })
  }
}
