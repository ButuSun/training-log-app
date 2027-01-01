import { common } from '@kit.AbilityKit';
import { dataSharePredicates } from '@kit.ArkData';
import { util } from '@kit.ArkTS';
import { camera, cameraPicker } from '@kit.CameraKit';
import { fileIo, fileUri } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';

const ROOT: string = 'training-photos';
const MAX_SIDE: number = 1280;
const MAX_BYTES: number = 500 * 1024;
const MAX_B64: number = Math.ceil(MAX_BYTES / 3) * 4;

export interface TrainingPhotoResult {
  status: number;
  path: string;
  preview: string;
  error: string;
}

function reply(status: number, path: string = '', preview: string = '', error: string = ''): TrainingPhotoResult {
  return { status: status, path: path, preview: preview, error: error };
}

function validDay(day: string): boolean {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(day)) return false;
  const value = Date.parse(day + 'T00:00:00Z');
  return Number.isFinite(value) && new Date(value).toISOString().slice(0, 10) === day;
}

export function isTrainingPhotoPath(path: string): boolean {
  const m = /^training-photos\/(\d{4}-\d{2}-\d{2})\/[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}\.jpg$/.exec(path);
  return m !== null && m[0] === path && validDay(m[1]);
}

function fit(width: number, height: number): image.Size {
  if (!Number.isFinite(width) || !Number.isFinite(height) || width < 1 || height < 1) {
    return { width: 1024, height: 1024 };
  }
  const scale = Math.min(1, MAX_SIDE / Math.max(width, height));
  return { width: Math.max(1, Math.floor(width * scale)), height: Math.max(1, Math.floor(height * scale)) };
}

function cleanJpeg(input: Uint8Array): Uint8Array {
  if (input.length < 4 || input[0] !== 255 || input[1] !== 216) throw new Error('photo format');
  const out = new Uint8Array(input.length);
  out[0] = 255;
  out[1] = 216;
  let at = 2;
  let used = 2;
  let hasFrame = false;
  let hasScan = false;
  while (at < input.length) {
    if (input[at++] !== 255) break;
    while (at < input.length && input[at] === 255) at++;
    if (at >= input.length) break;
    const tag = input[at++];
    if (tag === 217 && hasFrame && hasScan) {
      out[used++] = 255;
      out[used++] = 217;
      if (used > MAX_BYTES) throw new Error('photo size');
      return out.slice(0, used);
    }
    if (at + 1 >= input.length || tag === 0 || tag === 216 || (tag >= 208 && tag <= 217)) break;
    const len = input[at] * 256 + input[at + 1];
    if (len < 2 || at + len > input.length) break;
    if (tag === 192 || tag === 193 || tag === 194) {
      if (len < 8) break;
      const height = input[at + 3] * 256 + input[at + 4];
      const width = input[at + 5] * 256 + input[at + 6];
      if (width < 1 || height < 1 || width > MAX_SIDE || height > MAX_SIDE) throw new Error('photo dimensions');
      hasFrame = true;
    }
    if (!(tag >= 224 && tag <= 239) && tag !== 254) {
      out[used++] = 255;
      out[used++] = tag;
      out.set(input.subarray(at, at + len), used);
      used += len;
    }
    at += len;
    if (tag === 218) {
      hasScan = true;
      const start = at;
      while (at < input.length) {
        if (input[at] !== 255) { at++; continue; }
        let next = at + 1;
        while (next < input.length && input[next] === 255) next++;
        if (next >= input.length) { at = input.length; break; }
        const endTag = input[next];
        if (endTag !== 0 && !(endTag >= 208 && endTag <= 215)) break;
        at = next + 1;
      }
      out.set(input.subarray(start, at), used);
      used += at - start;
    }
  }
  throw new Error('photo format');
}

export class TrainingPhotos {
  private context: common.UIAbilityContext | null = null;
  private busy: boolean = false;
  private b64: util.Base64Helper = new util.Base64Helper();

  setContext(context: common.UIAbilityContext): void {
    this.context = context;
  }

  async pick(mode: string, day: string): Promise<TrainingPhotoResult> {
    const context = this.context;
    if (!validDay(day) || (mode !== 'album' && mode !== 'camera')) return reply(400, '', '', '照片日期或来源无效');
    if (context === null) return reply(500, '', '', '照片功能未就绪');
    if (this.busy) return reply(409, '', '', '已经打开照片选择');
    this.busy = true;
    let pixel: image.PixelMap | null = null;
    try {
      pixel = mode === 'camera' ? await this.take(context) : await this.album(context);
      if (pixel === null) return reply(204);
      const jpeg = await this.encode(pixel);
      const path = ROOT + '/' + day + '/' + util.generateRandomUUID().toLowerCase() + '.jpg';
      await this.save(context.filesDir, path, jpeg);
      return reply(200, path, 'data:image/jpeg;base64,' + this.b64.encodeToStringSync(jpeg));
    } catch (_) {
      return reply(500, '', '', '没能处理照片，请重试或换一张');
    } finally {
      if (pixel !== null) { try { await pixel.release(); } catch (_) {} }
      this.busy = false;
    }
  }

  async readLocalPhoto(path: string): Promise<string> {
    const context = this.context;
    if (context === null || !isTrainingPhotoPath(path)) return '';
    let file: fileIo.File | null = null;
    try {
      file = await fileIo.open(context.filesDir + '/' + path, fileIo.OpenMode.READ_ONLY);
      const size = (await fileIo.stat(file.fd)).size;
      if (size <= 0 || size > MAX_BYTES) return '';
      const buffer = new ArrayBuffer(size);
      if (await fileIo.read(file.fd, buffer) !== size) return '';
      return this.b64.encodeToStringSync(cleanJpeg(new Uint8Array(buffer)));
    } catch (_) {
      return '';
    } finally {
      if (file !== null) { try { fileIo.closeSync(file); } catch (_) {} }
    }
  }

  async cacheRemotePhoto(path: string, base64: string): Promise<boolean> {
    const context = this.context;
    if (context === null || !isTrainingPhotoPath(path) || base64.length > MAX_B64 + 32 * 1024) return false;
    const normalized = base64.replace(/[\r\n\t ]/g, '');
    if (!normalized || normalized.length > MAX_B64 || normalized.length % 4 !== 0 || !/^[A-Za-z0-9+/]+={0,2}$/.test(normalized)) return false;
    try {
      const jpeg = cleanJpeg(this.b64.decodeSync(normalized));
      if (await this.readLocalPhoto(path)) return true;
      await this.save(context.filesDir, path, jpeg);
      return true;
    } catch (_) {
      return false;
    }
  }

  private async album(context: common.UIAbilityContext): Promise<image.PixelMap | null> {
    const options = new photoAccessHelper.PhotoSelectOptions();
    options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
    options.maxSelectNumber = 1;
    const picker = new photoAccessHelper.PhotoViewPicker();
    const selection = await picker.select(options);
    if (!selection.photoUris || selection.photoUris.length === 0) return null;
    const uri = selection.photoUris[0];
    const predicates = new dataSharePredicates.DataSharePredicates();
    predicates.equalTo(photoAccessHelper.PhotoKeys.URI, uri);
    const fetch: photoAccessHelper.FetchOptions = {
      fetchColumns: [photoAccessHelper.PhotoKeys.WIDTH, photoAccessHelper.PhotoKeys.HEIGHT],
      predicates: predicates
    };
    const library = photoAccessHelper.getPhotoAccessHelper(context);
    try {
      const result = await library.getAssets(fetch);
      try {
        const asset = await result.getFirstObject();
        return await asset.getThumbnail(fit(Number(asset.get(photoAccessHelper.PhotoKeys.WIDTH)), Number(asset.get(photoAccessHelper.PhotoKeys.HEIGHT))));
      } finally { try { result.close(); } catch (_) {} }
    } finally { try { await library.release(); } catch (_) {} }
  }

  private async take(context: common.UIAbilityContext): Promise<image.PixelMap | null> {
    const temp = context.filesDir + '/.training-camera-' + util.generateRandomUUID() + '.jpg';
    try {
      const empty = fileIo.openSync(temp, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
      fileIo.closeSync(empty);
      const profile: cameraPicker.PickerProfile = {
        cameraPosition: camera.CameraPosition.CAMERA_POSITION_BACK,
        saveUri: fileUri.getUriFromPath(temp)
      };
      const result = await cameraPicker.pick(context, [cameraPicker.PickerMediaType.PHOTO], profile);
      if (result.resultCode !== 0 || !result.resultUri) return null;
      const file = await fileIo.open(temp, fileIo.OpenMode.READ_ONLY);
      try {
        const source = image.createImageSource(file.fd);
        try {
          const info = await source.getImageInfo();
          let orientation: string = '';
          try { orientation = await source.getImageProperty(image.PropertyKey.ORIENTATION); } catch (_) {}
          const pixel = await source.createPixelMap({ desiredSize: fit(info.size.width, info.size.height), editable: true });
          try {
            await this.orient(pixel, orientation.toLowerCase().trim());
            return pixel;
          } catch (_) {
            try { await pixel.release(); } catch (_) {}
            throw new Error('photo orientation');
          }
        } finally { try { await source.release(); } catch (_) {} }
      } finally { try { fileIo.closeSync(file); } catch (_) {} }
    } finally { await this.removeQuiet(temp); }
  }

  private async orient(pixel: image.PixelMap, value: string): Promise<void> {
    switch (value) {
      case '2': case 'top-right': await pixel.flip(true, false); break;
      case '3': case 'bottom-right': await pixel.rotate(180); break;
      case '4': case 'bottom-left': await pixel.flip(false, true); break;
      case '5': case 'left-top': await pixel.flip(false, true); await pixel.rotate(90); break;
      case '6': case 'right-top': await pixel.rotate(90); break;
      case '7': case 'right-bottom': await pixel.flip(true, false); await pixel.rotate(90); break;
      case '8': case 'left-bottom': await pixel.rotate(270); break;
    }
  }

  private async encode(pixel: image.PixelMap): Promise<Uint8Array> {
    const info = await pixel.getImageInfo();
    const size = fit(info.size.width, info.size.height);
    if (size.width < info.size.width || size.height < info.size.height) {
      await pixel.scale(size.width / info.size.width, size.height / info.size.height);
    }
    const packer = image.createImagePacker();
    try {
      const qualities: number[] = [82, 67, 53, 38, 28];
      for (let i = 0; i < qualities.length; i++) {
        const packed = await packer.packing(pixel, { format: 'image/jpeg', quality: qualities[i] });
        if (packed.byteLength <= MAX_BYTES) return cleanJpeg(new Uint8Array(packed));
      }
      throw new Error('photo size');
    } finally { try { await packer.release(); } catch (_) {} }
  }

  private async save(base: string, path: string, jpeg: Uint8Array): Promise<void> {
    const finalPath = base + '/' + path;
    const dir = finalPath.substring(0, finalPath.lastIndexOf('/'));
    try { await fileIo.mkdir(dir, true); } catch (_) {
      const stat = await fileIo.stat(dir);
      if (!stat.isDirectory()) throw new Error('photo folder');
    }
    const temp = dir + '/.' + util.generateRandomUUID() + '.tmp';
    let file: fileIo.File | null = null;
    try {
      const data = new ArrayBuffer(jpeg.length);
      new Uint8Array(data).set(jpeg);
      file = await fileIo.open(temp, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
      if (await fileIo.write(file.fd, data) !== jpeg.length) throw new Error('photo write');
      await fileIo.fsync(file.fd);
      fileIo.closeSync(file);
      file = null;
      await fileIo.rename(temp, finalPath);
    } finally {
      if (file !== null) { try { fileIo.closeSync(file); } catch (_) {} }
      await this.removeQuiet(temp);
    }
  }

  private async removeQuiet(path: string): Promise<void> {
    try { await fileIo.unlink(path); } catch (_) {}
  }
}
