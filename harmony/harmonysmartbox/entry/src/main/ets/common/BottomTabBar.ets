class TabItem {
  iconSelected: Resource;
  iconUnselected: Resource;
  text: string;
  constructor(iconSelected: Resource, iconUnselected: Resource, text: string) {
    this.iconSelected = iconSelected;
    this.iconUnselected = iconUnselected;
    this.text = text;
  }
}

@Component
export struct BottomTabBar {
  @Prop selectedIndex: number = 0;
  onTabChange?: (idx: number) => void;

  private tabList: TabItem[] = [
    new TabItem($r('app.media.home'), $r('app.media.n_home'), '首页'),
    new TabItem($r('app.media.box'), $r('app.media.n_box'), '药盒'),
    new TabItem($r('app.media.tab_ai'), $r('app.media.ai'), 'D知道'),
    new TabItem($r('app.media.message'), $r('app.media.n_message'), '消息'),
    new TabItem($r('app.media.profiles'), $r('app.media.n_profiles'), '我的')
  ];

  build() {
    Row() {
      ForEach(this.tabList, (item: TabItem, index: number) => {
        Column() {
          Image(this.selectedIndex === index ? item.iconSelected : item.iconUnselected)
            .width(28).height(28)
            .scale({ x: this.selectedIndex === index ? 1.1 : 1.0, y: this.selectedIndex === index ? 1.1 : 1.0 })
            .animation({
              duration: 300,
              curve: Curve.EaseInOut,
              iterations: 1,
              playMode: PlayMode.Normal
            })
          Text(item.text)
            .fontSize(this.selectedIndex === index ? 15 : 14)
            .fontColor(this.selectedIndex === index ? $r('app.color.tab_selected') : $r('app.color.tab_unselected'))
            .animation({
              duration: 300,
              curve: Curve.EaseInOut,
              iterations: 1,
              playMode: PlayMode.Normal
            })
        }
        .width('20%')
        .alignItems(HorizontalAlign.Center)
        .padding({ top: 8, bottom: 8 })
        .onClick(() => {
          if (this.selectedIndex !== index && this.onTabChange) {
            // 添加点击动画
            animateTo({ 
              duration: 200, 
              curve: Curve.FastOutSlowIn 
            }, () => {
              this.onTabChange?.(index);
            });
          }
        })
      }, (item: TabItem) => item.text)
    }
    .height(60)
    .backgroundColor(Color.White)
    .border({ width: { top: 1 }, color: $r('app.color.tab_divider') })
    .alignItems(VerticalAlign.Center)
    .position({ x: 0, y: '100%' })
    .translate({ y: -50 })
    .width('100%')
    .zIndex(999)
  }
}