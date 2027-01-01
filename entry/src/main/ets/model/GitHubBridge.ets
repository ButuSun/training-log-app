import { vibrator } from '@kit.SensorServiceKit'
import { http } from '@kit.NetworkKit'
import { asset } from '@kit.AssetStoreKit'
import { util } from '@kit.ArkTS'
import { BusinessError } from '@kit.BasicServicesKit'
import { common } from '@kit.AbilityKit'
import { TrainingPhotos, isTrainingPhotoPath } from './TrainingPhotos'


const ALIAS: string = 'training-log-github-token-v1'
const HISTORY: string = 'https://api.github.com/repos/ButuSun/training-log/contents/training-history.json'
const PRIVATE_CONTENTS: string = 'https://api.github.com/repos/ButuSun/training-log/contents/'
const COACH: string = 'https://api.github.com/repos/ButuSun/training-log-pages/contents/daily-coach.json'

interface BridgeReply {
  status: number
  body: string
}
interface WriteRecord {
  sha: string
  content: string
}
interface GitHubContent {
  sha: string
  encoding: string
  content: string
}
interface PhotoPickRequest { mode: string; date: string }
interface PhotoIndexWrite { date: string; sha: string; content: string }
interface PhotoCreateBody { message: string; branch: string; content: string }
interface PutBody {
  message: string
  branch: string
  sha: string
  content: string
}

export class GitHubBridge {
  private lastTick: number = 0
  private softSupported: boolean | undefined = undefined

  // No user-supplied pattern, duration or effect crosses the WebView boundary.
  pickerTick(): void {
    const now: number = Date.now()
    if (now - this.lastTick < 32) return
    this.lastTick = now
    try {
      if (this.softSupported === undefined) {
        this.softSupported = vibrator.isSupportEffectSync('haptic.effect.soft')
      }
      if (this.softSupported) {
        vibrator.startVibration({ type: 'preset', effectId: 'haptic.effect.soft', count: 1 },
          { usage: 'touch' }).catch(() => {})
      } else {
        vibrator.startVibration({ type: 'time', duration: 8 }, { usage: 'touch' }).catch(() => {})
      }
    } catch (err) {
      // Feedback is optional; never block the picker.
    }
  }

  private photos: TrainingPhotos = new TrainingPhotos()
  setContext(context: common.UIAbilityContext): void { this.photos.setContext(context) }
  private encode(value: string): Uint8Array {
    return new util.TextEncoder().encodeInto(value)
  }

  private async token(): Promise<string> {
    const query: asset.AssetMap = new Map()
    query.set(asset.Tag.ALIAS, this.encode(ALIAS))
    query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL)
    try {
      const values: Array<asset.AssetMap> = await asset.query(query)
      if (values.length === 0) return ''
      const bytes = values[0].get(asset.Tag.SECRET) as Uint8Array
      return util.TextDecoder.create('utf-8', { ignoreBOM: true }).decodeWithStream(bytes)
    } catch (err) {
      const e = err as BusinessError
      if (e.code === 24000002) return ''
      throw new Error('安全存储错误 ' + e.code.toString())
    }
  }

  private async saveToken(token: string): Promise<void> {
    const attrs: asset.AssetMap = new Map()
    attrs.set(asset.Tag.ALIAS, this.encode(ALIAS))
    attrs.set(asset.Tag.SECRET, this.encode(token))
    attrs.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED)
    attrs.set(asset.Tag.CONFLICT_RESOLUTION, asset.ConflictResolution.OVERWRITE)
    await asset.add(attrs)
  }

  private reply(status: number, body: string): BridgeReply {
    return { status: status, body: body }
  }

  private async network(url: string, token: string, method: http.RequestMethod, content: string = ''): Promise<BridgeReply> {
    const request = http.createHttp()
    try {
      const headers: Record<string, string> = {
          'Accept': 'application/vnd.github+json',
          'X-GitHub-Api-Version': '2022-11-28',
          'User-Agent': 'ButuSun-TrainingLog',
          'Content-Type': 'application/json'
      }
      if (token) headers['Authorization'] = 'Bearer ' + token
      const options: http.HttpRequestOptions = {
        method: method,
        header: headers,
        usingCache: false,
        connectTimeout: 15000,
        readTimeout: 20000,
        expectDataType: http.HttpDataType.STRING
      }
      if (method === http.RequestMethod.PUT) options.extraData = content
      const res: http.HttpResponse = await request.request(url, options)
      const body: string = typeof res.result === 'string' ? res.result : JSON.stringify(res.result)
      return this.reply(res.responseCode, body)
    } catch (err) {
      const e = err as BusinessError
      return this.reply(0, 'GitHub 网络请求失败，错误码 ' + e.code.toString())
    } finally {
      request.destroy()
    }
  }

  private validDay(day: string): boolean {
    return /^\d{4}-\d{2}-\d{2}$/.test(day) && !isNaN(Date.parse(day))
  }

  private validPhoto(path: string): boolean { return isTrainingPhotoPath(path) }

  private validBase64(data: string): boolean {
    return typeof data === 'string' && data.length > 0 && data.length <= 682668 && /^[A-Za-z0-9+/=]+$/.test(data)
  }

  private async photoRemote(path: string, token: string): Promise<BridgeReply> {
    return this.network(PRIVATE_CONTENTS + path + '?ref=main',token,http.RequestMethod.GET)
  }

  private photoContent(reply: BridgeReply): string {
    if (reply.status !== 200) return ''
    const file: GitHubContent = JSON.parse(reply.body) as GitHubContent
    if (file.encoding !== 'base64' || typeof file.content !== 'string') return ''
    const data: string = file.content.replace(/\s/g,'')
    return this.validBase64(data) ? data : ''
  }

  private async ensurePhoto(path: string, token: string): Promise<BridgeReply> {
    if (!this.validPhoto(path)) return this.reply(400,'照片路径无效')
    const local: string = await this.photos.readLocalPhoto(path)
    let remote: BridgeReply = await this.photoRemote(path,token)
    if (remote.status === 200) {
      const actual: string = this.photoContent(remote)
      if (!actual || (local && actual !== local)) return this.reply(409,'照片内容冲突，未覆盖已有图片')
      return this.reply(200,'verified')
    }
    if (remote.status !== 404) return remote
    if (!this.validBase64(local)) return this.reply(404,'本机照片不存在或过大，记录仍保留')
    const body: PhotoCreateBody = {message:'Add private training photo',branch:'main',content:local}
    const put = await this.network(PRIVATE_CONTENTS + path,token,http.RequestMethod.PUT,JSON.stringify(body))
    if (put.status !== 200 && put.status !== 201 && put.status !== 409 && put.status !== 422) return put
    remote=await this.photoRemote(path,token)
    if (remote.status !== 200 || this.photoContent(remote) !== local) return this.reply(409,'照片上传回读不一致，未提交照片索引')
    return this.reply(200,'verified')
  }

  private async indexWrite(input: string, token: string): Promise<BridgeReply> {
    const data: PhotoIndexWrite = JSON.parse(input) as PhotoIndexWrite
    if(!data || !this.validDay(data.date) || (data.sha!=='' && !/^[a-f0-9]{40}$/.test(data.sha)) ||
        !this.validBase64(data.content) || data.content.length>20000) return this.reply(400,'照片索引格式无效')
    const endpoint: string = PRIVATE_CONTENTS+'training-photos/'+data.date+'/index.json'
    if(data.sha===''){
      const create: PhotoCreateBody={message:'Create private training photo index',branch:'main',content:data.content}
      return this.network(endpoint,token,http.RequestMethod.PUT,JSON.stringify(create))
    }
    const replace: PutBody={message:'Update private training photo index',branch:'main',sha:data.sha,content:data.content}
    return this.network(endpoint,token,http.RequestMethod.PUT,JSON.stringify(replace))
  }

  private async execute(op: string, input: string): Promise<BridgeReply> {
    if (op === 'coach') return this.network(COACH + '?ref=main', '', http.RequestMethod.GET)
    if(op==='photoPick'){
      const p: PhotoPickRequest=JSON.parse(input) as PhotoPickRequest
      if(!p||!this.validDay(p.date)||!['album','camera'].includes(p.mode))return this.reply(400,'照片选择参数无效')
      const selected=await this.photos.pick(p.mode,p.date)
      return this.reply(200,JSON.stringify(selected))
    }
    if(op==='photoPreview'){
      if(!this.validPhoto(input))return this.reply(400,'照片路径无效')
      const local=await this.photos.readLocalPhoto(input)
      if(this.validBase64(local))return this.reply(200,local)
      const photoToken=await this.token()
      if(!photoToken)return this.reply(401,'未连接 GitHub')
      const remote=await this.photoRemote(input,photoToken)
      if(remote.status!==200)return remote
      const content=this.photoContent(remote)
      if(!content)return this.reply(502,'照片内容无法读取')
      if(!await this.photos.cacheRemotePhoto(input,content))return this.reply(502,'照片格式无效或无法缓存')
      const safe=await this.photos.readLocalPhoto(input)
      return safe?this.reply(200,safe):this.reply(502,'照片缓存无法读取')
    }
    if (op === 'authorize') {
      const proposed: string = input.trim()
      if (!proposed.startsWith('github_pat_') || proposed.length > 512 || proposed.length < 35 || /\s/.test(proposed)) {
        return this.reply(400, '请输入仅限训练仓库的 fine-grained GitHub 令牌')
      }
      const verify = await this.network(HISTORY + '?ref=main', proposed, http.RequestMethod.GET)
      if (verify.status !== 200) return verify
      const remote: GitHubContent = JSON.parse(verify.body) as GitHubContent
      if (!remote.content || remote.encoding !== 'base64' || !/^[a-f0-9]{40}$/.test(remote.sha)) {
        return this.reply(502, 'GitHub 文件格式不正确')
      }
      await this.saveToken(proposed)
      return verify
    }
    const token: string = await this.token()
    if (op === 'status') return this.reply(200, token ? 'connected' : 'disconnected')
    if (!token) return this.reply(401, '请先连接 GitHub')
    if(op==='photoIndexRead'){
      if(!this.validDay(input))return this.reply(400,'照片日期无效')
      return this.photoRemote('training-photos/'+input+'/index.json',token)
    }
    if(op==='photoIndexWrite')return this.indexWrite(input,token)
    if(op==='photoEnsure')return this.ensurePhoto(input,token)
    if (op === 'read') return this.network(HISTORY + '?ref=main', token, http.RequestMethod.GET)
    if (op === 'write') {
      const data: WriteRecord = JSON.parse(input) as WriteRecord
      if (!data || !/^[a-f0-9]{40}$/.test(data.sha) || typeof data.content !== 'string' ||
          data.content.length === 0 || data.content.length > 2000000 || !/^[A-Za-z0-9+/=]+$/.test(data.content)) {
        return this.reply(400, '训练记录上传格式不正确')
      }
      const body: PutBody = {message:'Sync training session from HarmonyOS',branch:'main',sha:data.sha,content:data.content}
      return this.network(HISTORY, token, http.RequestMethod.PUT, JSON.stringify(body))
    }
    return this.reply(400, '不支持的训练请求')
  }

  request(op: string, input: string, callback: (result: string) => void): void {
    this.execute(op, input).then((reply: BridgeReply) => {
      callback(JSON.stringify(reply))
    }).catch((err: BusinessError) => {
      callback(JSON.stringify(this.reply(0, '安全存储或请求失败，错误码 ' + (err.code || 0).toString())))
    })
  }
}
