import { webview } from '@kit.ArkWeb'
import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'
import { pasteboard } from '@kit.BasicServicesKit'
import { Session, Exercise } from '../model/Training'

const ROOT: string = 'https://butusun.github.io/training-log-pages/'
const APP_URL: string = ROOT + '?appVersion=0.1.8'
const LOCAL_URL: string = APP_URL + '&_local=1'

@Entry
@Component
struct Index {
  private controller: webview.WebviewController = new webview.WebviewController()
  @State legacy: Session[] = []
  @State legacyRaw: string = ''
  @State legacyVisible: boolean = false
  @State legacyStatus: string = ''
  @State backupCopied: boolean = false
  @State loading: boolean = true
  @State failed: boolean = false
  @State pageFailure: string = ''
  private pageTimer: number = -1
  private fallbackRequested: boolean = false
  @State promptVisible: boolean = false
  @State promptMessage: string = ''
  @State promptValue: string = ''
  private promptResult: JsResult | null = null

  aboutToAppear(): void {
    this.readLegacy()
  }

  private async readLegacy(): Promise<void> {
    try {
      const prefs = await preferences.getPreferences(this.getUIContext().getHostContext() as common.UIAbilityContext, { name: 'training_local_v1' })
      const raw: string = await prefs.get('history', '[]') as string
      this.legacyRaw = raw
      const saved: Session[] = JSON.parse(raw) as Session[]
      if (Array.isArray(saved)) {
        this.legacy = saved
      } else {
        this.legacyStatus = '旧版数据格式异常，原始记录未修改，可复制备份。'
      }
    } catch {
      this.legacyStatus = '旧版记录读取异常，原文件未修改。'
    }
  }

  private async copyLegacy(): Promise<void> {
    // Copy only on explicit request. Never inject legacy data into the web queue.
    try {
      await pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, this.legacyRaw))
      this.backupCopied = true
    } catch {
      this.legacyStatus = '复制失败，旧版原始数据仍保留。'
    }
  }

  private allowed(url: string): boolean {
    const page: string = url.split('#')[0].split('?')[0]
    return page === ROOT || page === ROOT.slice(0, -1) || page === ROOT + 'index.html'
  }

  private clearPageTimer(): void {
    if (this.pageTimer >= 0) {
      clearTimeout(this.pageTimer)
      this.pageTimer = -1
    }
  }

  private isLocalPage(url: string): boolean {
    return this.allowed(url) && (url === LOCAL_URL || url.startsWith(LOCAL_URL + '&'))
  }

  private showLocalPage(reason: string): void {
    this.clearPageTimer()
    if (this.fallbackRequested) return
    this.fallbackRequested = true
    this.pageFailure = reason
    this.failed = false
    this.loading = true
    setTimeout(() => {
      try {
        this.controller.loadUrl(LOCAL_URL + '&netError=' + encodeURIComponent(reason))
      } catch {
        this.failed = true
        this.loading = false
      }
    }, 50)
  }

  private retryOnline(): void {
    this.clearPageTimer()
    this.failed = false
    this.loading = true
    this.fallbackRequested = false
    this.controller.loadUrl(APP_URL + '&retry=' + Date.now().toString())
  }

  private finishPrompt(accept: boolean): void {
    const result: JsResult | null = this.promptResult
    const value: string = this.promptValue
    this.promptResult = null
    this.promptVisible = false
    this.promptValue = ''
    if (result) {
      if (accept) result.handlePromptConfirm(value)
      else result.handleCancel()
    }
  }

  onBackPress(): boolean {
    if (this.promptVisible) {
      this.finishPrompt(false)
      return true
    }
    if (this.legacyVisible) {
      this.legacyVisible = false
      return true
    }
    try {
      if (this.controller.accessBackward()) {
        this.controller.backward()
        return true
      }
    } catch {}
    return false
  }

  @Builder
  recoveryPanel() {
    Column({ space: 10 }) {
      Row() {
        Text('旧版未上传记录').fontSize(19).fontWeight(FontWeight.Bold)
        Blank()
        Button('返回').backgroundColor('#171717').onClick(() => { this.legacyVisible = false })
      }.width('100%')
      Text('此前保存在旧 App 本机的记录仍在原位置。为避免覆盖网页已有记录，不自动导入或上传。你可查看详情、复制备份，再按日期核对。').fontSize(14).fontColor('#595959').width('100%')
      if (this.legacyRaw.length > 0) {
        Button(this.backupCopied ? '已复制备份，可粘贴到备忘录' : '复制原始 JSON 备份').width('100%').backgroundColor('#171717').onClick(() => this.copyLegacy())
      }
      if (this.legacyStatus.length > 0) {
        Text(this.legacyStatus).fontSize(13).fontColor('#595959')
      }
      Scroll() {
        Column({ space: 12 }) {
          ForEach(this.legacy, (record: Session) => {
            Column({ space: 5 }) {
              Text(record.date).fontSize(17).fontWeight(FontWeight.Bold).width('100%')
              ForEach(record.exercises, (exercise: Exercise) => {
                Text(exercise.name + '  ' + exercise.weight + 'kg × ' + exercise.reps + '次 × ' + exercise.sets + '组' + (exercise.rpe === null ? '' : ' · RPE ' + exercise.rpe) + (exercise.note ? ' · ' + exercise.note : ''))
                  .fontSize(14).width('100%')
              })
              if (record.note) {
                Text(record.note).fontSize(13).fontColor('#595959').width('100%')
              }
            }.width('100%').padding(12).backgroundColor('#F5F5F5').borderRadius(10)
          })
        }.width('100%')
      }.layoutWeight(1).width('100%')
    }.padding(18).width('100%').height('100%').backgroundColor(Color.White)
  }

  build() {
    Stack() {
      Column() {
        // The same website fills the app; legacy preferences remain untouched.
        Web({ src: APP_URL, controller: this.controller })
          .javaScriptAccess(true)
          .domStorageAccess(true)
          .cacheMode(CacheMode.Online)
          .fileAccess(false)
          .zoomAccess(false)
          .onLoadIntercept((event) => {
            if (event && event.data.isMainFrame()) return !this.allowed(event.data.getRequestUrl())
            return false
          })
          .onInterceptRequest((event) => {
            if (event && event.request.isMainFrame() && this.isLocalPage(event.request.getRequestUrl())) {
              const response: WebResourceResponse = new WebResourceResponse()
              response.setResponseHeader([{ headerKey: 'Content-Type', headerValue: 'text/html; charset=utf-8' },
                { headerKey: 'Cache-Control', headerValue: 'no-store' }])
              response.setResponseData($rawfile('training-fallback.html'))
              response.setResponseEncoding('utf-8')
              response.setResponseMimeType('text/html')
              response.setResponseCode(200)
              response.setReasonMessage('OK')
              return response
            }
            return null
          })
          .onControllerAttached(() => {
            this.pageTimer = setTimeout(() => { this.showLocalPage('页面连接超时') }, 5000)
          })
          .onPageBegin((event) => {
            this.clearPageTimer()
            this.loading = true
            this.failed = false
            this.fallbackRequested = event ? this.isLocalPage(event.url) : false
            if (!this.fallbackRequested) {
              this.pageTimer = setTimeout(() => { this.showLocalPage('页面连接超时') }, 5000)
            }
          })
          .onPageEnd((event) => {
            if (this.fallbackRequested && event && !this.isLocalPage(event.url)) return
            this.clearPageTimer()
            this.loading = false
          })
          .onErrorReceive((event) => {
            if (!event) return
            const url: string = event.request.getRequestUrl()
            if (!event.request.isMainFrame() && !url.startsWith(ROOT + 'coach.js') && !url.startsWith(ROOT + 'coach.css')) return
            const reason: string = '网络错误 ' + event.error.getErrorCode()
            if (this.isLocalPage(url)) {
              this.pageFailure = reason
              this.failed = true
              this.loading = false
            } else {
              this.showLocalPage(reason)
            }
          })
          .onHttpErrorReceive((event) => {
            if (!event) return
            const url: string = event.request.getRequestUrl()
            if (!event.request.isMainFrame() && !url.startsWith(ROOT + 'coach.js') && !url.startsWith(ROOT + 'coach.css')) return
            const reason: string = 'HTTP ' + event.response.getResponseCode()
            if (this.isLocalPage(url)) {
              this.pageFailure = reason
              this.failed = true
              this.loading = false
            } else {
              this.showLocalPage(reason)
            }
          })
          .onAlert((event) => {
            if (!event) return false
            if (!this.allowed(event.url)) { event.result.handleCancel(); return true }
            this.getUIContext().showAlertDialog({
              message: event.message, autoCancel: false,
              confirm: { value: '确定', action: () => { event.result.handleConfirm() } }
            })
            return true
          })
          .onConfirm((event) => {
            if (!event) return false
            if (!this.allowed(event.url)) { event.result.handleCancel(); return true }
            this.getUIContext().showAlertDialog({
              message: event.message, autoCancel: false,
              primaryButton: { value: '取消', action: () => { event.result.handleCancel() } },
              secondaryButton: { value: '确定', action: () => { event.result.handleConfirm() } },
              cancel: () => { event.result.handleCancel() }
            })
            return true
          })
          .onPrompt((event) => {
            if (!event) return false
            if (!this.allowed(event.url)) { event.result.handleCancel(); return true }
            this.promptMessage = event.message
            this.promptValue = ''
            this.promptResult = event.result
            this.promptVisible = true
            return true
          })
          .width('100%').layoutWeight(1)
      }.width('100%').height('100%').backgroundColor(Color.White)
      if (this.loading && !this.failed) {
        Column({ space: 10 }) {
          LoadingProgress().width(36).height(36).color('#171717')
          Text('正在加载训练记录…').fontSize(14).fontColor('#595959')
        }.padding(20).backgroundColor(Color.White).borderRadius(12)
      }
      if (this.failed) {
        Column({ space: 12 }) {
          Text('暂时无法打开训练网站').fontSize(19).fontWeight(FontWeight.Bold)
          Text('请检查网络。已保存的本机数据不会因此被删除。').fontSize(14).fontColor('#595959').textAlign(TextAlign.Center)
          Text(this.pageFailure).fontSize(13).fontColor('#595959')
          Button('重新加载').backgroundColor('#171717').onClick(() => { this.retryOnline() })
          Button('打开本机页面').backgroundColor('#EDEDED').fontColor('#171717').onClick(() => {
            this.fallbackRequested = false
            this.showLocalPage(this.pageFailure)
          })
        }.padding(24).width('90%').backgroundColor(Color.White).borderRadius(14)
      }
      if (this.legacyVisible) {
        this.recoveryPanel()
      }
      if (this.promptVisible) {
        Column() {
          Column({ space: 14 }) {
            Text(this.promptMessage).fontSize(16).fontColor('#171717').width('100%')
            TextInput({ placeholder: '云端访问密码', text: this.promptValue })
              .type(InputType.Password).width('100%').onChange((value: string) => { this.promptValue = value })
            Row({ space: 12 }) {
              Button('取消').layoutWeight(1).backgroundColor('#EBEBEB').fontColor('#171717')
                .onClick(() => { this.finishPrompt(false) })
              Button('确定').layoutWeight(1).backgroundColor('#171717')
                .onClick(() => { this.finishPrompt(true) })
            }.width('100%')
          }.padding(22).backgroundColor(Color.White).width('88%').borderRadius(16)
        }.width('100%').height('100%').justifyContent(FlexAlign.Center).backgroundColor('#66000000')
      }
    }.width('100%').height('100%').backgroundColor(Color.White)
  }
}
