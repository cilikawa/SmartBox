import { HttpUtils, IdentifierData } from '../utils/get';

interface BoxInfo {
  name: string;
  key: string | number;
  k: string | number;
}

@Component
export struct BoxPage {
  @State cloudData: IdentifierData[] = [];
  @State isLoading: boolean = false;
  @State errorMessage: string = '';
  @State lastUpdateTime: string = '';

  aboutToAppear() {
    this.fetchData();
  }

  aboutToDisappear() {}

  async fetchData() {
    try {
      this.isLoading = true;
      this.errorMessage = '';
      const data = await HttpUtils.getCloudData();
      this.cloudData = data;
      this.lastUpdateTime = new Date().toLocaleTimeString();
      this.isLoading = false;
    } catch (error) {
      this.errorMessage = '获取数据失败，请检查网络连接';
      this.isLoading = false;
    }
  }

  getBoxList(): BoxInfo[] {
    let result: BoxInfo[] = [];
    for (let i = 0; i < 4; i++) {
      let nameObj: IdentifierData | undefined = undefined;
      let keyObj: IdentifierData | undefined = undefined;
      let kObj: IdentifierData | undefined = undefined;
      for (let j = 0; j < this.cloudData.length; j++) {
        if (this.cloudData[j].identifier === 'name' + i) {
          nameObj = this.cloudData[j];
        } else if (this.cloudData[j].identifier === 'key' + i) {
          keyObj = this.cloudData[j];
        } else if (this.cloudData[j].identifier === 'k' + i) {
          kObj = this.cloudData[j];
        }
      }
      if (nameObj && keyObj && kObj) {
        result.push({
          name: nameObj.lastValue + '',
          key: keyObj.lastValue,
          k: kObj.lastValue
        });
      }
    }
    return result;
  }

  getDataValue(): string {
    for (let i = 0; i < this.cloudData.length; i++) {
      if (this.cloudData[i].identifier === 'data') {
        return this.cloudData[i].lastValue + '';
      }
    }
    return '';
  }

  build() {
    Column() {
      // 1. 控制中心 - 直接显示在左上角，不加方框
      Text('控制中心')
        .fontSize(32)
        .fontWeight(FontWeight.Bold)
        .fontColor(Color.Black)
        .alignSelf(ItemAlign.Start)
        .margin({ left: 20, top: 20, bottom: 16 })

      // 2. 药盒连接状态
      Column() {
        Row() {
          Text('药盒连接状态')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.Black)
            .layoutWeight(1)
          // 连接状态图标
          Row() {
            Blank()
              .width(8)
              .height(8)
              .backgroundColor(Color.Red)
              .borderRadius(4)
            Text('未连接')
              .fontSize(14)
              .fontColor(Color.Red)
              .margin({ left: 8 })
          }
        }
        .margin({ bottom: 12 })
        Row() {
          Text('连接失败? 查看解决方案 >')
            .fontSize(12)
            .fontColor(Color.Gray)
        }
        .justifyContent(FlexAlign.End)
        .width('100%')
      }
      .padding({ top: 16, bottom: 16, left: 20, right: 20 })
      .backgroundColor(Color.White)
      .borderRadius(16)
      .shadow({ radius: 4, color: Color.Gray, offsetX: 0, offsetY: 2 })
      .margin({ left: 16, right: 16, bottom: 12 })

      // 3. 寻找药盒
      Column() {
        Row() {
          Text('寻找药盒')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.Black)
            .layoutWeight(1)
        }
        .margin({ bottom: 16 })
        Row() {
          Button('开')
            .width(60)
            .height(60)
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .backgroundColor(Color.Green)
            .fontColor(Color.White)
            .borderRadius(30)
        }
        .justifyContent(FlexAlign.Center)
      }
      .padding({ top: 16, bottom: 16, left: 20, right: 20 })
      .backgroundColor(Color.White)
      .borderRadius(16)
      .shadow({ radius: 4, color: Color.Gray, offsetX: 0, offsetY: 2 })
      .margin({ left: 16, right: 16, bottom: 12 })

      // 4. 药盒可视化 - 改为列表方式
      Column() {
        Row() {
          Text('药盒可视化')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.Black)
            .layoutWeight(1)
          Button('放药')
            .width(60)
            .height(32)
            .fontSize(14)
            .backgroundColor(Color.Green)
            .fontColor(Color.White)
            .borderRadius(8)
            .margin({ right: 8 })
          Button('刷新')
            .width(60)
            .height(32)
            .fontSize(14)
            .backgroundColor(Color.Gray)
            .fontColor(Color.White)
            .borderRadius(8)
            .onClick(() => {
              this.fetchData();
            })
        }
        .margin({ bottom: 16 })

        if (this.isLoading) {
          Column() {
            LoadingProgress()
              .width(32)
              .height(32)
              .margin({ bottom: 16 })
            Text('正在连接云端...')
              .fontSize(16)
              .fontColor(Color.Gray)
          }
          .justifyContent(FlexAlign.Center)
          .margin({ top: 20, bottom: 20 })
        } else if (this.errorMessage) {
          Text(this.errorMessage)
            .fontSize(14)
            .fontColor(Color.Red)
            .margin({ top: 20, bottom: 20 })
        } else {
          // 药盒列表 - 改为列表方式，可以上下滑动
          Scroll() {
            Column() {
              ForEach(this.getBoxList(), (item: BoxInfo, idx: number) => {
                Column() {
                  this.MedicineBoxCard(item, idx + 1)
                }
                .margin({ bottom: 12 })
              })
            }
            .width('100%')
          }
          .scrollBar(BarState.Off)
          .layoutWeight(1)
        }
      }
      .padding({ top: 16, bottom: 16, left: 20, right: 20 })
      .backgroundColor(Color.White)
      .borderRadius(16)
      .shadow({ radius: 4, color: Color.Gray, offsetX: 0, offsetY: 2 })
      .margin({ left: 16, right: 16, bottom: 12 })
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.White)
    .expandSafeArea()
  }

  @Builder
  MedicineBoxCard(box: BoxInfo, index: number) {
    Column() {
      // 药盒编号标签 - 左上角，加粗增大
      Row() {
        Text(`药盒${index}`)
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.Black)
        Blank()
      }
      .width('100%')
      .margin({ bottom: 12 })

      // 主要内容区域 - 图片在左，信息在右
      Row() {
        // 图片占位 - 左对齐
        Column() {
          Text('图片')
            .fontSize(12)
            .fontColor(Color.Gray)
        }
        .width(80)
        .height(80)
        .backgroundColor('#E0E0E0')
        .borderRadius(8)
        .justifyContent(FlexAlign.Center)
        .margin({ right: 16 })

        // 药品信息 - 右侧，与图片高度一致
        Column() {
          Text(box.name)
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.Black)
            .margin({ bottom: 8 })
          Text(box.key + '')
            .fontSize(16)
            .fontColor(Color.Green)
            .margin({ bottom: 8 })
          Text('1次' + box.k + '片')
            .fontSize(14)
            .fontColor(Color.Gray)
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
        .justifyContent(FlexAlign.Center)
      }
      .width('100%')
      .margin({ bottom: 12 })

      // 修改按钮 - 最下面
      Row() {
        Button('修改')
          .width(80)
          .height(36)
          .fontSize(14)
          .backgroundColor(Color.Gray)
          .fontColor(Color.White)
          .borderRadius(8)
      }
      .justifyContent(FlexAlign.End)
      .width('100%')
    }
    .width('100%')
    .padding(16)
    .backgroundColor(Color.White)
    .borderRadius(12)
    .shadow({ radius: 2, color: Color.Gray, offsetX: 0, offsetY: 1 })
  }
}
