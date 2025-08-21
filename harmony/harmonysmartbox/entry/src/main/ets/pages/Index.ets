import { BottomTabBar } from '../common/BottomTabBar'
import { HomePage } from './home'
import { BoxPage } from './box'
import { MessagePage } from './message'
import { ProfilePage } from './profile'
import { AiPage } from './ai'

@Entry
@Component
struct MainPage {
  @State selectedIndex: number = 0;

  build() {
    Column() {

      if (this.selectedIndex === 0) {
        HomePage()
      } else if (this.selectedIndex === 1) {
        BoxPage()
      } else if (this.selectedIndex === 2) {
        AiPage()
      } else if (this.selectedIndex === 3) {
        MessagePage()
      } else if (this.selectedIndex === 4) {
        ProfilePage()
      }
      BottomTabBar({ 
        selectedIndex: this.selectedIndex,
        onTabChange: (idx: number) => {
          this.selectedIndex = idx;
        }
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.White)
  }
}