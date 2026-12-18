import { ShoppingItem, ShoppingListStore } from '../model/ShoppingListStore'

const COLOR_PRIMARY: string = '#C4431D'

@Builder
export function ShoppingListPageBuilder() {
  ShoppingListPage()
}

/**
 * 采购清单页: 已购勾选 + 删除 + 清除已购/清空, 数据由 ShoppingListStore 持久化
 */
@Component
struct ShoppingListPage {
  @StorageProp('shoppingItems') items: ShoppingItem[] = []

  private checkedCount(): number {
    let n: number = 0
    for (const item of this.items) {
      if (item.checked) {
        n++
      }
    }
    return n
  }

  private confirmClearChecked(): void {
    this.getUIContext().showAlertDialog({
      title: '清除已购',
      message: '将删除清单中所有已勾选的条目。',
      autoCancel: true,
      alignment: DialogAlignment.Center,
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '确认',
        fontColor: COLOR_PRIMARY,
        action: () => {
          const store: ShoppingListStore | null = ShoppingListStore.peek()
          if (store !== null) {
            store.clearChecked()
          }
        }
      }
    })
  }

  private confirmClearAll(): void {
    this.getUIContext().showAlertDialog({
      title: '清空采购清单',
      message: '将删除清单中的全部条目，且无法恢复。',
      autoCancel: true,
      alignment: DialogAlignment.Center,
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '确认',
        fontColor: COLOR_PRIMARY,
        action: () => {
          const store: ShoppingListStore | null = ShoppingListStore.peek()
          if (store !== null) {
            store.clearAll()
          }
        }
      }
    })
  }

  @State pendingOnly: boolean = false
  @State draft: string = ''
  @State hint: string = ''

  private visibleItems(): ShoppingItem[] {
    if (this.pendingOnly) {
      return this.items.filter((item: ShoppingItem): boolean => !item.checked)
    }
    return this.items
  }

  private addItem(): void {
    const store: ShoppingListStore | null = ShoppingListStore.peek()
    if (!store || !store.addManual(this.draft)) {
      this.hint = '请一次输入一种食材，例如「鸡蛋 3个」'
      return
    }
    this.draft = ''
    this.hint = ''
    this.getUIContext().getFocusController().clearFocus()
    try {
      this.getUIContext().getPromptAction().showToast({ message: '已更新采购清单' })
    } catch {
      this.hint = '已更新采购清单'
    }
  }

  @Builder
  progressHeader() {
    Column({ space: 12 }) {
      Row() {
        Text(this.items.length === 0 ? '今天要买什么？' :
          this.checkedCount() === this.items.length ? '都买齐了' : '还差 ' + (this.items.length - this.checkedCount()) + ' 项')
          .fontSize(21).fontWeight(FontWeight.Bold).fontColor('#40291A').layoutWeight(1)
          .minFontSize(15).maxLines(1)
        if (this.items.length > 0) {
          Text('已购 ' + this.checkedCount() + ' / ' + this.items.length).fontSize(14).fontColor('#704F39')
        }
      }.width('100%')
      if (this.items.length > 0) {
        Progress({ value: this.checkedCount(), total: this.items.length, type: ProgressType.Linear })
          .width('100%').color('#C4431D').backgroundColor('#F3DFCA').height(6)
      }
      Row({ space: 8 }) {
        TextInput({ placeholder: '食材和用量，如牛奶 250ml', text: this.draft })
          .height(44).layoutWeight(1).fontSize(14).maxLength(36).backgroundColor(Color.White)
          .enterKeyType(EnterKeyType.Done)
          .onChange((text: string) => {
            this.draft = text
            this.hint = ''
          }).onSubmit(() => { this.addItem() })
        Button('添加').height(44).fontSize(15).backgroundColor(COLOR_PRIMARY).enabled(this.draft.trim().length > 0)
          .onClick(() => { this.addItem() })
      }.width('100%')
      if (this.hint !== '') {
        Text(this.hint).fontSize(13).fontColor('#9A3217').width('100%')
      }
    }.width('100%').padding(16).backgroundColor('#FFF0DC').borderRadius(20)
  }

  @Builder
  itemRow(item: ShoppingItem) {
    Row({ space: 10 }) {
      Checkbox({ name: item.key() }).select(item.checked).selectedColor('#39724A')
        .width(22).height(22).accessibilityText(item.name + ' ' + item.amountText)
        .onChange((value: boolean) => { ShoppingListStore.peek()?.setChecked(item.key(), value) })
      Column({ space: 5 }) {
        Text(item.name).fontSize(16).fontWeight(FontWeight.Medium)
          .fontColor(item.checked ? '#87786D' : '#382519')
          .decoration({ type: item.checked ? TextDecorationType.LineThrough : TextDecorationType.None })
          .width('100%')
        Text(item.amountText || '适量').fontSize(15).fontWeight(FontWeight.Medium)
          .fontColor(item.checked ? '#65745E' : COLOR_PRIMARY).width('100%')
        if (item.fromRecipe !== '') {
          Text(item.fromRecipe).fontSize(12).fontColor('#79695E').maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')
        }
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)
      .onClick(() => { ShoppingListStore.peek()?.setChecked(item.key(), !item.checked) })
      Text('删除').height(44).width(44).textAlign(TextAlign.Center).fontSize(14).fontColor('#80695A')
        .accessibilityText('删除' + item.name)
        .onClick(() => {
          this.getUIContext().showAlertDialog({
            title: '删除这项食材？',
            message: item.name + '  ' + item.amountText,
            primaryButton: { value: '取消', action: () => {} },
            secondaryButton: { value: '删除', fontColor: COLOR_PRIMARY, action: () => {
              ShoppingListStore.peek()?.removeItem(item.key())
            } }
          })
        })
    }.width('100%').padding({ left: 14, right: 8, top: 12, bottom: 12 })
    .backgroundColor(Color.White).borderRadius(16)
  }

  build() {
    NavDestination() {
      Column() {
        List({ space: 10 }) {
          ListItem() {
            this.progressHeader()
          }
          if (this.items.length > 0) {
            ListItem() {
              Row({ space: 8 }) {
                Text('全部 ' + this.items.length).height(40).padding({ left: 14, right: 14 }).borderRadius(20)
                  .backgroundColor(!this.pendingOnly ? '#482E20' : Color.White)
                  .fontColor(!this.pendingOnly ? Color.White : '#654E3E').fontSize(14)
                  .onClick(() => { this.pendingOnly = false })
                Text('待购 ' + (this.items.length - this.checkedCount())).height(40).padding({ left: 14, right: 14 })
                  .borderRadius(20).backgroundColor(this.pendingOnly ? '#482E20' : Color.White)
                  .fontColor(this.pendingOnly ? Color.White : '#654E3E').fontSize(14)
                  .onClick(() => { this.pendingOnly = true })
              }.width('100%')
            }
          }
          if (this.items.length === 0 || (this.pendingOnly && this.checkedCount() === this.items.length)) {
            ListItem() {
              Column({ space: 10 }) {
                SymbolGlyph($r('sys.symbol.cart')).fontSize(36).fontColor(['#B96239'])
                Text(this.items.length === 0 ? '采购清单还是空的' : '所有食材都买齐了')
                  .fontSize(18).fontWeight(FontWeight.Bold).fontColor('#40291A')
                Text(this.items.length === 0 ? '在上方输入食材，或从菜谱详情加入缺少的用料。' : '点「全部」可以查看和修改已购食材。')
                  .fontSize(14).lineHeight(22).fontColor('#775F4D').textAlign(TextAlign.Center)
              }.width('100%').padding({ top: 42, left: 20, right: 20 })
            }
          }
          ForEach(this.visibleItems(), (item: ShoppingItem) => {
            ListItem() {
              this.itemRow(item)
            }
          }, (item: ShoppingItem) => JSON.stringify([item.key(), item.checked.toString(), item.amountText, item.fromRecipe]))
        }.width('100%').layoutWeight(1).padding({ left: 14, right: 14, top: 10 }).contentEndOffset(16)
        if (this.items.length > 0) {
          Row({ space: 12 }) {
            Button('清除已购').fontSize(15).fontColor('#674630').backgroundColor('#F7EDE3')
              .height(44).layoutWeight(1).enabled(this.checkedCount() > 0)
              .onClick(() => { this.confirmClearChecked() })
            Button('清空清单').fontSize(15).fontColor('#A63717').backgroundColor('#FFF0E8')
              .height(44).layoutWeight(1).onClick(() => { this.confirmClearAll() })
          }.width('100%').padding({ left: 16, right: 16, top: 10, bottom: 12 }).backgroundColor(Color.White)
        }
      }.width('100%').height('100%')
    }.title('采购清单').backgroundColor('#FBF8F4')
  }
}
