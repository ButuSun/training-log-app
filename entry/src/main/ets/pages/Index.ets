import { preferences } from '@kit.ArkData'
import { common } from '@kit.AbilityKit'
import { http } from '@kit.NetworkKit'
import { Exercise, Session, History, PlanItem, CoachPlan, CoachFeed, CoachItem, dayKey, monthCells, mergeHistory, volume, PLAN_A, PLAN_B } from '../model/Training'

const ROOT: string = 'https://butusun.github.io/training-log-pages/'
const INK: string = '#171717'
const GRAY: string = '#595959'
const CANVAS: string = '#F5F5F5'
const SOFT: string = '#EBEBEB'
const EDGE: string = '#DEDEDE'

@Entry
@Component
struct Index {
  @State year: number = new Date().getFullYear()
  @State month: number = new Date().getMonth()
  @State selected: string = dayKey(new Date())
  @State local: Session[] = []
  @State remote: Session[] = []
  @State coach: CoachPlan[] = []
  @State page: string = 'calendar'
  @State selectedPlan: string = 'A'
  @State entries: Exercise[] = []
  @State sessionNote: string = ''
  @State editing: number = -1
  @State movement: string = '深蹲'
  @State weight: number = 40
  @State reps: number = 8
  @State sets: number = 3
  @State rpe: number = 0
  @State exerciseNote: string = ''
  @State ready: boolean = false
  @State status: string = '正在读取本机记录'
  @State network: string = '尚未读取云端'
  @State saving: boolean = false
  private prefs?: preferences.Preferences
  private weekdays: string[] = ['一','二','三','四','五','六','日']
  private weights: string[] = Array.from({length: 201}, (_: Object, i: number): string => String(i * 2.5))
  private counts: string[] = Array.from({length: 40}, (_: Object, i: number): string => String(i + 1))
  private rpes: string[] = ['无','1','2','3','4','5','6','7','8','9','10']

  aboutToAppear(): void { this.load() }

  private async load(): Promise<void> {
    try {
      this.prefs = await preferences.getPreferences(this.getUIContext().getHostContext() as common.UIAbilityContext, { name: 'training_local_v1' })
      this.local = (JSON.parse(await this.prefs.get('history', '[]') as string) as Session[])
      this.remote = (JSON.parse(await this.prefs.get('remote', '[]') as string) as Session[])
      this.coach = (JSON.parse(await this.prefs.get('coach', '[]') as string) as CoachPlan[])
      this.ready = true
      this.status = '本机记录已读取'
      this.refresh()
    } catch {
      this.status = '本机记录读取失败，未覆盖原数据；请重新启动'
    }
  }

  private async getJson(path: string): Promise<string> {
    const client = http.createHttp()
    try {
      const response = await client.request(ROOT + path, { method: http.RequestMethod.GET, expectDataType: http.HttpDataType.STRING, connectTimeout: 12000, readTimeout: 15000 })
      if (response.responseCode !== 200 || typeof response.result !== 'string') throw new Error('HTTP error')
      return response.result
    } finally { client.destroy() }
  }

  private async refresh(): Promise<void> {
    if (this.network === '正在读取云端…') return
    this.network = '正在读取云端…'
    let historyOk: boolean = false
    let coachOk: boolean = false
    try {
      const data: History = JSON.parse(await this.getJson('training-history.json')) as History
      if (!Array.isArray(data.sessions)) throw new Error('invalid sessions')
      this.remote = data.sessions
      await this.prefs?.put('remote', JSON.stringify(this.remote))
      historyOk = true
    } catch { /* retain offline cache */ }
    try {
      const data: CoachFeed = JSON.parse(await this.getJson('daily-coach.json')) as CoachFeed
      if (!Array.isArray(data.plans)) throw new Error('invalid plans')
      this.coach = data.plans
      await this.prefs?.put('coach', JSON.stringify(this.coach))
      coachOk = true
    } catch { /* retain offline cache */ }
    try { await this.prefs?.flush() } catch { /* local edits are saved separately */ }
    this.network = historyOk && coachOk ? '云端已读取 · 仅下载' : '部分云端数据不可用 · 保留缓存'
  }

  private record(): Session | undefined { return mergeHistory(this.remote, this.local).find((s: Session): boolean => s.date === this.selected) }
  private hasDate(day: number): boolean {
    const key = dayKey(new Date(this.year, this.month, day))
    return day > 0 && mergeHistory(this.remote, this.local).some((s: Session): boolean => s.date === key && s.exercises.length > 0)
  }
  private isSelectedDay(day: number): boolean {
    return day > 0 && dayKey(new Date(this.year, this.month, day)) === this.selected
  }
  private isPendingDay(day: number): boolean {
    return day > 0 && this.local.some((s: Session): boolean => s.date === dayKey(new Date(this.year, this.month, day)))
  }
  private completedDay(day: number): boolean {
    return this.hasDate(day) && !this.isPendingDay(day)
  }
  private monthCount(): number {
    const monthPrefix = dayKey(new Date(this.year,this.month,1)).slice(0,7)
    return this.remote.filter((s: Session): boolean => s.date.startsWith(monthPrefix) && s.exercises.length > 0 &&
      !this.local.some((l: Session): boolean => l.date === s.date)).length
  }
  private currentCoach(): CoachPlan | undefined {
    const plans = this.coach.filter((p: CoachPlan): boolean => p.date === this.selected)
    return plans.sort((a: CoachPlan,b: CoachPlan): number => b.version-a.version)[0]
  }
  private todayCoach(): CoachPlan | undefined {
    const date = dayKey(new Date())
    return this.coach.filter((p: CoachPlan): boolean => p.date === date).sort((a:CoachPlan,b:CoachPlan):number => b.version-a.version)[0]
  }
  private coachText(): string { return this.currentCoach()?.summary ?? '这一天暂无每日建议。可查看 A/B 训练计划。' }
  private moveMonth(delta: number): void {
    const date = new Date(this.year, this.month + delta, 1)
    this.year = date.getFullYear()
    this.month = date.getMonth()
  }
  private begin(): void {
    const saved = this.record()
    this.entries = saved ? saved.exercises.slice() : []
    this.sessionNote = saved?.note ?? ''
    this.page = 'session'
  }
  private openExercise(index: number): void {
    this.editing = index
    const item = index >= 0 ? this.entries[index] : undefined
    this.movement = item?.name ?? '深蹲'
    this.weight = item?.weight ?? 40
    this.reps = item?.reps ?? 8
    this.sets = item?.sets ?? 3
    this.rpe = item?.rpe ?? 0
    this.exerciseNote = item?.note ?? ''
    this.page = 'exercise'
  }
  private addExercise(): void {
    if (!this.movement.trim()) return
    const next = this.entries.slice()
    const entry: Exercise = { name: this.movement.trim(), weight: this.weight, reps: this.reps, sets: this.sets, rpe: this.rpe || null, note: this.exerciseNote }
    if (this.editing >= 0) next[this.editing] = entry
    else next.push(entry)
    this.entries = next
    this.page = 'session'
  }
  private async save(): Promise<void> {
    if (!this.ready || !this.prefs || this.saving) return
    this.saving = true
    const session: Session = {date: this.selected, exercises: this.entries.slice(), note: this.sessionNote}
    const next = this.local.filter((s: Session): boolean => s.date !== this.selected).concat([session])
    try {
      await this.prefs.put('history', JSON.stringify(next))
      await this.prefs.flush()
      this.local = next
      this.status = '本机已保存 · 未上传'
      this.page = 'calendar'
    } catch {
      this.status = '保存失败，当前草稿仍保留，请重试'
    } finally { this.saving = false }
  }
  private plan(): PlanItem[] { return this.selectedPlan === 'A' ? PLAN_A : PLAN_B }

  private leavePage(): void {
    if (this.saving) return
    if (this.page === 'exercise') {
      AlertDialog.show({title:'退出动作编辑',message:'当前动作未确认的修改将丢失。',primaryButton:{value:'继续编辑',action:()=>{}},secondaryButton:{value:'返回记录',action:()=>{this.page='session'}}})
    } else if (this.page === 'session') {
      AlertDialog.show({title:'退出训练记录',message:'未保存的修改将丢失，确定返回？',primaryButton:{value:'继续编辑',action:()=>{}},secondaryButton:{value:'返回日历',action:()=>{this.page='calendar'}}})
    } else this.page = 'calendar'
  }

  onBackPress(): boolean {
    if (this.page === 'calendar') return false
    this.leavePage()
    return true
  }

  @Builder action(label: string, onTap: () => void) {
    Button(label).fontSize(15).height(44).backgroundColor(INK).fontColor(Color.White).onClick(onTap)
  }
  @Builder header(label: string) {
    Row({space: 12}) {
      Button('返回').height(38).backgroundColor(SOFT).fontColor(INK).onClick(() => {
        this.leavePage()
      })
      Text(label).fontSize(25).fontWeight(FontWeight.Bold).fontColor(INK)
      Blank()
    }.width('100%')
  }
  @Builder calendar() {
    Column({space: 16}) {
      Row() {
        Text('力量训练').fontSize(22).fontWeight(FontWeight.Bold).fontColor(INK)
        Blank()
        Column({space: 2}) {
          Text(dayKey(new Date())).fontSize(13).fontColor(INK)
          Text(this.network).fontSize(11).fontColor(GRAY)
        }.alignItems(HorizontalAlign.End)
      }.width('100%')
      Row({space: 6}) {
        Button('日历').layoutWeight(1).height(42).borderRadius(12).backgroundColor(INK).fontColor(Color.White)
        Button('＋ 记录训练').layoutWeight(2).height(42).borderRadius(12).backgroundColor(SOFT).fontColor(INK).enabled(this.ready).onClick(() => { this.begin() })
        Button('计划').layoutWeight(1).height(42).borderRadius(12).backgroundColor(SOFT).fontColor(INK).onClick(() => { this.page = 'coach' })
      }.padding(5).width('100%').backgroundColor(Color.White).border({width:1,color:EDGE}).borderRadius(16)
      Row({space: 8}) {
        Text('今日建议').fontSize(13).fontWeight(FontWeight.Medium).fontColor(INK)
        Text(this.todayCoach()?.headline ?? '查看每日训练建议').fontSize(13).fontColor(GRAY).maxLines(1).textOverflow({overflow:TextOverflow.Ellipsis}).layoutWeight(1)
        Text('›').fontSize(20).fontColor(INK)
      }.padding(14).width('100%').backgroundColor(Color.White).border({width:1,color:EDGE}).borderRadius(14).onClick(() => {this.selected = dayKey(new Date()); this.page = 'coach'})
      Column({space: 10}) {
        Row() {
          Text('训练日历').fontSize(20).fontWeight(FontWeight.Bold).fontColor(INK)
          Blank()
          Button('查看计划').height(36).borderRadius(10).backgroundColor(Color.White).fontColor(INK).border({width:1,color:EDGE}).onClick(() => {this.page = 'coach'})
        }.width('100%')
        Divider().color(EDGE)
        Row() {
          Button('‹').backgroundColor(SOFT).fontColor(INK).onClick(() => this.moveMonth(-1))
          Blank()
          Column({space: 3}) {
            Text(`${this.year}年${this.month+1}月`).fontSize(19).fontWeight(FontWeight.Medium).fontColor(INK)
            Text(`本月打卡 ${this.monthCount()} 次`).fontSize(12).fontColor(GRAY)
          }
          Blank()
          Button('›').backgroundColor(SOFT).fontColor(INK).onClick(() => this.moveMonth(1))
        }.width('100%')
        Grid() {
          ForEach(this.weekdays, (day: string) => {
            GridItem() { Text(day).fontSize(13).fontColor(GRAY).height(30).textAlign(TextAlign.Center).width('100%') }
          })
          ForEach(monthCells(this.year,this.month), (day: number) => {
            GridItem() {
              Column({space: 1}) {
                Text(day === 0 ? '' : String(day)).fontSize(16).fontColor(this.completedDay(day) ? Color.White : INK)
                Text(this.isPendingDay(day) ? '·' : this.completedDay(day) ? '✓' : ' ').fontSize(11).fontColor(this.completedDay(day) ? Color.White : GRAY)
              }.width('100%').height(48).justifyContent(FlexAlign.Center)
                .backgroundColor(this.completedDay(day) ? INK : this.isSelectedDay(day) ? SOFT : Color.White)
                .border({width:this.isSelectedDay(day) ? 1 : 0,color:INK})
                .borderRadius(10).onClick(() => {if (day > 0) this.selected = dayKey(new Date(this.year,this.month,day))})
            }
          }, (day: number,index: number): string => String(index)+'-'+String(day))
        }.columnsTemplate('1fr 1fr 1fr 1fr 1fr 1fr 1fr').rowsGap(4).height(36 + Math.ceil(monthCells(this.year,this.month).length/7)*52)
      }.padding(16).backgroundColor(Color.White).border({width:1,color:EDGE}).borderRadius(20).width('100%')
      Column({space: 8}) {
        Text(this.selected).fontSize(20).fontWeight(FontWeight.Bold).fontColor(INK).width('100%')
        Text(this.record() ? `${this.record()?.exercises.length} 项动作 · ${volume(this.record() as Session)} kg` : '暂无训练记录').fontSize(14).fontColor(GRAY).width('100%')
        Text(this.local.some((s:Session):boolean=>s.date===this.selected) ? '本机版本 · 未上传' : '云端记录仅供读取').fontSize(12).fontColor(GRAY).width('100%')
        Button(this.record() ? '查看 / 编辑训练' : '开始训练').width('100%').height(48).borderRadius(12).backgroundColor(INK).fontColor(Color.White).enabled(this.ready).onClick(() => this.begin())
      }.width('100%').padding(16).borderRadius(20).backgroundColor(Color.White)
      Row() {
        Text(this.status).fontSize(12).fontColor(GRAY).layoutWeight(1)
        Button('刷新云端').height(36).backgroundColor(SOFT).fontColor(INK).borderRadius(10).enabled(this.network !== '正在读取云端…' && this.ready).onClick(() => {this.refresh()})
      }.width('100%')
    }.width('100%')
  }
  @Builder coachPage() {
    Column({space: 14}) {
      this.header('每日建议')
      Text(this.selected).fontSize(14).fontColor(GRAY).width('100%')
      Text(this.coachText()).fontSize(16).fontColor(INK).lineHeight(25).width('100%').padding(16).backgroundColor(Color.White).border({width:1,color:EDGE}).borderRadius(16)
      if (this.currentCoach()) {
        ForEach(this.currentCoach()?.items ?? [], (item: CoachItem) => {
          Column({space:5}) {
            Text(item.name).fontSize(18).fontWeight(FontWeight.Bold).fontColor(INK).width('100%')
            Text(`${item.suggestedWeight ?? '自定'} kg · ${item.reps} 次 × ${item.sets} 组`).fontSize(14).fontColor(GRAY).width('100%')
            Text(item.technicalNote).fontSize(14).fontColor(INK).width('100%')
          }.padding(14).width('100%').backgroundColor(Color.White).border({width:1,color:EDGE}).borderRadius(14)
        })
      }
      Text('A/B 基础计划').fontSize(20).fontWeight(FontWeight.Bold).fontColor(INK).width('100%')
      Row({space: 8}) {
        Button('计划 A').layoutWeight(1).backgroundColor(this.selectedPlan==='A'?INK:SOFT).fontColor(this.selectedPlan==='A'?Color.White:INK).borderRadius(12).onClick(()=>{this.selectedPlan='A'})
        Button('计划 B').layoutWeight(1).backgroundColor(this.selectedPlan==='B'?INK:SOFT).fontColor(this.selectedPlan==='B'?Color.White:INK).borderRadius(12).onClick(()=>{this.selectedPlan='B'})
      }.width('100%')
      ForEach(this.plan(), (item: PlanItem) => {
        Row() { Text(item.name).fontSize(17).fontColor(INK); Blank(); Text(`${item.reps} 次 × ${item.sets} 组`).fontColor(GRAY) }
          .padding(14).width('100%').backgroundColor(Color.White).border({width:1,color:EDGE}).borderRadius(12)
      })
    }.width('100%')
  }
  @Builder sessionPage() {
    Column({space: 14}) {
      this.header('训练记录')
      Text(this.selected).fontColor(GRAY).width('100%')
      Text(`总容量 ${volume({date:this.selected,exercises:this.entries,note:''})} kg`).fontSize(25).fontWeight(FontWeight.Bold).fontColor(INK).width('100%')
      ForEach(this.entries, (item: Exercise,index: number) => {
        Row({space: 10}) {
          Column({space:5}) {
            Text(item.name).fontSize(18).fontWeight(FontWeight.Bold).fontColor(INK).width('100%')
            Text(`${item.weight} kg × ${item.reps} 次 × ${item.sets} 组`).fontSize(14).fontColor(GRAY).width('100%')
            if (item.rpe !== null) { Text('RPE '+item.rpe).fontSize(12).fontColor(GRAY).width('100%') }
          }.layoutWeight(1).onClick(()=>this.openExercise(index))
          Button('编辑').fontColor(INK).backgroundColor(SOFT).onClick(()=>this.openExercise(index))
          Button('删除').fontColor('#7D2828').backgroundColor('#F4E8E8').onClick(()=>{
            AlertDialog.show({title:'删除动作',message:'确定删除 '+item.name+'？保存训练后才会生效。',primaryButton:{value:'取消',action:()=>{}},secondaryButton:{value:'删除',action:()=>{this.entries=this.entries.filter((_:Exercise,i:number):boolean=>i!==index)}}})
          })
        }.padding(14).width('100%').backgroundColor(Color.White).border({width:1,color:EDGE}).borderRadius(14)
      }, (item: Exercise,index: number):string=>String(index)+JSON.stringify(item))
      Button('＋ 添加动作').width('100%').height(46).backgroundColor(SOFT).fontColor(INK).onClick(()=>this.openExercise(-1))
      TextArea({text:this.sessionNote,placeholder:'本次训练备注'}).height(90).backgroundColor(CANVAS).fontColor(INK).onChange((value:string)=>{this.sessionNote=value})
      Button(this.saving ? '保存中…' : '保存训练').enabled(!this.saving && this.ready).height(48).width('100%').backgroundColor(INK).fontColor(Color.White).onClick(()=>{this.save()})
      Text(this.status).fontSize(12).fontColor(GRAY).width('100%')
    }.width('100%')
  }
  @Builder picker(label: string, values: string[], index: number, change: (i: number) => void) {
    Column({space: 2}) {
      Text(label).fontSize(13).fontColor(GRAY)
      TextPicker({range:values,selected:index}).height(120).onChange((_:string|string[], i:number|number[])=>{
        if (typeof i === 'number') change(i)
      })
    }.layoutWeight(1)
  }
  @Builder exercisePage() {
    Column({space: 16}) {
      this.header(this.editing>=0?'编辑动作':'添加动作')
      TextInput({text:this.movement,placeholder:'动作名称'}).backgroundColor(CANVAS).fontColor(INK).onChange((value:string)=>{this.movement=value})
      Row() {
        this.picker('重量 kg',this.weights,Math.min(200,Math.round(this.weight/2.5)),(i:number)=>{this.weight=i*2.5})
        this.picker('次数',this.counts,this.reps-1,(i:number)=>{this.reps=i+1})
        this.picker('组数',this.counts,this.sets-1,(i:number)=>{this.sets=i+1})
        this.picker('RPE',this.rpes,Math.round(this.rpe),(i:number)=>{this.rpe=i})
      }.width('100%').backgroundColor(Color.White).border({width:1,color:EDGE}).borderRadius(16)
      TextInput({text:String(this.weight),placeholder:'精确重量 kg'}).backgroundColor(CANVAS).fontColor(INK).type(InputType.Normal).onChange((v:string)=>{
        const n=Number(v); if (v.length>0 && Number.isFinite(n) && n>=0 && n<=500) this.weight=n
      })
      TextArea({text:this.exerciseNote,placeholder:'动作备注'}).height(90).backgroundColor(CANVAS).fontColor(INK).onChange((v:string)=>{this.exerciseNote=v})
      Button('确认动作').width('100%').height(48).backgroundColor(INK).fontColor(Color.White).enabled(this.movement.trim().length>0).onClick(()=>this.addExercise())
    }.width('100%')
  }
  build() {
    Scroll() {
      Column() {
        if (this.page === 'calendar') { this.calendar() }
        else if (this.page === 'coach') { this.coachPage() }
        else if (this.page === 'session') { this.sessionPage() }
        else { this.exercisePage() }
      }.constraintSize({maxWidth:720}).width('100%').padding(18)
    }.width('100%').height('100%').backgroundColor(CANVAS).align(Alignment.Top)
  }
}
