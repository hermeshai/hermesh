import { image } from '@kit.ImageKit';
import { http } from '@kit.NetworkKit';
import { copyTextToClipboard } from '../design/Theme';
import { base64Decode, L } from '../gen/hermesh_sdk';
import { AppStore } from '../model/AppModel';
import { readBinaryFile } from '../security/HuksSigner';

export interface LightboxItem {
  path: string;
  uri: string;
  sha: string;
}

@Component
export struct ImageLightbox {
  @Prop items: LightboxItem[] = [];
  @Prop start: number = 0;
  @Prop machineId: string = '';
  @Prop sessionId: string = '';
  @Prop runId: string = '';
  close: () => void = () => {};
  @State private index: number = 0;
  @State private zoom: number = 1;
  @State private x: number = 0;
  @State private y: number = 0;
  @State private dimensions: string = '';
  @State private failed: boolean = false;
  @State private picture: image.PixelMap | null = null;
  private bytes: Uint8Array | null = null;
  private generation: number = 0;
  private baseScale: number = 1;
  private startX: number = 0;
  private startY: number = 0;

  aboutToAppear(): void {
    this.load(this.start);
  }

  aboutToDisappear(): void {
    this.generation++;
  }

  private async read(item: LightboxItem): Promise<Uint8Array | null> {
    if (item.uri.startsWith('data:')) return base64Decode(item.uri.slice(item.uri.indexOf(',') + 1));
    if (item.uri.startsWith('file://')) return readBinaryFile(item.uri);
    if (/^https?:\/\//i.test(item.uri)) {
      const client = http.createHttp();
      try {
        const result = await client.request(item.uri, { expectDataType: http.HttpDataType.ARRAY_BUFFER });
        return result.responseCode === 200 ? new Uint8Array(result.result as ArrayBuffer) : null;
      } finally {
        client.destroy();
      }
    }
    const eng = AppStore.instance.getEngine();
    if (!eng) return null;
    if (item.sha) return eng.downloadBlobBytes(this.machineId, this.sessionId, item.sha);
    if (!this.sessionId || /^(?:[a-z][a-z0-9+.-]*:|\/\/)/i.test(item.path)) return null;
    const file = await eng.readSessionFileDetail(this.machineId, this.sessionId, this.runId, item.path);
    return file.kind === 'image' ? base64Decode(file.imageBase64) : null;
  }

  private resetZoom(): void {
    this.zoom = 1;
    this.x = 0;
    this.y = 0;
  }

  private async load(index: number): Promise<void> {
    const generation = ++this.generation;
    this.index = index;
    this.resetZoom();
    this.picture = null;
    this.bytes = null;
    this.dimensions = '';
    this.failed = false;
    try {
      const bytes = await this.read(this.items[index]);
      if (generation !== this.generation) return;
      if (!bytes?.length) {
        this.failed = true;
        return;
      }
      const source = image.createImageSource(bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength));
      try {
        const info = await source.getImageInfo();
        const ratio = Math.min(1, 4096 / Math.max(info.size.width, info.size.height));
        const pm = await source.createPixelMap({ desiredSize: {
          width: Math.max(1, Math.round(info.size.width * ratio)),
          height: Math.max(1, Math.round(info.size.height * ratio))
        } });
        if (generation !== this.generation) return;
        this.picture = pm;
        this.bytes = bytes;
        this.dimensions = `${info.size.width} × ${info.size.height}`;
      } finally {
        source.release();
      }
    } catch {
      if (generation === this.generation) this.failed = true;
    }
  }

  private async save(): Promise<void> {
    if (!this.bytes) return;
    const ext = this.name().split('.').pop() ?? 'png';
    const saved = await AppStore.instance.saveImageToPhotos(this.bytes, ext);
    AppStore.instance.showToast(saved ? L('Saved to Photos') : L('Couldn’t save to Photos'));
  }

  private name(): string {
    const path = this.items[this.index]?.path ?? '';
    if (path.startsWith('data:')) return 'image.png';
    return path.split('?')[0].split('/').pop() || 'image.png';
  }

  build() {
    Column({ space: 12 }) {
      Row({ space: 12 }) {
        Text(this.name()).fontColor(Color.White).maxLines(1).layoutWeight(1)
        Text(`${this.index + 1} / ${this.items.length}`).fontColor(Color.White)
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.eye')).fontSize(19).fontColor([Color.White])
        }
        .buttonStyle(ButtonStyleMode.NORMAL)
        .backgroundColor('#26FFFFFF')
        .width(40).height(40).accessibilityText(L('Preview')).enabled(this.picture !== null)
        .onClick(() => {
          if (this.bytes) AppStore.instance.previewBytes(this.name(), this.bytes, '');
        })
        Button(L('Done'))
          .buttonStyle(ButtonStyleMode.NORMAL)
          .backgroundColor('#26FFFFFF')
          .fontColor(Color.White)
          .onClick(() => this.close())
      }.padding({ left: 16, right: 16 })
      Swiper() {
        ForEach(this.items, (item: LightboxItem, i: number) => {
          Stack() {
            if (i === this.index && this.picture !== null) {
              Image(this.picture).width('100%').height('100%').objectFit(ImageFit.Contain)
                .scale({ x: this.zoom, y: this.zoom }).translate({ x: this.x, y: this.y })
            } else if (i === this.index && this.failed) {
              Button(L('Retry'))
                .buttonStyle(ButtonStyleMode.EMPHASIZED)
                .backgroundColor('#3D5BFF')
                .fontColor(Color.White)
                .onClick(() => { this.load(i); })
            } else {
              LoadingProgress().width(32).height(32)
            }
          }.width('100%').height('100%').clip(true)
        }, (_item: LightboxItem, i: number) => String(i))
      }
      .index(this.index).loop(false).indicator(false).disableSwipe(this.zoom > 1)
      .layoutWeight(1).width('100%')
      .onChange((i: number) => { if (this.index !== i) this.load(i); })
      .parallelGesture(
        GestureGroup(GestureMode.Exclusive,
          TapGesture({ count: 2 }).onAction(() => {
            if (this.zoom > 1) this.resetZoom();
            else this.zoom = 2;
          }),
          PinchGesture().onActionStart(() => { this.baseScale = this.zoom; })
            .onActionUpdate((ev: GestureEvent) => {
              this.zoom = Math.max(1, Math.min(6, this.baseScale * ev.scale));
              if (this.zoom === 1) this.resetZoom();
            }),
          PanGesture().onActionStart(() => {
            this.startX = this.x;
            this.startY = this.y;
          }).onActionUpdate((ev: GestureEvent) => {
            if (this.zoom > 1) {
              this.x = this.startX + ev.offsetX;
              this.y = this.startY + ev.offsetY;
            }
          }).onActionEnd((ev: GestureEvent) => {
            if (this.zoom === 1 && ev.offsetY > 100 && ev.offsetY > Math.abs(ev.offsetX)) this.close();
          })
        )
      )
      Text(this.dimensions).fontSize(13).fontColor(Color.White)
      Row({ space: 8 }) {
        SaveButton({
          icon: SaveIconStyle.FULL_FILLED,
          text: SaveDescription.SAVE_IMAGE,
        })
          .height(40)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .borderRadius(20)
          .onClick((_event: ClickEvent, result: SaveButtonOnClickResult) => {
            if (result === SaveButtonOnClickResult.SUCCESS) {
              void this.save();
            }
          })
        Button(L('Share…'))
          .buttonStyle(ButtonStyleMode.NORMAL)
          .backgroundColor('#26FFFFFF')
          .fontColor(Color.White)
          .onClick(() => {
            if (this.bytes) AppStore.instance.shareBytes(this.name(), this.bytes);
          })
        Button(L('Copy Path'))
          .buttonStyle(ButtonStyleMode.NORMAL)
          .backgroundColor('#26FFFFFF')
          .fontColor(Color.White)
          .onClick(() => {
            copyTextToClipboard(this.items[this.index].path);
            AppStore.instance.showToast(L('Copied'));
          })
      }.enabled(this.picture !== null)
    }.width('100%').height('100%').backgroundColor(Color.Black).padding({
      top: Math.max(24, AppStore.instance.topInsetVp + 8), bottom: Math.max(24, AppStore.instance.bottomInsetVp + 12),
    })
  }
}
