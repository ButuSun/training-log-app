import { http } from '@kit.NetworkKit'
import { asset } from '@kit.AssetStoreKit'
import { util } from '@kit.ArkTS'
import { BusinessError } from '@kit.BasicServicesKit'

const ALIAS: string = 'training-log-github-token-v1'
const HISTORY: string = 'https://api.github.com/repos/ButuSun/training-log/contents/training-history.json'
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
interface PutBody {
  message: string
  branch: string
  sha: string
  content: string
}

export class GitHubBridge {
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
      const options: http.HttpRequestOptions = {
        method: method,
        header: {
          'Accept': 'application/vnd.github+json',
          'Authorization': 'Bearer ' + token,
          'X-GitHub-Api-Version': '2022-11-28',
          'User-Agent': 'ButuSun-TrainingLog',
          'Content-Type': 'application/json'
        },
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

  private async execute(op: string, input: string): Promise<BridgeReply> {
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
    if (op === 'read') return this.network(HISTORY + '?ref=main', token, http.RequestMethod.GET)
    if (op === 'coach') return this.network(COACH + '?ref=main', token, http.RequestMethod.GET)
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
