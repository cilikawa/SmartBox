interface FunctionItem {
  icon: ResourceStr
  title: string
  color: string
}

interface DateItem {
  day: number
  date: number
  isToday: boolean
}

@Component
export struct HomePage {
  @State selectedDate: number = new Date().getDate()
  @State selectedBoxIndex: number = 0
  @State searchText: string = ''
  @State dateList: DateItem[] = []
  private boxList: string[] = ['药盒 1']
  
  aboutToAppear() {
    this.initializeDates()
  }
  
  initializeDates() {
    const today = new Date()
    const currentDate = today.getDate()
    this.dateList = []
    
    // 生成从今天开始的7天日期
    for (let i = 0; i < 7; i++) {
      const date = new Date(today)
      date.setDate(today.getDate() + i)
      this.dateList.push({
        day: date.getDate(),
        date: date.getDate(),
        isToday: i === 0
      })
    }
  }
  
  private functionItems: FunctionItem[] = [
    { icon: $r('app.media.capsule'), title: '用药提醒', color: '#4CAF50' },
    { icon: $r('app.media.report'), title: '健康报告', color: '#2196F3' },
    { icon: $r('app.media.drugbox'), title: '药盒详细', color: '#4CAF50' },
    { icon: $r('app.media.doctor'), title: '问问医生', color: '#2196F3' },
    { icon: $r('app.media.druglog'), title: '用药记录', color: '#4CAF50' },
    { icon: $r('app.media.aidrug'), title: 'AI识药', color: '#2196F3' },
    { icon: $r('app.media.drugmatching'), title: '药品搭配', color: '#4CAF50' },
    { icon: $r('app.media.instructions'), title: '查说明书', color: '#2196F3' }
  ]

  build() {
    Stack() {
      Column() {
        // 顶部绿色背景区域
        Column() {
          // 顶部标题栏
          Row() {
            Text('嗨~小段同学')
              .fontSize(24)
              .fontWeight(FontWeight.Bold)
              .fontColor(Color.White)

            Blank()

            // 药盒选择
            Row() {
              Text(this.boxList[this.selectedBoxIndex])
                .fontSize(16)
                .fontColor('#333333')
              Image($r('app.media.next'))
                .width(12)
                .height(8)
                .margin({ left: 4 })
            }
            .padding({ left: 16, right: 16, top: 8, bottom: 8 })
            .backgroundColor('#E8F5E9')
            .borderRadius(20)
            .onClick(() => {
              // 处理药盒选择
            })

            // 用户头像
            Image($r('app.media.defaultpicture'))
              .width(40)
              .height(40)
              .borderRadius(20)
              .margin({ left: 16 })
          }
          .width('100%')
          .padding({ left: 20, right: 20, top: 12, bottom: 12 })

          // 提示文字
          Text('记得按时吃药~')
            .fontSize(16)
            .fontColor(Color.White)
            .width('100%')
            .padding({ left: 20, top: 8, bottom: 16 })

          // 搜索框
          Row() {
            Image($r('app.media.search'))
              .width(20)
              .height(20)
              .fillColor('#999999')

            TextInput({ placeholder: '搜索功能/状态/文章', text: this.searchText })
              .backgroundColor(Color.Transparent)
              .fontSize(14)
              .placeholderColor('#CCCCCC')
              .fontColor('#333333')
              .layoutWeight(1)
              .margin({ left: 12 })
              .onChange((value: string) => {
                this.searchText = value
              })

            Image($r('app.media.scan'))
              .width(20)
              .height(20)
              .fillColor('#999999')
          }
          .width('100%')
          .height(48)
          .padding({ left: 16, right: 16 })
          .margin({ left: 20, right: 20, bottom: 3 })
          .backgroundColor(Color.White)
          .borderRadius(24)
        }
        .width('100%')
        .backgroundColor('#66BB6A')
        .expandSafeArea()

        // 日期选择器
        Column() {
          Row({ space: 14 }) {
            ForEach(this.dateList, (item: DateItem) => {
              Column() {
                Text(item.day.toString())
                  .fontSize(16)
                  .fontWeight(item.isToday ? FontWeight.Bold : FontWeight.Normal)
                  .fontColor(item.isToday ? Color.White : '#666666')
              }
              .width(36)
              .height(36)
              .backgroundColor(item.isToday ? '#4CAF50' : Color.Transparent)
              .borderRadius(18)
              .justifyContent(FlexAlign.Center)
              .onClick(() => {
                this.selectedDate = item.date
              })
            })
          }
          .width('100%')
          .padding({ top: 8, bottom: 8 })
          .justifyContent(FlexAlign.Center)
        }
        .width('100%')
        .margin({ left: 16, right: 16, top: 0, bottom: 4 })
        .borderWidth({ top: 1, bottom: 1 })
        .borderColor('#E0E0E0')
        .borderRadius(8)

        // 功能图标网格
        Grid() {
          ForEach(this.functionItems, (item: FunctionItem) => {
            GridItem() {
              Column({ space: 4 }) {
                Stack() {
                  Circle()
                    .width(48)
                    .height(48)
                    .fill('#F0F8F0')
                  
                  Image(item.icon)
                    .width(24)
                    .height(24)
                    .fillColor(item.color)
                }

                Text(item.title)
                  .fontSize(12)
                  .fontColor('#333333')
              }
              .padding({ top: 6, bottom: 6 })
              .onClick(() => {
                // 处理功能点击
              })
            }
          })
        }
        .columnsTemplate('1fr 1fr 1fr 1fr')
        .rowsTemplate('1fr 1fr')
        .columnsGap(8)
        .rowsGap(4)
        .padding({ left: 16, right: 16, top: 12 })
        .height(180)
      }
      .width('100%')
      .height('100%')
      .backgroundColor(Color.White)

      // 右下角添加按钮
      Button() {
        Text('+')
          .fontSize(36)
          .fontColor(Color.White)
          .fontWeight(FontWeight.Bold)
      }
      .width(60)
      .height(60)
      .backgroundColor('#4CAF50')
      .borderRadius(30)
      .shadow({ radius: 10, color: '#40000000', offsetX: 0, offsetY: 4 })
      .position({ x: '100%', y: '100%' })
      .markAnchor({ x: 80, y: 140 })
      .onClick(() => {
        // 处理添加按钮点击
      })
    }
    .width('100%')
    .height('100%')
  }
} 