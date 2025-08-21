import window from '@ohos.window';
import { abilityAccessCtrl, Permissions } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';

// 语音识别实例接口定义
interface SpeechRecognizerInstance {
  initialized: boolean;
}

@Entry
@Component
export struct AiPage {
  @State inputValue: string = '';
  @State isDeepThinking: boolean = false;
  @State currentWordIndex: number = 0;
  @State wordOpacity: number = 1;
  @State wordTranslateY: number = 0;
  @State suggestedQuestions: string[] = [
    '阿莫西林',
    '布洛芬小孩能吃吗',
    '蒙脱石散',
    '皮炎平',
    '夏日防暑',
    '养胃注意啥',
    '怀孕可以喝咖啡吗',
    '处方药和非处方药',
    '抗生素可以多吃吗',
    '药效不好可以换药吗',
    '药的剂量可以自行调整吗',
  ];
  @State isRecording: boolean = false;
  @State recordingText: string = '长按进行语音输入';
  @State hasPermission: boolean = false;

  private words: string[] = ['药品', '病症', '处方', '医嘱', '用量', '用法', '禁忌'];
  private colors: string[] = ['#FF6B6B', '#4ECDC4', '#45B7D1', '#96CEB4', '#FFEAA7', '#DDA0DD', '#98D8C8'];
  private timer: number = -1;
  private speechRecognizerInstance: SpeechRecognizerInstance | null = null;
  private currentSessionId: string = 'session_' + Date.now();

  aboutToAppear() {
    let windowClass = window.getLastWindow(getContext(this));
    windowClass.then((window) => {
      window.setWindowSystemBarProperties({
        statusBarColor: '#FFFFFF',
        statusBarContentColor: '#000000',
        navigationBarColor: '#FFFFFF',
        navigationBarContentColor: '#000000'
      });
    });
    // 启动词语切换动画
    this.startWordAnimation();
    // 检查并申请麦克风权限
    this.checkAndRequestPermission();
    // 初始化语音识别
    this.initSpeechRecognizer();
  }

  aboutToDisappear() {
    // 清理定时器
    if (this.timer !== -1) {
      clearInterval(this.timer);
    }
    // 清理语音识别资源
    this.destroySpeechRecognizer();
  }

  private startWordAnimation() {
    this.timer = setInterval(() => {
      // 淡出动画
      animateTo({ duration: 500, curve: Curve.EaseInOut }, () => {
        this.wordOpacity = 0;
        this.wordTranslateY = -20;
      });
      
      // 切换词语
      setTimeout(() => {
        this.currentWordIndex = (this.currentWordIndex + 1) % this.words.length;
        this.wordTranslateY = 20;
        
        // 淡入动画
        animateTo({ duration: 500, curve: Curve.EaseInOut }, () => {
          this.wordOpacity = 1;
          this.wordTranslateY = 0;
        });
      }, 500);
    }, 2000); // 每2秒
  }

  // 工具函数：将数组分组
  private groupArray(arr: string[], size: number): string[][] {
    let result: string[][] = [];
    let i = 0;
    while (i < arr.length) {
      let group: string[] = [];
      for (let j = 0; j < size && i < arr.length; j++, i++) {
        group.push(arr[i]);
      }
      result.push(group);
    }
    return result;
  }

  // 按每页 12 个元素分页
  private pageArray(arr: string[]): string[][] {
    return this.groupArray(arr, 12);
  }

  // 检查并申请麦克风权限
  private async checkAndRequestPermission(): Promise<void> {
    try {
      const atManager = abilityAccessCtrl.createAtManager();
      const permission: Permissions = 'ohos.permission.MICROPHONE';
      const grantStatus = await atManager.checkAccessToken(getContext().applicationInfo.accessTokenId, permission);
      
      if (grantStatus === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED) {
        this.hasPermission = true;
      } else {
        // 申请权限
        const result = await atManager.requestPermissionsFromUser(getContext(), [permission]);
        if (result.authResults[0] === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED) {
          this.hasPermission = true;
        }
      }
    } catch (error) {
      console.error('检查麦克风权限失败:', error);
    }
  }

  // 初始化语音识别（模拟实现）
  private async initSpeechRecognizer(): Promise<void> {
    try {
      // 模拟语音识别初始化
      this.speechRecognizerInstance = {
        initialized: true
      } as SpeechRecognizerInstance;
      console.info('语音识别模拟初始化完成');
    } catch (error) {
      console.error('初始化语音识别失败:', error);
    }
  }

  // 销毁语音识别
  private destroySpeechRecognizer(): void {
    if (this.speechRecognizerInstance) {
      try {
        this.speechRecognizerInstance = null;
        console.info('语音识别资源已清理');
      } catch (error) {
        console.error('销毁语音识别失败:', error);
      }
    }
  }

  // 开始语音识别（模拟实现）
  private startSpeechRecognition(): void {
    if (!this.hasPermission) {
      console.warn('没有麦克风权限');
      this.recordingText = '需要麦克风权限';
      setTimeout(() => {
        this.recordingText = '长按进行语音输入';
      }, 2000);
      return;
    }
    
    if (!this.speechRecognizerInstance) {
      console.warn('语音识别未初始化');
      return;
    }
    
    try {
      this.isRecording = true;
      this.recordingText = '正在聆听...';
      
      // 模拟语音识别过程
      setTimeout(() => {
        if (this.isRecording) {
          // 模拟识别结果
          const mockResults = ['阿莫西林的作用是什么', '布洛芬的用法用量', '感冒了怎么办', '头痛吃什么药'];
          const randomResult = mockResults[Math.floor(Math.random() * mockResults.length)];
          this.inputValue = randomResult;
          this.isRecording = false;
          this.recordingText = '识别完成';
          setTimeout(() => {
            this.recordingText = '长按进行语音输入';
          }, 1000);
        }
      }, 2000);
      
    } catch (error) {
      console.error('开始语音识别失败:', error);
      this.isRecording = false;
      this.recordingText = '启动失败，请重试';
      setTimeout(() => {
        this.recordingText = '长按进行语音输入';
      }, 2000);
    }
  }

  // 停止语音识别
  private stopSpeechRecognition(): void {
    if (this.isRecording) {
      try {
        this.isRecording = false;
        this.recordingText = '识别已停止';
        setTimeout(() => {
          this.recordingText = '长按进行语音输入';
        }, 1000);
      } catch (error) {
        console.error('停止语音识别失败:', error);
      }
    }
  }

  build() {
    Column() {
      // 顶部标题栏
      Row() {
        // 左侧菜单
        Image($r('app.media.menu_icon'))
          .width(24)
          .height(24)
          .margin({ left: 20 })
        Blank().flexGrow(1)
        // 中间标题
        Row() {
          Text('D')
            .fontSize(28)
            .fontWeight(FontWeight.Bold)
            .fontColor('#6366F1')
          Text('知道')
            .fontSize(18)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('sys.color.black'))
        }
        .alignItems(VerticalAlign.Center)
        // 再次留空，使左右空白对称
        Blank().flexGrow(1)
        // 右侧加号
        Image($r('app.media.add_icon'))
          .width(24)
          .height(24)
          .margin({ right: 20 })
      }
      .width('100%')
      .height(50)
      .justifyContent(FlexAlign.Center)
      .alignItems(VerticalAlign.Center)
      .backgroundColor($r('sys.color.comp_background_list_card'))

      // 主标题
      Column() {
        Text('您的专属医药AI助手')
          .fontSize(30)
          .fontWeight(FontWeight.Bold)
          .margin({ top: 60, bottom: 20 })
        Row() {
          Text('我可以解答')
            .fontSize(30)
            .fontWeight(FontWeight.Bold)
          // 动态词语
          Text(this.words[this.currentWordIndex])
            .fontSize(30)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.colors[this.currentWordIndex])
            .opacity(this.wordOpacity)
            .translate({ y: this.wordTranslateY })
            .margin({ left: 4 })
          Text('问题')
            .margin({left: 4})
            .fontSize(30)
            .fontWeight(FontWeight.Bold)
        }
        .alignItems(VerticalAlign.Center)
        .justifyContent(FlexAlign.Center)
      }
      .alignItems(HorizontalAlign.Center)
      .margin({ bottom: 40 })

      // 输入区域：上输入框，下深度思考+发送按钮
      Column() {
        // 输入框独占一行
        TextInput({ placeholder: '输入提问内容...', text: this.inputValue })
          .backgroundColor($r('sys.color.comp_background_list_card'))
          .placeholderColor('#999999')
          .height(40)
          .fontSize(16)
          .padding({ left: 16, right: 8 })
          .borderRadius(20)
          .onChange((value: string) => {
            this.inputValue = value;
          })
          .margin({ bottom: 8 })
        // 下方：深度思考+开关（左），发送按钮（右）
        Row() {
          Row() {
            Text('深度思考')
              .fontSize(14)
              .fontColor('#666666')
              .margin({ right: 4 })
            Toggle({ type: ToggleType.Switch, isOn: this.isDeepThinking })
              .selectedColor('#7C4DFF')
              .switchPointColor(Color.White)
              .width(36)
              .height(20)
              .onChange((isOn: boolean) => {
                this.isDeepThinking = isOn;
              })
          }
          .alignItems(VerticalAlign.Center)
          .justifyContent(FlexAlign.Start)
          .flexGrow(1)
          // 发送按钮
          Button() {
            Image($r('app.media.send_icon'))
              .width(20)
              .height(20)
          }
          .width(40)
          .height(40)
          .backgroundColor('#F5F5F5')
          .borderRadius(20)
        }
        .width('100%')
      }
      .width('90%')
      .padding({ top: 8, bottom: 8, left: 12, right: 12 })
      .borderRadius(28)
      .border({ width: 2, color: '#A68EFF' })
      .backgroundColor($r('sys.color.comp_background_list_card'))
      .alignSelf(ItemAlign.Center)
      .margin({ bottom: 12 })

      // 语音识别按钮
      Button() {
        Row() {
          Image($r('app.media.audioinput'))
            .width(20)
            .height(20)
            .fillColor(this.isRecording ? Color.White : '#666666')
          Text(this.recordingText)
            .fontSize(14)
            .fontColor(this.isRecording ? Color.White : '#666666')
            .margin({ left: 8 })
        }
        .alignItems(VerticalAlign.Center)
        .justifyContent(FlexAlign.Center)
      }
      .width('90%')
      .height(48)
      .backgroundColor(this.isRecording ? '#7C4DFF' : '#F5F5F5')
      .borderRadius(24)
      .alignSelf(ItemAlign.Center)
      .margin({ bottom: 24 })
      .gesture(
        LongPressGesture({ repeat: false })
          .onAction((event: GestureEvent) => {
            this.startSpeechRecognition();
          })
          .onActionEnd(() => {
            this.stopSpeechRecognition();
          })
      )

      // AI助手提示 左对齐
      Row() {
        Image($r('app.media.bubble_icon'))
          .width(20)
          .height(20)
        Text('您可以试试这样问我')
          .fontSize(14)
          .fontColor('#666666')
          .margin({ left: 8 })
      }
      .width('90%')
      .margin({ left: '5%', bottom: 8 })
      .alignItems(VerticalAlign.Center)
      .justifyContent(FlexAlign.Start)

      // 隐藏滚动条
      Scroll() {
        Row() {
          ForEach(this.pageArray(this.suggestedQuestions), (page: string[]) => {
            // 每一页3 行 x 4 列
            Column() {
              ForEach(this.groupArray(page, 4), (rowData: string[]) => {
                Row() {
                  ForEach(rowData, (question: string) => {
                    Row() {
                      Text(question)
                        .fontSize(14)
                        .fontColor('#333333')
                      Image($r('app.media.add_icon'))
                        .width(14)
                        .height(14)
                        .margin({ left: 2 })
                    }
                    .padding({ left: 14, right: 10, top: 6, bottom: 6 })
                    .margin({ right: 8, bottom: 8 })
                    .borderRadius(16)
                    .backgroundColor('#F5F5F5')
                    .onClick(() => {
                      this.inputValue = question;
                    })
                  })
                }
              })
            }
            .width('100%')
          })
        }
        .padding({ left: '5%', right: '5%' })
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .width('90%')
      .margin({ left: '5%', right: '5%' })
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('sys.color.comp_background_list_card'))
  }
}
