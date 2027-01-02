import { copyTextToClipboard, HermeshPalette, HermeshSymbol, LIGHT_PALETTE } from '../design/Theme';
import { kitL, L, maskSecrets, parseTerminalLines, StreamHandle, stripTerminalEscapes, TerminalColor, TerminalLine, TerminalSpan, WorkspaceShellOutput } from '../gen/hermesh_sdk';
import { AppStore } from '../model/AppModel';

function formatShellDurationMs(ms: number): string {
  const sec = Math.max(0, ms / 1000);
  return sec < 10 ? `${sec.toFixed(1)}s` : `${Math.round(sec)}s`;
}

function byteToHex2(n: number): string {
  const clamped = Math.max(0, Math.min(255, Math.round(n)));
  const hex = clamped.toString(16).toUpperCase();
  return hex.length === 1 ? `0${hex}` : hex;
}

export function applyAlphaToHex(hexColor: string, alphaHex: string): string {
  if (hexColor.startsWith('#') && hexColor.length === 7) {
    return `#${alphaHex}${hexColor.slice(1)}`;
  }
  return hexColor;
}

function resolveTerminalSpanColor(
  c: TerminalColor | null,
  diffKind: string | null,
  dim: boolean,
  isDark: boolean,
  defaultHex: string
): string {
  let baseHex = defaultHex;
  if (c !== null) {
    if (c.kind === 'gray') {
      baseHex = isDark ? '#A3A19A' : '#595853';
    } else if (c.kind === 'red') {
      baseHex = isDark ? '#F87171' : '#DC2626';
    } else if (c.kind === 'green') {
      baseHex = isDark ? '#4ADE80' : '#16A34A';
    } else if (c.kind === 'yellow') {
      baseHex = isDark ? '#FBBF24' : '#CA8A04';
    } else if (c.kind === 'blue') {
      baseHex = isDark ? '#60A5FA' : '#2563EB';
    } else if (c.kind === 'magenta') {
      baseHex = isDark ? '#C084FC' : '#9333EA';
    } else if (c.kind === 'cyan') {
      baseHex = isDark ? '#22D3EE' : '#0891B2';
    } else if (c.kind === 'fg') {
      baseHex = isDark ? '#F3F2EE' : '#171717';
    } else if (c.kind === 'rgb') {
      const r = c.r ?? 160;
      const g = c.g ?? 160;
      const b = c.b ?? 160;
      baseHex = `#${byteToHex2(r)}${byteToHex2(g)}${byteToHex2(b)}`;
    }
  } else if (diffKind === 'add') {
    baseHex = isDark ? '#4ADE80' : '#16A34A';
  } else if (diffKind === 'del') {
    baseHex = isDark ? '#F87171' : '#DC2626';
  } else if (diffKind === 'hunk') {
    baseHex = isDark ? '#22D3EE' : '#0891B2';
  } else if (diffKind === 'meta') {
    baseHex = isDark ? '#6E6D67' : '#8E8C84';
  }
  return dim ? applyAlphaToHex(baseHex, '99') : baseHex;
}

function resolveTerminalLineBg(diffKind: string | null, isDark: boolean): string {
  if (diffKind === 'add') {
    return isDark ? '#1F4ADE80' : '#1416A34A';
  }
  if (diffKind === 'del') {
    return isDark ? '#1FF87171' : '#14DC2626';
  }
  return 'transparent';
}

@Component
export struct AnsiTerminalTextView {
  @Prop rawText: string = '';
  @Prop palette: HermeshPalette = LIGHT_PALETTE;
  @Prop forceDark: boolean = false;
  @Prop fontSizeVp: number = 11.5;

  private effectiveDark(): boolean {
    return this.forceDark || this.palette.isDark;
  }

  private defaultFg(): string {
    if (this.forceDark) {
      return '#D6D5CE';
    }
    return this.palette.inkSecondary;
  }

  private parsedLines(): Array<TerminalLine> {
    const masked = maskSecrets(this.rawText);
    return parseTerminalLines(masked);
  }

  build() {
    if (this.rawText.length > 32768) {
      Text(stripTerminalEscapes(maskSecrets(this.rawText)))
        .fontFamily('monospace')
        .fontSize(this.fontSizeVp)
        .lineHeight(Math.round(this.fontSizeVp * 1.48))
        .fontColor(this.defaultFg())
        .width('100%')
        .copyOption(CopyOptions.LocalDevice)
    } else {
      Column({ space: 1 }) {
        ForEach(
          this.parsedLines(),
          (ln: TerminalLine, lIdx: number) => {
            Text() {
              ForEach(
                ln.spans,
                (sp: TerminalSpan, sIdx: number) => {
                  Span(sp.text.length > 0 ? sp.text : lIdx < this.parsedLines().length - 1 && ln.spans.length === 1 ? ' ' : '')
                    .fontColor(
                      resolveTerminalSpanColor(
                        sp.style !== null ? sp.style.color : null,
                        ln.diff,
                        sp.style !== null && sp.style.dim,
                        this.effectiveDark(),
                        this.defaultFg()
                      )
                    )
                    .fontWeight(sp.style !== null && sp.style.bold ? FontWeight.Bold : FontWeight.Regular)
                    .fontStyle(sp.style !== null && sp.style.italic ? FontStyle.Italic : FontStyle.Normal)
                    .decoration({
                      type:
                        sp.style !== null && sp.style.underline
                          ? TextDecorationType.Underline
                          : TextDecorationType.None,
                    })
                },
                (_sp: TerminalSpan, sIdx: number) => `ts-${lIdx}-${sIdx}`
              )
            }
            .fontFamily('monospace')
            .fontSize(this.fontSizeVp)
            .lineHeight(Math.round(this.fontSizeVp * 1.48))
            .width('100%')
            .backgroundColor(resolveTerminalLineBg(ln.diff, this.effectiveDark()))
            .copyOption(CopyOptions.LocalDevice)
          },
          (_ln: TerminalLine, lIdx: number) => `tl-${lIdx}-${this.rawText.length}-${this.forceDark}`
        )
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
  }
}

// Owned by the session, not by a recycled transcript row.
@Observed
export class BlockRun {
  machineId: string = '';
  sessionId: string = '';
  noteInteraction: () => void = () => {};
  send: (body: string) => Promise<void> = async () => {};
  onStateChange: () => void = () => {};
  private generation: number = 0;
  private shellHandle: StreamHandle | null = null;
  expanded: boolean = false;
  pendingShellCmd: string = '';
  pendingShellDestructive: boolean = false;
  shellRawOutput: string = '';
  shellRunning: boolean = false;
  shellStopped: boolean = false;
  shellExitCode: number = 0;
  shellStartedAtMs: number = 0;
  shellDurationMs: number = 0;
  shellTimedOut: boolean = false;
  shellTruncated: boolean = false;
  shellErrorMessage: string = '';
  shellSentToChat: boolean = false;

  run(cmd: string, destructive: boolean): void {
    if (this.shellRunning) { this.expanded = true; return; }
    this.noteInteraction();
    this.pendingShellCmd = cmd;
    this.pendingShellDestructive = destructive;
    this.shellRawOutput = '';
    this.shellRunning = false;
    this.shellStopped = false;
    this.shellExitCode = 0;
    this.shellDurationMs = 0;
    this.shellTimedOut = false;
    this.shellTruncated = false;
    this.shellErrorMessage = '';
    this.shellSentToChat = false;
    this.expanded = true;
    this.onStateChange();
    if (!destructive) {
      this.executeConfirmedShell();
    }
  }

  executeConfirmedShell(): void {
    const eng = AppStore.instance.getEngine();
    if (eng === null || this.pendingShellCmd.length === 0) {
      return;
    }
    if (this.shellHandle !== null) {
      this.shellHandle.close();
      this.shellHandle = null;
    }
    const generation = ++this.generation;
    this.shellRunning = true;
    this.shellStopped = false;
    this.shellSentToChat = false;
    this.shellExitCode = 0;
    this.shellStartedAtMs = Date.now();
    this.shellDurationMs = 0;
    this.shellTimedOut = false;
    this.shellTruncated = false;
    this.shellErrorMessage = '';
    this.pendingShellDestructive = false;
    this.shellRawOutput = '';
    this.onStateChange();
    this.shellHandle = eng.runWorkspaceShell(
      this.machineId,
      this.sessionId,
      this.pendingShellCmd,
      (ev: WorkspaceShellOutput) => {
        if (generation !== this.generation) return;
        if (ev.chunk.length > 0) {
          this.shellRawOutput += ev.chunk;
        }
        if (ev.truncated) {
          this.shellTruncated = true;
        }
        if (ev.done) {
          this.shellRunning = false;
          this.shellExitCode = ev.exitCode;
          this.shellTimedOut = ev.timedOut;
          this.shellTruncated = ev.truncated;
          this.shellErrorMessage = ev.errorMessage;
          this.shellDurationMs = ev.durationMs > 0 ? ev.durationMs : Math.max(1, Date.now() - this.shellStartedAtMs);
          this.onStateChange();
        }
      }
    );
  }

  stopRunningShell(): void {
    this.generation++;
    if (this.shellHandle !== null) {
      this.shellHandle.close();
      this.shellHandle = null;
    }
    if (this.shellRunning) {
      this.shellRunning = false;
      this.shellStopped = true;
      this.shellExitCode = -1;
      this.shellDurationMs = Math.max(1, Date.now() - this.shellStartedAtMs);
      this.onStateChange();
    }
  }

  async sendShellOutputToChat(): Promise<void> {
    if (this.shellSentToChat || this.shellRunning) {
      return;
    }
    const eng = AppStore.instance.getEngine();
    if (eng === null) {
      return;
    }
    const plain = stripTerminalEscapes(maskSecrets(this.shellRawOutput)).trim();
    const header = `$ ${this.pendingShellCmd}`;
    const resultLine = this.shellStopped
      ? L('Stopped')
      : L('Command result (exit code %lld):', this.shellExitCode);
    const body =
      plain.length > 0
        ? `\`\`\`console\n${header}\n${plain}\n\`\`\`\n${resultLine}`
        : `\`\`\`console\n${header}\n\`\`\`\n${resultLine}`;
    this.shellSentToChat = true;
    try {
      await this.send(body);
      this.expanded = false;
    } catch (err) {
      this.shellSentToChat = false;
      AppStore.instance.showToast(err instanceof Error ? err.message : String(err));
    }
  }
}

@Component
export struct InlineTerminalDrawer {
  @ObjectLink run: BlockRun;
  @Prop palette: HermeshPalette = LIGHT_PALETTE;
  @Prop canSend: boolean = false;

  @State runningElapsed: number = 0;
  private timerId: number = -1;
  private scroller: Scroller = new Scroller();
  private stickToBottom: boolean = true;

  aboutToAppear(): void {
    this.stopTicker();
    this.timerId = setInterval(() => {
      if (this.run.shellRunning) {
        this.runningElapsed = Math.max(0, Date.now() - this.run.shellStartedAtMs);
      }
    }, 100);
  }

  aboutToDisappear(): void {
    this.stopTicker();
  }

  private stopTicker(): void {
    if (this.timerId >= 0) {
      clearInterval(this.timerId);
      this.timerId = -1;
    }
  }

  private statusDotColor(): string {
    if (this.run.pendingShellDestructive) return this.palette.warning;
    if (this.run.shellRunning) return this.palette.brandAccent;
    if (this.run.shellStopped) return this.palette.inkSecondary;
    if (this.run.shellErrorMessage.length > 0) return this.palette.danger;
    if (this.run.shellTimedOut || this.run.shellExitCode !== 0) return this.palette.danger;
    return this.palette.success;
  }

  private statusLabelColor(): string {
    if (this.run.pendingShellDestructive) return this.palette.warning;
    if (this.run.shellRunning || this.run.shellStopped) return this.palette.inkSecondary;
    if (this.run.shellErrorMessage.length > 0) return this.palette.danger;
    if (this.run.shellTimedOut || this.run.shellExitCode !== 0) return this.palette.danger;
    return this.palette.success;
  }

  private statusLabel(): string {
    if (this.run.pendingShellDestructive) return L('Run this command?');
    if (this.run.shellRunning) return L('Running · %@', formatShellDurationMs(this.runningElapsed));
    if (this.run.shellStopped) return L('Stopped · %@', formatShellDurationMs(this.run.shellDurationMs));
    if (this.run.shellErrorMessage.length > 0) return this.run.shellErrorMessage;
    if (this.run.shellTimedOut) return L('Timed out · %@', formatShellDurationMs(this.run.shellDurationMs));
    if (this.run.shellExitCode === 0) return L('Exit 0 · %@', formatShellDurationMs(this.run.shellDurationMs));
    return L('Exit %lld · %@', this.run.shellExitCode, formatShellDurationMs(this.run.shellDurationMs));
  }

  build() {
    if (this.run.pendingShellCmd.length > 0) {
      Column({ space: 10 }) {
        Row({ space: 6 }) {
          Row()
            .width(6)
            .height(6)
            .borderRadius(3)
            .backgroundColor(this.statusDotColor())
          Text(this.statusLabel())
            .fontFamily('monospace')
            .fontSize(12)
            .fontColor(this.statusLabelColor())
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)

          HermeshSymbol({ name: this.run.expanded ? 'chevron.up' : 'chevron.down', sizeVp: 14, color: this.palette.ink })
            .padding(8)
            .accessibilityText(this.run.expanded ? L('Collapse') : L('Expand'))
            .onClick(() => { this.run.expanded = !this.run.expanded; })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        if (this.run.expanded) {
          Text(`$ ${this.run.pendingShellCmd}`)
            .fontFamily('monospace')
            .fontSize(12.5)
            .fontColor(this.palette.ink)
            .padding(11)
            .width('100%')
            .backgroundColor(this.palette.surfaceCode)
            .borderRadius(11)
            .border({ width: 0.5, color: this.palette.borderSubtle })
            .copyOption(CopyOptions.LocalDevice)

          if (this.run.pendingShellDestructive) {
            Column({ space: 8 }) {
              Row({ space: 6 }) {
                HermeshSymbol({
                  name: 'exclamationmark.triangle',
                  sizeVp: 15,
                  color: this.palette.warning,
                })
                Text(L('Run this command?'))
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.palette.warning)
              }
              Text(kitL('Approve only if you know this command and trust where it comes from.'))
                .fontSize(12.5)
                .fontColor(this.palette.inkSecondary)
              Row({ space: 10 }) {
                Button(L('Cancel'))
                  .layoutWeight(1)
                  .height(38)
                  .buttonStyle(ButtonStyleMode.NORMAL)
                  .backgroundColor(this.palette.surfaceElevated)
                  .fontColor(this.palette.ink)
                  .borderRadius(11)
                  .onClick(() => {
                    this.run.expanded = false;
                  })
                Button(L('Run'))
                  .layoutWeight(1)
                  .height(38)
                  .buttonStyle(ButtonStyleMode.EMPHASIZED)
                  .backgroundColor(this.palette.warning)
                  .fontColor('#FFFFFF')
                  .borderRadius(11)
                  .onClick(() => {
                    this.run.executeConfirmedShell();
                  })
              }
              .width('100%')
            }
            .width('100%')
            .padding(12)
            .backgroundColor(this.palette.warningSoft)
            .borderRadius(12)
            .alignItems(HorizontalAlign.Start)
          } else {
            Scroll(this.scroller) {
              Column({ space: 4 }) {
                if (this.run.shellRawOutput.length > 0) {
                  AnsiTerminalTextView({
                    rawText: this.run.shellRawOutput,
                    palette: this.palette,
                    forceDark: true,
                    fontSizeVp: 12,
                  })
                } else {
                  Text(
                    this.run.shellRunning
                      ? L('Waiting for output…')
                      : this.run.shellErrorMessage.length > 0
                        ? this.run.shellErrorMessage
                        : L('(no output)')
                  )
                    .fontFamily('monospace')
                    .fontSize(12)
                    .fontColor('#8E8C84')
                }
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
              .onSizeChange(() => {
                if (this.run.shellRunning && this.stickToBottom) {
                  this.scroller.scrollEdge(Edge.Bottom);
                }
              })
            }
            .align(Alignment.Top)
            .width('100%')
            .constraintSize({ minHeight: 110, maxHeight: 260 })
            .padding(12)
            .backgroundColor('#0A0B0F')
            .borderRadius(14)
            .onScroll((_x: number, _y: number) => {
              this.stickToBottom = this.scroller.isAtEnd();
            })

            if (!this.run.shellRunning && (this.run.shellRawOutput.length > 0 || this.run.shellDurationMs > 0)) {
              Row({ space: 10 }) {
                Button(L('Copy Output'))
                  .layoutWeight(1)
                  .height(38)
                  .fontSize(13)
                  .buttonStyle(ButtonStyleMode.NORMAL)
                  .backgroundColor(this.palette.surfaceElevated)
                  .fontColor(this.palette.ink)
                  .borderRadius(11)
                  .onClick(() => {
                    copyTextToClipboard(stripTerminalEscapes(this.run.shellRawOutput));
                    AppStore.instance.showToast(L('Copied'));
                  })
                if (this.canSend) {
                  Button(L('Send to Chat'))
                    .layoutWeight(1)
                    .height(38)
                    .fontSize(13)
                    .fontWeight(FontWeight.Bold)
                    .buttonStyle(ButtonStyleMode.EMPHASIZED)
                    .backgroundColor(this.palette.brandAccent)
                    .fontColor('#FFFFFF')
                    .borderRadius(11)
                    .enabled(!this.run.shellSentToChat)
                    .onClick(() => {
                      this.run.sendShellOutputToChat();
                    })
                }
              }
              .width('100%')
            }
          }
        }
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 10, bottom: 20 })
      .backgroundColor(this.palette.surface)
    }
  }
}
