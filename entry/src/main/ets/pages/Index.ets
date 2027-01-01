import { webview } from '@kit.ArkWeb'
import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'
import { pasteboard } from '@kit.BasicServicesKit'
import { Session, Exercise } from '../model/Training'

const ROOT: string = 'https://butusun.github.io/training-log-pages/'
const APP_URL: string = ROOT + '?appVersion=0.1.6'

@Entry
@Component
struct Index {
  private controller: webview.WebviewController = new webview.WebviewController()
  @State legacy: Session[] = []
  @State legacyRaw: string = ''
  @State legacyVisible: boolean = false
  @State legacyStatus: string = ''
  @State backupCopied: boolean = false
  @State launchUrl: string = ''
  @State loading: boolean = true
  @State failed: boolean = false
  @State promptVisible: boolean = false
  @State promptMessage: string = ''
  @State promptValue: string = ''
  private promptResult: JsResult | null = null

  aboutToAppear(): void {
    this.readLegacy()
    this.prepareLaunchUrl()
  }

  private async prepareLaunchUrl(): Promise<void> {
    let target: string = APP_URL
    try {
      const context = this.getUIContext().getHostContext() as common.UIAbilityContext
      const bytes: Uint8Array = await context.resourceManager.getRawFileContent('enrollment.txt')
      if (bytes.length === 64) {
        let code: string = ''
        for (let i: number = 0; i < bytes.length; i++) {
          code += String.fromCharCode(bytes[i])
        }
        if (/^[a-fA-F0-9]{64}$/.test(code) && !/^0{64}$/.test(code)) {
          // Fragment is interpreted only by the trusted training page, never sent in the HTTP page request.
          target += '#enroll=' + code.toLowerCase()
        }
      }
    } catch {
      // An unsigned public build has only the inert placeholder; missing data also falls back safely.
    }
    this.launchUrl = target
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
        if (this.launchUrl.length > 0) {
          Web({ src: this.launchUrl, controller: this.controller })
          .javaScriptAccess(true)
          .domStorageAccess(true)
          .fileAccess(false)
          .zoomAccess(false)
          .onLoadIntercept((event) => {
            if (event && event.data.isMainFrame()) return !this.allowed(event.data.getRequestUrl())
            return false
          })
          .onPageBegin(() => { this.loading = true; this.failed = false })
          .onPageEnd(() => { this.loading = false })
          .onErrorReceive((event) => {
            if (event && event.request.isMainFrame()) { this.failed = true; this.loading = false }
          })
          .onHttpErrorReceive((event) => {
            if (event && event.request.isMainFrame()) { this.failed = true; this.loading = false }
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
        }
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
          Button('重新加载').backgroundColor('#171717').onClick(() => {
            this.failed = false
            this.loading = true
            this.controller.loadUrl(this.launchUrl || APP_URL)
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
