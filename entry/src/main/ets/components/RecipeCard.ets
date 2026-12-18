import { FavoritesStore } from '../model/FavoritesStore'
import { Discovery } from '../model/Discovery'
import { Recipe } from '../model/Recipe'
import { RecipeMatch } from '../model/RecipeQuery'
import { RecipeImage } from './RecipeImage'

const COLOR_PRIMARY: string = '#C4431D'
const COLOR_TEXT_MAIN: string = '#29231F'
const COLOR_TEXT_SUB: string = '#686560'

@Component
export struct RecipeCard {
  recipe: Recipe = new Recipe('', '', '', [], [], '', 0, '')
  matchInfo: RecipeMatch | null = null
  onItemClick: (recipe: Recipe) => void = (recipe: Recipe) => {}

  @StorageProp('favoriteIds') favorites: string[] = []

  build() {
    Column() {
      Stack({ alignContent: Alignment.TopEnd }) {
        RecipeImage({
          imageUrl: this.recipe.imageUrl, label: this.recipe.name, category: this.recipe.category,
          imgHeight: 132, radius: 0
        })
        Row() {
          SymbolGlyph(this.favorites.includes(this.recipe.id) ? $r('sys.symbol.heart_fill') : $r('sys.symbol.heart'))
            .fontSize(18).fontColor([this.favorites.includes(this.recipe.id) ? COLOR_PRIMARY : '#513A2A'])
        }.width(34).height(34).backgroundColor('#F2FFFFFF').borderRadius(17).justifyContent(FlexAlign.Center)
        .margin(8).accessibilityText((this.favorites.includes(this.recipe.id) ? '取消收藏' : '收藏') + this.recipe.name)
        .onClick(() => { FavoritesStore.peek()?.toggle(this.recipe.id) })
      }.width('100%')
      Column({ space: 6 }) {
        Text(this.recipe.name)
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(COLOR_TEXT_MAIN)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
        Row({ space: 4 }) {
          SymbolGlyph($r('sys.symbol.clock')).fontSize(13).fontColor([COLOR_TEXT_SUB])
          Text(this.recipe.cookingTime).fontSize(12).fontColor(COLOR_TEXT_SUB).maxLines(1)
          Text('·').fontSize(12).fontColor(COLOR_TEXT_SUB)
          Text(this.recipe.difficulty <= 2 ? '简单' : this.recipe.difficulty === 3 ? '中等' : '进阶')
            .fontSize(12).fontColor(COLOR_TEXT_SUB).maxLines(1)
        }.width('100%')
        Text(Discovery.caption(this.recipe.id)).fontSize(12).fontColor(COLOR_PRIMARY)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')
        if (this.matchInfo !== null && this.matchInfo.coverage >= 0) {
          Column({ space: 3 }) {
            Text(this.matchInfo.coverage === 1 ? '主料齐全' :
              '主料匹配 ' + Math.round(this.matchInfo.coverage * 100) + '%')
              .fontSize(12)
              .fontColor(this.matchInfo.coverage >= 1 ? '#207455' : '#AD491E')
            if (this.matchInfo.missingMains.length > 0) {
              Text('还缺 ' + this.matchInfo.missingMains.join('、'))
                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                .fontSize(12)
                .fontColor(COLOR_TEXT_SUB)
            }
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')
        }
      }
      .alignItems(HorizontalAlign.Start)
      .padding(10)
      .width('100%')
    }
    .width('100%')
    .borderRadius(16)
    .backgroundColor(Color.White)
    .clip(true)
    .onClick(() => {
      this.onItemClick(this.recipe)
    })
  }
}
