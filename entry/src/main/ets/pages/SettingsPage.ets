import { FavoritesStore } from '../model/FavoritesStore'
import { HistoryStore } from '../model/HistoryStore'
import { ShoppingListStore } from '../model/ShoppingListStore'
import { CookingSessionStore } from '../model/CookingSessionStore'

const COLOR_PRIMARY: string = '#F4511E'

@Builder
export function SettingsPageBuilder() {
  SettingsPage()
}

/**
 * 设置页: 数据管理(各类本地数据清除) + 关于(版本/数据来源/隐私说明)
 */
@Component
struct SettingsPage {
  private pathStack: NavPathStack = new NavPathStack()
  @State showPrivacySheet: boolean = false

  private confirmClear(title: string, message: string, onConfirm: () => void): void {
    this.getUIContext().showAlertDialog({
      title: title,
      message: message,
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
          onConfirm()
        }
      }
    })
  }

  private clearFavorites(): void {
    this.confirmClear('清除收藏', '将删除全部收藏的菜谱，且无法恢复。', () => {
      const store: FavoritesStore | null = FavoritesStore.peek()
      if (store !== null) {
        store.clearAll()
      }
    })
  }

  private clearHistory(): void {
    this.confirmClear('清除浏览历史', '将删除全部浏览记录，且无法恢复。', () => {
      const store: HistoryStore | null = HistoryStore.peek()
      if (store !== null) {
        store.clear()
      }
    })
  }

  private clearShoppingList(): void {
    this.confirmClear('清除采购清单', '将删除采购清单中的全部条目，且无法恢复。', () => {
      const store: ShoppingListStore | null = ShoppingListStore.peek()
      if (store !== null) {
        store.clearAll()
      }
    })
  }

  private clearCookingSession(): void {
    this.confirmClear('结束烹饪进度', '将清除进行中的烹饪会话，进度不再保留。', () => {
      const store: CookingSessionStore | null = CookingSessionStore.peek()
      if (store !== null) {
        store.clear()
      }
    })
  }

  build() {
    NavDestination() {
      Scroll() {
        Column({ space: 12 }) {
          Text('数据管理')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor('#1F2329')
            .width('100%')

          Column() {
            this.settingRow('清除收藏', '删除全部收藏的菜谱', '清除', (): void => {
              this.clearFavorites()
            })
            Divider()
              .color('#F1F2F4')
              .margin({ left: 14, right: 14 })
            this.settingRow('清除浏览历史', '删除全部浏览记录', '清除', (): void => {
              this.clearHistory()
            })
            Divider()
              .color('#F1F2F4')
              .margin({ left: 14, right: 14 })
            this.settingRow('清除采购清单', '删除清单中的全部条目', '清除', (): void => {
              this.clearShoppingList()
            })
            Divider()
              .color('#F1F2F4')
              .margin({ left: 14, right: 14 })
            this.settingRow('结束烹饪进度', '清除进行中的烹饪会话', '结束', (): void => {
              this.clearCookingSession()
            })
          }
          .width('100%')
          .backgroundColor(Color.White)
          .borderRadius(12)

          Text('关于')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor('#1F2329')
            .width('100%')
            .margin({ top: 6 })

          Column({ space: 10 }) {
            Text('手边小厨  ·  1.2.1')
              .fontSize(14)
              .fontColor('#1F2329')
            Text('菜谱数据：整理自开源项目 HowToCook（GitHub），该项目以 Unlicense 协议公开发布。')
              .fontSize(14)
              .fontColor('#4E5969')
              .lineHeight(22)
            Row() {
              Column({ space: 3 }) {
                Text('隐私政策')
                  .fontSize(15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor('#1F2329')
                Text('点击查看《手边小厨隐私政策》全文')
                  .fontSize(12)
                  .fontColor('#A9AEB8')
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              Text('查看')
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(COLOR_PRIMARY)
                .padding({ left: 12, top: 6, bottom: 6 })
            }
            .width('100%')
            .padding({ top: 6, bottom: 4 })
            .onClick(() => {
              this.showPrivacySheet = true
            })
            Text('隐私说明：收藏、想做标记、三餐偏好、浏览历史、采购清单与烹饪进度均仅保存在设备本地。应用不联网、不上传数据、不收集任何个人信息。')
              .fontSize(14)
              .fontColor('#4E5969')
              .lineHeight(22)
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')
          .padding(14)
          .backgroundColor(Color.White)
          .borderRadius(12)
        }
        .alignItems(HorizontalAlign.Start)
        .padding(14)
        .width('100%')
      }
      .width('100%')
      .height('100%')
      .align(Alignment.Top)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .bindSheet($$this.showPrivacySheet, this.privacyPolicyBuilder(), {
        height: SheetSize.LARGE,
        dragBar: true,
        showClose: true
      })
  }
    .title('设置')
    .backgroundColor('#F5F6F8')
    .onReady((ctx: NavDestinationContext) => {
      this.pathStack = ctx.pathStack
    })
  }

  @Builder
  settingRow(title: string, desc: string, actionLabel: string, onAction: () => void) {
    Row() {
      Column({ space: 3 }) {
        Text(title)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor('#1F2329')
        Text(desc)
          .fontSize(12)
          .fontColor('#A9AEB8')
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Text(actionLabel)
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .fontColor(COLOR_PRIMARY)
        .padding({ left: 12, top: 6, bottom: 6 })
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 12, bottom: 12 })
    .onClick(() => {
      onAction()
    })
  }

  /**
   * 隐私政策全文 (半模态展示)
   */
  @Builder
  policySection(sectionTitle: string, sectionBody: string) {
    Text(sectionTitle)
      .fontSize(15)
      .fontWeight(FontWeight.Bold)
      .fontColor('#1F2329')
      .margin({ top: 14 })
    Text(sectionBody)
      .fontSize(14)
      .fontColor('#4E5969')
      .lineHeight(23)
      .margin({ top: 4 })
  }

  @Builder
  privacyPolicyBuilder() {
    Scroll() {
      Column() {
        Text('《手边小厨》隐私政策')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor('#1F2329')
        Text('更新日期：2026年12月17日')
          .fontSize(12)
          .fontColor('#86909C')
          .margin({ top: 4, bottom: 4 })
        Text('《手边小厨》（以下简称"本应用"）非常重视用户个人信息与隐私保护。本政策说明本应用对信息的处理方式，请在使用前仔细阅读并充分理解。')
          .fontSize(14)
          .fontColor('#4E5969')
          .lineHeight(23)
          .margin({ top: 8 })
        this.policySection('一、我们收集哪些信息',
          '本应用不收集任何个人信息。您无需注册或登录，我们也不会获取您的设备标识、位置信息、通讯录、相册、麦克风、摄像头等任何信息或权限。')
        this.policySection('二、本地数据存储',
          '您使用本应用产生的收藏、想做标记、三餐偏好、浏览历史、采购清单、烹饪进度等数据，均仅保存在您设备的本地存储空间（应用沙箱）中，不会上传至任何服务器。「今日三餐」会在本机参考收藏菜谱的菜系、口味和食材来推荐菜品。清空收藏会移除想做标记，三餐偏好可在首页恢复为随心搭配。卸载本应用后，上述数据将被系统自动删除。')
        this.policySection('三、网络与第三方',
          '本应用完全离线运行，不申请网络访问权限，不与任何服务器通信，不集成任何第三方统计、广告或推送组件，不会向任何第三方提供或共享您的数据。')
        this.policySection('四、权限使用',
          '本应用正常运行无需任何用户授权权限。')
        this.policySection('五、未成年人保护',
          '本应用不收集未成年人个人信息。')
        this.policySection('六、政策更新',
          '本政策如有更新，将在应用内以更新后的版本向您展示。')
        this.policySection('七、意见反馈',
          '如您对本政策有任何疑问或建议，可通过应用市场应用详情页留言反馈。')
      }
      .alignItems(HorizontalAlign.Start)
      .padding({ left: 18, right: 18, top: 16, bottom: 32 })
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }
}
