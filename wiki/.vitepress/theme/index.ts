import DefaultTheme from 'vitepress/theme'
import Layout from './Layout.vue'
import DemoVideo from './components/DemoVideo.vue'
import DownloadCenter from './components/DownloadCenter.vue'
import Screenshot from './components/Screenshot.vue'
import ScreenshotGrid from './components/ScreenshotGrid.vue'

export default {
  extends: DefaultTheme,
  Layout,
  enhanceApp({ app }) {
    app.component('DemoVideo', DemoVideo)
    app.component('DownloadCenter', DownloadCenter)
    app.component('Screenshot', Screenshot)
    app.component('ScreenshotGrid', ScreenshotGrid)
  },
}
