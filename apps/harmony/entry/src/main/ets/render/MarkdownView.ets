// Native ArkUI Markdown AST renderer powered by swift-cmark 0.9.0 (markdownParse),
// FreeType + AndroidMath LaTeX PixelMaps, Shiki syntax highlighting, Mermaid diagrams,
// GFM tables/callouts/tasklists/images/details, secret masking & Trojan-Source bidi warnings,
// guarded runnable shell blocks, external link opening, and native in-place text selection
// with "回复" (Reply) & "标记" (Mark) menu items.

import { ImageLightbox, LightboxItem } from '../render/ImageLightbox';
import { BlockRun, InlineTerminalDrawer } from './InlineTerminalDrawer';
import { image } from '@kit.ImageKit';
import * as napi from 'libhermesh_napi.so';
import {
  copyTextToClipboard,
  HermeshPalette,
  HermeshSymbol,
  LIGHT_PALETTE,
  MovingMarkView,
  SessionFileIconView,
} from '../design/Theme';
import {
  buildMarkdownBlocks,
  decoratedRuns,
  cleanShellCommand,
  EffectiveCodeLang,
  effectiveCodeLang,
  hasHiddenBidiChars,
  inspectRunnableShell,
  L,
  maskSecrets,
  MdBlock,
  MdImageItem,
  MdInlineRun,
  MdListItem,
  RunnableShellPlan,
} from '../gen/hermesh_sdk';
import { AppStore } from '../model/AppModel';
import {
  exceedsHighlightLimit,
  HighlightedCode,
  HighlightToken,
  RenderBridgeManager,
  RenderedMathEntry,
  renderMathToPixelMap,
} from './RenderEngines';

function fileBaseNameOnly(p: string): string {
  const clean: string = p.trim();
  const slashIdx: number = clean.lastIndexOf('/');
  return slashIdx >= 0 ? clean.slice(slashIdx + 1) : clean;
}

function measureVisualCharUnits(text: string): number {
  let total: number = 0;
  for (let i = 0; i < text.length; i++) {
    const cp: number = text.charCodeAt(i);
    total += cp >= 0x2e80 ? 1.85 : 1.0;
  }
  return total;
}

@Component
struct MathBlockView {
  @Prop tex: string = '';
  @Prop displayMode: boolean = true;
  @Prop fontSizePx: number = 46;
  @Prop mathArgb: number = 0xff111113;
  @Prop palette: HermeshPalette = LIGHT_PALETTE;

  build() {
    Column() {
      this.renderContent()
    }
    .width(this.displayMode ? '100%' : 'auto')
    .alignItems(this.displayMode ? HorizontalAlign.Center : HorizontalAlign.Start)
    .padding(this.displayMode ? { top: 8, bottom: 8 } : { top: 0, bottom: 0 })
  }

  @Builder
  renderContent() {
    if (this.tex.length > 0) {
      this.renderEntry(renderMathToPixelMap(this.tex, this.fontSizePx, this.displayMode, this.mathArgb))
    }
  }

  @Builder
  renderEntry(entry: RenderedMathEntry) {
    if (entry.ok && entry.pixelMap !== null) {
      Scroll() {
        Image(entry.pixelMap)
          .width(Math.max(12, Math.round(px2vp(entry.widthPx))))
          .height(Math.max(12, Math.round(px2vp(entry.heightPx))))
          .objectFit(ImageFit.Contain)
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .align(Alignment.Center)
    } else {
      CodeFenceCard({
        lang: 'latex',
        code: this.tex,
        isDark: this.palette.isDark,
        palette: this.palette,
      })
    }
  }
}

@Component
struct CodeFenceCard {
  @Prop @Watch('onCodeChanged') lang: string = '';
  @Prop @Watch('onCodeChanged') code: string = '';
  @Prop @Watch('onCodeChanged') isDark: boolean = false;
  @Prop palette: HermeshPalette = LIGHT_PALETTE;
  @Prop canRun: boolean = false;
  @State run: BlockRun | null = null;

  @State highlighted: HighlightedCode = { lines: [] };
  @State copied: boolean = false;
  @State revealSecrets: boolean = false;

  aboutToAppear(): void {
    this.refreshHighlight();
  }

  onCodeChanged(): void {
    this.refreshHighlight();
  }

  private effectiveInfo(): EffectiveCodeLang {
    return effectiveCodeLang(this.lang, this.code);
  }

  private resolvedLang(): string {
    return this.effectiveInfo().lang;
  }

  private isShellCode(): boolean {
    return this.effectiveInfo().shell;
  }

  private hasSecretMask(): boolean {
    return maskSecrets(this.code) !== this.code;
  }

  private displayCode(): string {
    if (!this.revealSecrets && this.hasSecretMask()) {
      return maskSecrets(this.code);
    }
    return this.code;
  }

  private highlightVersion: number = 0;

  private refreshHighlight(): void {
    const version = ++this.highlightVersion;
    const l = this.resolvedLang();
    const c = this.displayCode();
    if (exceedsHighlightLimit(c)) {
      this.highlighted = { lines: [[{ text: c, color: this.palette.ink }]] };
      return;
    }
    this.highlighted = RenderBridgeManager.instance.getCachedHighlight(l, c, this.isDark);
    RenderBridgeManager.instance.requestShikiHighlight(l, c, this.isDark, (hl: HighlightedCode) => {
      if (version === this.highlightVersion) {
        this.highlightVersion++;
        this.highlighted = hl;
      }
    });
  }

  private currentShellPlan(): RunnableShellPlan | null {
    if (!this.revealSecrets && this.hasSecretMask()) {
      return null;
    }
    return inspectRunnableShell(this.resolvedLang(), this.code);
  }

  build() {
    Column() {
      // Crisp 30vp header bar matching iOS FencedCode (Markdown.swift:1487)
      Row({ space: 6 }) {
        if (this.isShellCode()) {
          HermeshSymbol({
            name: 'terminal',
            sizeVp: 12,
            color: this.palette.inkSecondary,
          })
        }
        if (this.resolvedLang().length > 0) {
          Text(this.resolvedLang())
            .fontSize(11.5)
            .fontFamily('monospace')
            .fontColor(this.palette.inkSecondary)
        }

        if (hasHiddenBidiChars(this.code)) {
          Row({ space: 4 }) {
            HermeshSymbol({
              name: 'exclamationmark.triangle.fill',
              sizeVp: 12,
              color: this.palette.indicatorOrange,
            })
            Text(L('Hidden characters'))
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.indicatorOrange)
          }
          .alignItems(VerticalAlign.Center)
          .margin({ left: 4 })
        }

        Blank()

        if (this.hasSecretMask()) {
          Stack({ alignContent: Alignment.Center }) {
            HermeshSymbol({
              name: this.revealSecrets ? 'eye.slash' : 'eye',
              sizeVp: 14,
              color: this.palette.inkSecondary,
            })
          }
          .width(28)
          .height(28)
          .onClick(() => {
            this.revealSecrets = !this.revealSecrets;
            this.refreshHighlight();
          })
        }

        if (this.canRun && this.run !== null) {
          this.renderRunButton()
        }

        Row({ space: 4 }) {
          HermeshSymbol({
            name: this.copied ? 'checkmark' : 'doc.on.doc',
            sizeVp: 12,
            color: this.copied ? this.palette.success : this.palette.inkSecondary,
          })
          Text(this.copied ? L('Copied') : L('Copy'))
            .fontSize(11.5)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.copied ? this.palette.success : this.palette.inkSecondary)
        }
        .alignItems(VerticalAlign.Center)
        .padding({ left: 6, right: 6, top: 4, bottom: 4 })
        .onClick(() => {
          const plan = inspectRunnableShell(this.resolvedLang(), this.code);
          const toCopy = plan !== null ? cleanShellCommand(this.code) : this.code;
          copyTextToClipboard(toCopy);
          this.copied = true;
          setTimeout(() => {
            this.copied = false;
          }, 1500);
        })
      }
      .width('100%')
      .height(30)
      .padding({ left: 12, right: 6 })
      .alignItems(VerticalAlign.Center)
      .border({ width: { bottom: 0.5 }, color: this.palette.separator })

      // Horizontally scrollable left-aligned syntax-highlighted code lines
      Scroll() {
        Text() {
          ForEach(this.highlighted.lines, (line: HighlightToken[], index: number) => {
            if (index > 0) {
              Span('\n')
            }
            ForEach(line, (tok: HighlightToken) => {
              Span(tok.text).fontColor(tok.color)
                .fontWeight(((tok.style ?? 0) & 2) !== 0 ? FontWeight.Bold : FontWeight.Regular)
                .fontStyle(((tok.style ?? 0) & 1) !== 0 ? FontStyle.Italic : FontStyle.Normal)
            }, (_tok: HighlightToken, i: number) => `${index}-${i}`)
          }, (_line: HighlightToken[], i: number) => `${i}-${this.highlightVersion}`)
        }
        .fontFamily('monospace')
        .fontSize(13)
        .lineHeight(20)
        .textAlign(TextAlign.Start)
        .copyOption(CopyOptions.LocalDevice)
        .constraintSize({ minWidth: '100%' })
        .padding({ left: 12, right: 12, top: 10, bottom: 10 })
      }
      .scrollable(ScrollDirection.Horizontal)
      .align(Alignment.TopStart)
      .width('100%')
      if (this.canRun && this.run !== null) {
        InlineTerminalDrawer({ run: this.run, palette: this.palette, canSend: this.canRun })
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .backgroundColor(this.palette.surfaceCode)
    .borderRadius(10)
    .clip(true)
    .border({ width: 0.5, color: this.palette.separator })
  }

  @Builder
  renderRunButton() {
    if (this.run !== null && this.run.shellRunning) {
      Row({ space: 4 }) {
        HermeshSymbol({
          name: 'stop.fill',
          sizeVp: 10.5,
          color: this.palette.danger,
        })
        Text(L('Stop'))
          .fontSize(11.5)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette.danger)
      }
      .alignItems(VerticalAlign.Center)
      .padding({ left: 6, right: 6, top: 4, bottom: 4 })
      .onClick(() => {
        this.run?.stopRunningShell();
      })
    } else if (this.currentShellPlan() !== null) {
      Row({ space: 4 }) {
        HermeshSymbol({
          name: this.hasRunBefore() ? 'arrow.clockwise' : 'play.fill',
          sizeVp: 10.5,
          color: this.hasRunBefore()
            ? this.palette.inkSecondary
            : this.currentShellPlan()!.destructive ? this.palette.indicatorOrange : this.palette.success,
        })
        Text(
          this.hasRunBefore()
            ? L('Rerun')
            : this.currentShellPlan()!.destructive ? `${L('Run')}…` : L('Run')
        )
          .fontSize(11.5)
          .fontWeight(FontWeight.Medium)
          .fontColor(
            this.hasRunBefore()
              ? this.palette.inkSecondary
              : this.currentShellPlan()!.destructive ? this.palette.indicatorOrange : this.palette.success
          )
      }
      .alignItems(VerticalAlign.Center)
      .padding({ left: 6, right: 6, top: 4, bottom: 4 })
      .onClick(() => {
        const plan = this.currentShellPlan();
        if (plan !== null) {
          this.run?.run(plan.command, plan.destructive);
        }
      })
    }
  }

  private hasRunBefore(): boolean {
    return this.run !== null
      && (this.run.shellDurationMs > 0 || this.run.shellStopped || this.run.shellErrorMessage.length > 0 || this.run.shellTimedOut);
  }
}

@Component
struct MermaidCardView {
  @Prop @Watch('onSourceChanged') source: string = '';
  @Prop @Watch('onSourceChanged') isDark: boolean = false;
  @Prop palette: HermeshPalette = LIGHT_PALETTE;

  @State failed: boolean = false;
  private generation: number = 0;
  @State diagramPm: image.PixelMap | null = null;
  @State showRaw: boolean = false;
  @State copied: boolean = false;
  @State zoomModalOpen: boolean = false;
  private pinchBase: number = 1;
  private pdfBytes: Uint8Array | undefined = undefined;
  @State fullPm: image.PixelMap | null = null;
  @State zoomScale: number = 1.0;

  aboutToAppear(): void {
    this.loadDiagram();
  }

  onSourceChanged(): void {
    this.loadDiagram();
  }

  private loadDiagram(): void {
    this.failed = false;
    this.showRaw = false;
    const request = ++this.generation;
    this.diagramPm = RenderBridgeManager.instance.getCachedDiagram(this.source, this.isDark);
    RenderBridgeManager.instance.renderMermaidPdfToPixelMap(this.source, this.isDark, (pm: image.PixelMap | null) => {
      if (request !== this.generation) return;
      this.failed = pm === null;
      this.pdfBytes = RenderBridgeManager.instance.diagramPdf(this.source, this.isDark);
      this.diagramPm = pm;
    });
  }

  build() {
    Stack() {
      Column() {
        Row({ space: 8 }) {
          Text('Mermaid')
            .fontSize(11.5)
            .fontFamily('monospace')
            .fontColor(this.palette.inkSecondary)

          Blank()

          if (this.diagramPm !== null) {
            Text(this.showRaw ? L('Diagram') : L('Source'))
              .fontSize(11.5)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.inkSecondary)
              .padding({ left: 6, right: 6, top: 4, bottom: 4 })
              .onClick(() => {
                this.showRaw = !this.showRaw;
              })
          }

          Row({ space: 4 }) {
            HermeshSymbol({
              name: this.copied ? 'checkmark' : 'doc.on.doc',
              sizeVp: 12,
              color: this.copied ? this.palette.success : this.palette.inkSecondary,
            })
            Text(this.copied ? L('Copied') : L('Copy'))
              .fontSize(11.5)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.copied ? this.palette.success : this.palette.inkSecondary)
          }
          .alignItems(VerticalAlign.Center)
          .padding({ left: 6, right: 6, top: 4, bottom: 4 })
          .onClick(() => {
            copyTextToClipboard(this.source);
            this.copied = true;
            setTimeout(() => {
              this.copied = false;
            }, 1500);
          })
        }
        .width('100%')
        .height(30)
        .padding({ left: 12, right: 6 })
        .alignItems(VerticalAlign.Center)
        .border({ width: { bottom: 0.5 }, color: this.palette.separator })

        if (!this.showRaw && this.diagramPm !== null) {
          Image(this.diagramPm)
            .width('100%')
            .constraintSize({ minHeight: 140, maxHeight: 280 })
            .objectFit(ImageFit.Contain)
            .padding(10)
            .onClick(() => {
              this.zoomScale = 1.0;
              const bridge = RenderBridgeManager.instance;
              const pdf = this.pdfBytes;
              this.fullPm = pdf ? bridge.diagramRaster(pdf, true) : null;
              this.zoomModalOpen = true;
            })
        } else if (!this.showRaw && !this.failed) {
          Row() {
            MovingMarkView({
              sizeVp: 26,
              motion: 'pulse',
              isDark: this.isDark,
            })
          }
          .width('100%')
          .height(120)
          .justifyContent(FlexAlign.Center)
          .alignItems(VerticalAlign.Center)
        } else {
          if (this.failed) {
            Button(L('Retry'))
              .buttonStyle(ButtonStyleMode.NORMAL)
              .backgroundColor(this.palette.surfaceElevated)
              .fontColor(this.palette.ink)
              .onClick(() => { this.loadDiagram(); })
          }
          CodeFenceCard({
            lang: 'mermaid',
            code: this.source,
            isDark: this.isDark,
            palette: this.palette,
          })
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .backgroundColor(this.isDark ? this.palette.surfaceCode : '#FFFFFF')
      .borderRadius(10)
      .clip(true)
      .border({ width: 0.5, color: this.palette.separator })
    }
    .width('100%')
    .bindContentCover($$this.zoomModalOpen, this.fullDiagram)
  }

  @Builder
  fullDiagram() {
    if (this.diagramPm !== null) {
      Column() {
        Row() {
          Text(L('Diagram'))
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.ink)
          Blank()
          Button(L('Share…'))
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.surfaceElevated)
            .fontColor(this.palette.ink)
            .onClick(() => {
              const pdf = this.pdfBytes;
              if (pdf) AppStore.instance.shareBytes('diagram.pdf', pdf, 'application/pdf');
            })
          Button(L('Save'))
            .buttonStyle(ButtonStyleMode.EMPHASIZED)
            .backgroundColor(this.palette.brandAccent)
            .fontColor(this.palette.fixedLight)
            .onClick(() => {
              const pdf = this.pdfBytes;
              if (pdf) AppStore.instance.saveBytesWithDocumentPicker('diagram.pdf', pdf);
            })
          Text(L('Done'))
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette.accentText)
            .padding({ left: 10, right: 6, top: 6, bottom: 6 })
            .onClick(() => {
              this.zoomModalOpen = false;
            })
        }
        .width('100%')
        .padding({ left: 16, right: 12, top: 8, bottom: 8 })
        .border({ width: { bottom: 0.5 }, color: this.palette.separator })

        Scroll() {
          Image(this.fullPm ?? this.diagramPm)
            .width(`${Math.round(100 * this.zoomScale)}%`)
            .objectFit(ImageFit.Contain)
            .padding(14)
        }
        .scrollable(ScrollDirection.Free)
        .layoutWeight(1)
        .width('100%')
        .onClick(() => {
          this.zoomScale = this.zoomScale > 1.2 ? 1.0 : 2.0;
        })
        .gesture(
          PinchGesture()
            .onActionStart(() => { this.pinchBase = this.zoomScale; })
            .onActionUpdate((ev: GestureEvent) => {
              this.zoomScale = Math.min(6.0, Math.max(1.0, this.pinchBase * ev.scale));
            })
        )
      }
      .width('100%')
      .height('100%')
      .onDisAppear(() => { this.fullPm = null; })
      .backgroundColor(this.isDark ? this.palette.surfaceCode : '#FFFFFF')
      .borderRadius(14)
      .clip(true)
      .border({ width: 0.5, color: this.palette.border })
    }
  }
}

@Component
export struct MarkdownView {
  @Prop marks: string[] = [];
  @Prop flash: string = '';
  @Prop machineId: string = '';
  @Prop resolvedFiles: string[] = [];
  @Prop sessionId: string = '';
  @Prop runId: string = '';
  @Prop basePath: string = '';
  @State galleryOpen: boolean = false;
  @State galleryIndex: number = 0;
  @State galleryItems: LightboxItem[] = [];
  @State imageSources: Record<string, string> = {};
  private loading: Set<string> = new Set<string>();

  private imageSource(path: string): string {
    if (/^(https?:\/\/|data:image\/)/i.test(path)) return path;
    return this.imageSources['img:' + path] ?? '';
  }

  private async loadWorkspaceImage(path: string): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (!eng || !this.sessionId || !path || this.loading.has(path) || this.imageSource(path) ||
      /^(?:[a-z][a-z0-9+.-]*:|\/\/)/i.test(path)) return;
    this.loading.add(path);
    try {
      const result = await eng.readSessionFileDetail(this.machineId, this.sessionId, this.runId, path);
      if (result.kind === 'image' && result.imageBase64 && /^image\/[\w.+-]+$/.test(result.mimeType)) {
        this.imageSources['img:' + path] = `data:${result.mimeType};base64,${result.imageBase64}`;
      }
    } catch {
      // Keep the file chip if unavailable or access was denied.
    } finally {
      this.loading.delete(path);
    }
  }

  private galleryPaths(blocks: MdBlock[]): string[] {
    const paths: string[] = [];
    blocks.forEach((block: MdBlock) => {
      block.images.forEach((item: MdImageItem) => {
        if (!paths.includes(item.path)) paths.push(item.path);
      });
      if (block.blocks.length) paths.push(...this.galleryPaths(block.blocks));
      block.items.forEach((item: MdListItem) => paths.push(...this.galleryPaths(item.blocks)));
    });
    return paths;
  }

  private showGallery(path: string): void {
    const paths = this.galleryPaths(this.parseBlocks());
    this.galleryItems = paths.map((p: string): LightboxItem => {
      return { path: p, uri: this.imageSource(p), sha: '' };
    });
    this.galleryIndex = Math.max(0, paths.indexOf(path));
    this.galleryOpen = true;
  }

  @Builder
  gallery() {
    ImageLightbox({
      items: this.galleryItems, start: this.galleryIndex, machineId: this.machineId,
      sessionId: this.sessionId, runId: this.runId, close: () => { this.galleryOpen = false; }
    })
  }

  @Prop markdown: string = '';
  @Prop streaming: boolean = false;
  @Prop palette: HermeshPalette = LIGHT_PALETTE;
  @Prop allowBring: boolean = false;
  onBring: (text: string) => void = () => {};
  @Prop allowAside: boolean = false;
  @Prop allowQuote: boolean = true;
  onAskAside: (text: string) => void = () => {};
  onQuoteReply: (selectedText: string, annotate: boolean) => void = () => {};
  onOpenFileRef: (path: string, line: number | null, endLine?: number | null) => void = () => {};
  @Prop canRun: boolean = false;
  runFor: (key: string) => BlockRun | null = () => null;

  @State toggledDetails: Array<string> = [];

  private isDetailsOpen(idx: string, defaultOpen: boolean): boolean {
    const toggled = this.toggledDetails.includes(idx);
    return toggled ? !defaultOpen : defaultOpen;
  }

  private toggleDetailsAt(idx: string): void {
    if (this.toggledDetails.includes(idx)) {
      const next: Array<string> = [];
      for (let i = 0; i < this.toggledDetails.length; i++) {
        if (this.toggledDetails[i] !== idx) {
          next.push(this.toggledDetails[i]);
        }
      }
      this.toggledDetails = next;
    } else {
      this.toggledDetails = [...this.toggledDetails, idx];
    }
  }

  private parseBlocks(): Array<MdBlock> {
    if (this.markdown.trim().length === 0) {
      return [];
    }
    return buildMarkdownBlocks(this.markdown, (utf8: Uint8Array) => napi.markdownParse(utf8), {
      streaming: this.streaming,
      basePath: this.basePath,
    });
  }

  private computeTableColumnWidth(blk: MdBlock, colIdx: number): number {
    let maxUnits: number = 6;
    if (colIdx < blk.head.length) {
      let hUnits: number = 0;
      for (let i = 0; i < blk.head[colIdx].length; i++) {
        hUnits += measureVisualCharUnits(blk.head[colIdx][i].text);
      }
      if (hUnits > maxUnits) maxUnits = hUnits;
    }
    for (let r = 0; r < blk.rows.length; r++) {
      if (colIdx < blk.rows[r].length) {
        let cUnits: number = 0;
        for (let i = 0; i < blk.rows[r][colIdx].length; i++) {
          cUnits += measureVisualCharUnits(blk.rows[r][colIdx][i].text);
        }
        if (cUnits > maxUnits) maxUnits = cUnits;
      }
    }
    return Math.min(300, Math.max(104, Math.round(maxUnits * 7.8 + 26)));
  }

  private tableTextAlign(blk: MdBlock, colIdx: number): TextAlign {
    const a = colIdx < blk.align.length ? blk.align[colIdx] : null;
    if (a === 'c' || a === 'center') return TextAlign.Center;
    if (a === 'r' || a === 'right') return TextAlign.End;
    return TextAlign.Start;
  }

  private calloutAccentHex(kind: string | null): string {
    if (kind === 'Caution') return this.palette.danger;
    if (kind === 'Warning') return this.palette.indicatorOrange;
    if (kind === 'Tip') return this.palette.success;
    return this.palette.brandAccent;
  }

  private buildSelectionMenu(fullPlainText: string): EditMenuOptions {
    const replyId = TextMenuItemId.of('hermesh_quote_reply');
    const markId = TextMenuItemId.of('hermesh_quote_mark');
    const asideId = TextMenuItemId.of('hermesh_ask_aside');
    const bringId = TextMenuItemId.of('hermesh_bring_to_main');
    const self = this;
    const opts: EditMenuOptions = {
      onCreateMenu(menuItems: Array<TextMenuItem>): Array<TextMenuItem> {
        const combined: Array<TextMenuItem> = [];
        if (self.allowQuote) {
          combined.push({ id: replyId, content: L('Reply') });
          combined.push({ id: markId, content: L('Mark') });
        }
        if (self.allowBring) combined.push({ id: bringId, content: L('Take to Main Chat') });
        if (self.allowAside) combined.push({ id: asideId, content: L('Ask Aside') });
        for (let i = 0; i < menuItems.length; i++) {
          combined.push(menuItems[i]);
        }
        return combined;
      },
      onMenuItemClick(menuItem: TextMenuItem, range: TextRange): boolean {
        const start = range.start ?? 0;
        const end = range.end ?? fullPlainText.length;
        const snippet = fullPlainText.slice(Math.max(0, start), Math.max(start, end)).trim();
        if (menuItem.id.equals(bringId)) {
          if (snippet) self.onBring(snippet);
          return true;
        }
        if (menuItem.id.equals(asideId)) {
          if (snippet) self.onAskAside(snippet);
          return true;
        }
        if (menuItem.id.equals(replyId)) {
          if (snippet.length > 0) {
            self.onQuoteReply(snippet, false);
          }
          return true;
        }
        if (menuItem.id.equals(markId)) {
          if (snippet.length > 0) {
            self.onQuoteReply(snippet, true);
          }
          return true;
        }
        return false;
      },
    };
    return opts;
  }

  build() {
    Column({ space: 12 }) {
      ForEach(
        this.parseBlocks(),
        (blk: MdBlock, idx: number) => {
          this.renderBlock(blk, idx, String(idx))
        },
        (blk: MdBlock, idx: number) => `${blk.kind}-${idx}-${blk.text.length}-${this.streaming}-${this.palette.isDark}`
      )
    }
    .constraintSize({ maxWidth: '100%' })
    .alignItems(HorizontalAlign.Start)
    .bindContentCover($$this.galleryOpen, this.gallery)
  }

  @Builder
  renderInlineMathSpan(tex: string, fontSize: number) {
    this.renderInlineMathEntry(tex, fontSize, renderMathToPixelMap(tex, Math.round(fontSize * 2.6), false, this.palette.mathArgb))
  }

  @Builder
  renderInlineMathEntry(tex: string, fontSize: number, entry: RenderedMathEntry) {
    if (entry.ok && entry.pixelMap !== null) {
      ImageSpan(entry.pixelMap)
        .size({
          width: `${Math.max(8, Math.round(px2vp(entry.widthPx)))}vp`,
          height: `${Math.max(10, Math.round(px2vp(entry.heightPx)))}vp`,
        })
        .verticalAlign(ImageSpanAlignment.BASELINE)
    } else {
      Span(tex)
        .fontFamily('monospace')
        .fontStyle(FontStyle.Normal)
        .fontSize(fontSize - 1)
        .fontColor(this.palette.ink)
    }
  }

  @Builder
  renderRunsText(
    runs: Array<MdInlineRun>,
    fontSize: number,
    semiBoldDefault: boolean,
    align: TextAlign = TextAlign.Start,
    overrideColor: string = ''
  ) {
    Text() {
      ForEach(
        decoratedRuns(runs, this.marks, this.flash, this.resolvedFiles),
        (r: MdInlineRun, _rIdx: number) => {
          if (r.style.math !== null) {
            this.renderInlineMathSpan(r.style.math.tex, fontSize)
          } else {
            Span(r.style.code || r.style.file !== null ? `\u2009${r.text}\u2009` : r.text)
              .fontSize(r.style.code ? fontSize - 1.5 : fontSize)
              .fontFamily(r.style.code ? 'monospace' : 'sans-serif')
              .fontWeight(
                r.style.strong
                  ? FontWeight.Bold
                  : semiBoldDefault || r.style.file !== null
                    ? FontWeight.Medium
                    : FontWeight.Regular
              )
              .fontStyle(r.style.emph ? FontStyle.Italic : FontStyle.Normal)
              .fontColor(
                r.style.file !== null || r.style.link !== null
                  ? this.palette.accentText
                  : overrideColor.length > 0
                    ? overrideColor
                    : this.palette.ink
              )
              .textBackgroundStyle(
                r.style.flash ? { color: this.palette.warningSoft, radius: 3 } : r.style.code || r.style.file !== null
                  ? { color: this.palette.fill2, radius: 4.5 }
                  : { color: '#00000000', radius: 0 }
              )
              .decoration({
                type: r.style.mark ? TextDecorationType.Underline : r.style.strike ? TextDecorationType.LineThrough : TextDecorationType.None,
              })
              .onClick(() => {
                if (r.style.file !== null) {
                  this.onOpenFileRef(r.style.file.path, r.style.file.line, r.style.file.endLine);
                } else if (r.style.link !== null && r.style.link.length > 0) {
                  const url = r.style.link;
                  if (url.startsWith('http://') || url.startsWith('https://')) {
                    AppStore.instance.openExternalUrl(url);
                  } else {
                    this.onOpenFileRef(url, null, null);
                  }
                }
              })
          }
        },
        (_r: MdInlineRun, rIdx: number) => `run-${rIdx}-${_r.text}-${_r.style.mark}-${_r.style.flash}-${_r.style.file?.path ?? ""}`
      )
    }
    .fontSize(fontSize)
    .wordBreak(WordBreak.BREAK_WORD)
    .constraintSize({ maxWidth: '100%' })
    .lineHeight(Math.round(fontSize * 1.5))
    .fontFeature('"tnum" 1')
    .fontColor(overrideColor.length > 0 ? overrideColor : this.palette.ink)
    .textAlign(align)
    .copyOption(CopyOptions.LocalDevice)
    .editMenuOptions(this.buildSelectionMenu(runs.map((x: MdInlineRun) => x.text).join('')))
    .width(align === TextAlign.Start ? 'auto' : '100%')
  }

  @Builder
  renderBlock(blk: MdBlock, idx: number, blockPath: string) {
    if (blk.kind === 'heading') {
      Column() {
        this.renderRunsText(
          blk.runs,
          blk.level === 1 ? 21 : blk.level === 2 ? 18.5 : blk.level === 3 ? 16.5 : 15,
          true
        )
      }
      .width('100%')
      .padding({ top: idx > 0 ? 8 : 0 })
    } else if (blk.kind === 'paragraph') {
      this.renderRunsText(blk.runs, 15, false)
    } else if (blk.kind === 'math') {
      MathBlockView({
        tex: blk.text,
        displayMode: true,
        fontSizePx: 48,
        mathArgb: this.palette.mathArgb,
        palette: this.palette,
      })
    } else if (blk.kind === 'code') {
      if (blk.lang === 'math' || blk.lang === 'latex') {
        MathBlockView({
          tex: blk.text,
          displayMode: true,
          fontSizePx: 48,
          mathArgb: this.palette.mathArgb,
          palette: this.palette,
        })
      } else {
        CodeFenceCard({
          lang: blk.lang,
          code: blk.text,
          isDark: this.palette.isDark,
          palette: this.palette,
          canRun: this.canRun,
          run: this.canRun && effectiveCodeLang(blk.lang, blk.text).shell ? this.runFor(`${blockPath}:${blk.text}`) : null,
        })
      }
    } else if (blk.kind === 'diagram') {
      if (this.streaming) {
        CodeFenceCard({
          lang: 'mermaid',
          code: blk.text,
          isDark: this.palette.isDark,
          palette: this.palette,
        })
      } else {
        MermaidCardView({
          source: blk.text,
          isDark: this.palette.isDark,
          palette: this.palette,
        })
      }
    } else if (blk.kind === 'images') {
      Column({ space: 8 }) {
        ForEach(
          blk.images,
          (img: MdImageItem, imgIdx: number) => {
            if (this.imageSource(img.path).length > 0) {
              Column({ space: 4 }) {
                Image(this.imageSource(img.path))
                  .onClick(() => {
                    this.showGallery(img.path);
                  })
                  .width('100%')
                  .constraintSize({ maxHeight: 260 })
                  .objectFit(ImageFit.Contain)
                  .borderRadius(10)
                  .border({ width: 0.5, color: this.palette.separator })
                if (img.caption.length > 0) {
                  Text(img.caption)
                    .fontSize(12)
                    .fontColor(this.palette.inkSecondary)
                }
              }
              .width('100%')
            } else {
              Row({ space: 8 }) {
                SessionFileIconView({
                  name: img.path,
                  isDir: false,
                  sizeVp: 16,
                  isDark: this.palette.isDark,
                })
                Text(img.caption.length > 0 ? img.caption : fileBaseNameOnly(img.path))
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.palette.inkSecondary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .padding({ left: 10, right: 12, top: 6, bottom: 6 })
              .backgroundColor(this.palette.fill2)
              .borderRadius(8)
              .alignItems(VerticalAlign.Center)
              .onClick(() => {
                if (this.sessionId && !/^(?:[a-z][a-z0-9+.-]*:|\/\/)/i.test(img.path)) this.showGallery(img.path);
                else this.onOpenFileRef(img.path, null, null);
              })
              .onAppear(() => { this.loadWorkspaceImage(img.path); })
            }
          },
          (img: MdImageItem, imgIdx: number) => `img-${idx}-${imgIdx}-${img.path}`
        )
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    } else if (blk.kind === 'callout') {
      Column({ space: 6 }) {
        if (blk.callout !== null && blk.callout!.length > 0) {
          Text(blk.callout!)
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.calloutAccentHex(blk.callout))
        }
        ForEach(
          blk.blocks,
          (inner: MdBlock, cIdx: number) => {
            this.renderBlock(inner, cIdx, `${blockPath}.${cIdx}`)
          },
          (_inner: MdBlock, cIdx: number) => `co-${idx}-${cIdx}`
        )
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({ left: 14, right: 12, top: 10, bottom: 10 })
      .backgroundColor(this.palette.fill)
      .borderRadius(10)
      .clip(true)
      .border({
        width: { left: 3, top: 0.5, right: 0.5, bottom: 0.5 },
        color: {
          left: this.calloutAccentHex(blk.callout),
          top: this.palette.separator,
          right: this.palette.separator,
          bottom: this.palette.separator,
        },
      })
    } else if (blk.kind === 'quote') {
      Column({ space: 6 }) {
        ForEach(
          blk.blocks,
          (inner: MdBlock, qIdx: number) => {
            if (inner.kind === 'paragraph') {
              this.renderRunsText(inner.runs, 15, false, TextAlign.Start, this.palette.inkSecondary)
            } else {
              this.renderBlock(inner, qIdx, `${blockPath}.${qIdx}`)
            }
          },
          (_inner: MdBlock, qIdx: number) => `qt-${idx}-${qIdx}`
        )
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({ left: 12, top: 1, bottom: 1 })
      .border({ width: { left: 2.5 }, color: this.palette.separator })
    } else if (blk.kind === 'list') {
      Column({ space: 5 }) {
        ForEach(
          blk.items,
          (item: MdListItem, itemIdx: number) => {
            Row() {
              if (item.checked !== null) {
                Row() {
                  HermeshSymbol({
                    name: item.checked! ? 'checkmark.square' : 'square',
                    sizeVp: 16,
                    color: item.checked! ? this.palette.brandAccent : this.palette.inkSecondary,
                  })
                }
                .margin({ right: 7, top: 3 })
              } else {
                Text(blk.ordered ? `${blk.start + itemIdx}.` : '•')
                  .fontSize(15)
                  .lineHeight(22)
                  .fontFeature('"tnum" 1')
                  .fontColor(this.palette.inkTertiary)
                  .constraintSize({ minWidth: blk.ordered ? 20 : 14 })
                  .margin({ right: 4 })
              }

              Column({ space: 4 }) {
                ForEach(
                  item.blocks,
                  (ib: MdBlock, ibIdx: number) => {
                    this.renderBlock(ib, ibIdx, `${blockPath}.${itemIdx}.${ibIdx}`)
                  },
                  (_ib: MdBlock, ibIdx: number) => `li-${idx}-${itemIdx}-${ibIdx}`
                )
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
            }
            .width('100%')
            .alignItems(VerticalAlign.Top)
          },
          (_item: MdListItem, itemIdx: number) => `item-${idx}-${itemIdx}`
        )
      }
      .width('100%')
      .padding({ left: 4 })
    } else if (blk.kind === 'table') {
      Scroll() {
        Column() {
          // Table Header
          Row() {
            ForEach(
              blk.head,
              (cellRuns: Array<MdInlineRun>, colIdx: number) => {
                Column() {
                  this.renderRunsText(cellRuns, 13.5, true, this.tableTextAlign(blk, colIdx))
                }
                .width(this.computeTableColumnWidth(blk, colIdx))
                .padding({ left: 12, right: 12, top: 8, bottom: 8 })
              },
              (_cell: Array<MdInlineRun>, colIdx: number) => `th-${idx}-${colIdx}`
            )
          }
          .backgroundColor(this.palette.fill)
          .border({ width: { bottom: 0.5 }, color: this.palette.separator })

          // Table Rows
          ForEach(
            blk.rows,
            (rowCells: Array<Array<MdInlineRun>>, rowIdx: number) => {
              Row() {
                ForEach(
                  rowCells,
                  (cellRuns: Array<MdInlineRun>, colIdx: number) => {
                    Column() {
                      this.renderRunsText(cellRuns, 13.5, false, this.tableTextAlign(blk, colIdx))
                    }
                    .width(this.computeTableColumnWidth(blk, colIdx))
                    .padding({ left: 12, right: 12, top: 7, bottom: 7 })
                  },
                  (_cell: Array<MdInlineRun>, colIdx: number) => `td-${idx}-${rowIdx}-${colIdx}`
                )
              }
              .border({
                width: { bottom: rowIdx < blk.rows.length - 1 ? 0.5 : 0 },
                color: this.palette.separator,
              })
            },
            (_row: Array<Array<MdInlineRun>>, rowIdx: number) => `tr-${idx}-${rowIdx}`
          )
        }
        .alignItems(HorizontalAlign.Start)
      }
      .scrollable(ScrollDirection.Horizontal)
      .align(Alignment.TopStart)
      .width('100%')
      .borderRadius(10)
      .clip(true)
      .border({ width: 0.5, color: this.palette.separator })
    } else if (blk.kind === 'details') {
      Column({ space: 8 }) {
        Row({ space: 7 }) {
          HermeshSymbol({
            name: this.isDetailsOpen(blockPath, blk.open) ? 'chevron.down' : 'chevron.right',
            sizeVp: 12,
            color: this.palette.inkSecondary,
            strokeWidth: 2.0,
          })
          Column() {
            if (blk.summary.length > 0) {
              this.renderRunsText(blk.summary, 14.5, true, TextAlign.Start, this.palette.accentText)
            } else {
              Text(L('Details'))
                .fontSize(14.5)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.accentText)
            }
          }
          .layoutWeight(1)
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .onClick(() => {
          this.toggleDetailsAt(blockPath);
        })

        if (this.isDetailsOpen(blockPath, blk.open)) {
          ForEach(
            blk.blocks,
            (inner: MdBlock, dIdx: number) => {
              this.renderBlock(inner, dIdx, `${blockPath}.${dIdx}`)
            },
            (_inner: MdBlock, dIdx: number) => `dt-${idx}-${dIdx}`
          )
        }
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 10, bottom: 10 })
      .borderRadius(10)
      .border({ width: 0.5, color: this.palette.separator })
      .alignItems(HorizontalAlign.Start)
    } else if (blk.kind === 'rule') {
      Divider()
        .color(this.palette.separator)
        .strokeWidth(0.5)
        .margin({ top: 4, bottom: 4 })
    }
  }
}
