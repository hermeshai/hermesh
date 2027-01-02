// The side session owns its transcript and draft, independently of the session underneath.
import { SymbolGlyphModifier, uiMaterial } from '@kit.ArkUI';
import {
  AgentLogoView,
  copyTextToClipboard,
  hermeshImmersiveMaterial,
  HermeshPalette,
  HermeshSymbol,
  LIGHT_PALETTE,
  NativeConfirmDialogHost,
  triggerHaptic,
} from '../design/Theme';
import {
  AttachmentRefDto, L, MessageQuoteDto, RichSessionDetailDto, RichTranscriptStepDto,
  SideChatInfoDto, SideModelDto, StreamHandle, ToolCallDetailDto,
} from '../gen/hermesh_sdk';
import { AppStore } from '../model/AppModel';
import { MarkdownView } from '../render/MarkdownView';

@Component
export struct SideChatPanel {
  @Prop keyboardOpen: boolean = false;
  @Prop bottomInsetVp: number = 0;
  @Prop parentId: string = '';
  @Prop machineId: string = '';
  @Prop @Watch('syncParent') info: SideChatInfoDto;
  @Prop @Watch('onQuoteSync') quoteVersion: number = 0;
  @Prop palette: HermeshPalette = LIGHT_PALETTE;
  @Prop mainStatus: string = '';
  close: () => void = () => {};
  bring: (step: RichTranscriptStepDto, text: string) => void = () => {};
  jumpToMainQuote: (itemId: string, text: string) => void = () => {};
  openFile: (path: string, line: number, end: number) => void = () => {};
  openAttachment: (att: AttachmentRefDto) => void = () => {};
  @State detail: RichSessionDetailDto | null = null;
  @State draft: string = '';
  @State files: Array<AttachmentRefDto> = [];
  @State quotes: Array<MessageQuoteDto> = [];
  @State model: SideModelDto | undefined = undefined;
  @State modelPickerOpen: boolean = false;
  @State modelSearchQuery: string = '';
  @State confirming: boolean = false;
  @State busy: boolean = false;
  @State sendingCount: number = 0;
  @State problem: string = '';
  @State retrying: boolean = false;
  @State sideId: string = '';
  @State pendingPrompt: string = '';
  @State expandedStepIds: Array<string> = [];
  private stream: StreamHandle | null = null;
  private timer: number = -1;
  private retryTimer: number = -1;
  private alive: boolean = false;
  private knownId: string = '';
  private atEnd: boolean = true;
  private scroller: Scroller = new Scroller();
  private unsubscribeStore: (() => void) | null = null;
  private backgroundPaused: boolean = false;
  private sideUnavailable: boolean = false;
  private lastStopSideId: string = '';

  aboutToAppear(): void {
    this.alive = true;
    const saved = AppStore.instance.getComposerDraft(this.parentId + ':side');
    this.draft = saved.text;
    this.files = saved.attachments;
    this.quotes = saved.quotes;
    this.backgroundPaused = AppStore.instance.isBackgrounded;
    this.unsubscribeStore = AppStore.instance.subscribe(() => {
      this.onAppStoreChanged();
    });
    this.syncParent();
  }

  aboutToDisappear(): void {
    this.alive = false;
    if (this.unsubscribeStore !== null) {
      this.unsubscribeStore();
      this.unsubscribeStore = null;
    }
    this.stream?.close();
    this.stream = null;
    this.knownId = '';
    clearTimeout(this.timer);
    clearTimeout(this.retryTimer);
    const eng = AppStore.instance.getEngine();
    if (eng !== null && this.parentId.length > 0) {
      eng.beginViewingSession(this.parentId);
    }
  }

  private onAppStoreChanged(): void {
    const nowBackground: boolean = AppStore.instance.isBackgrounded;
    if (nowBackground === this.backgroundPaused) return;
    this.backgroundPaused = nowBackground;
    if (nowBackground) {
      this.stream?.close();
      this.stream = null;
      clearTimeout(this.retryTimer);
      this.retryTimer = -1;
      this.retrying = false;
      return;
    }
    if (this.alive && !this.backgroundPaused && this.knownId.length > 0 && this.stream === null && !this.sideUnavailable) {
      this.follow(this.knownId);
    }
  }

  private isMachineOffline(): boolean {
    const machines = AppStore.instance.world.machines;
    for (let i = 0; i < machines.length; i++) {
      if (machines[i].machineId === this.machineId) {
        return !machines[i].online && !machines[i].local;
      }
    }
    return false;
  }

  private machineDisplayName(): string {
    const machines = AppStore.instance.world.machines;
    for (let i = 0; i < machines.length; i++) {
      if (machines[i].machineId === this.machineId) {
        return machines[i].name.length > 0 ? machines[i].name : this.machineId;
      }
    }
    return this.machineId;
  }

  private sidePlaceholder(): string {
    if (this.isMachineOffline()) {
      return L('%@ is offline, so you can’t ask right now', this.machineDisplayName());
    }
    if (this.quotes.length > 0) {
      return L('What about this part?');
    }
    return this.sideId.length > 0 ? L('Ask more…') : L('Ask something…');
  }

  private pickModel(model: SideModelDto, effort?: string): void {
    const was = this.model?.instanceId ?? '';
    const nextModel: SideModelDto = {
      instanceId: model.instanceId,
      model: model.model,
      label: model.label,
      reasoningEffort: effort !== undefined ? effort : model.reasoningEffort,
      efforts: model.efforts,
      providerName: model.providerName,
      agent: model.agent,
    };
    this.model = nextModel;
    if (
      model.instanceId !== was &&
      this.detail !== null && this.detail.session !== null &&
      model.instanceId !== this.detail.session.agent
    ) {
      AppStore.instance.showToast(L('Switched to %@, which sees a summary of the main conversation', model.label));
    }
  }

  private sideModelButtonLabel(): string {
    if (!this.model) return L('Model');
    const eff = (this.model.reasoningEffort ?? '').trim();
    return eff.length > 0 ? `${this.model.label} · ${eff}` : this.model.label;
  }

  private filteredSideModels(): Array<SideModelDto> {
    const q = this.modelSearchQuery.trim().toLowerCase();
    if (q.length === 0) return this.info.models;
    const out: Array<SideModelDto> = [];
    for (let i = 0; i < this.info.models.length; i++) {
      const m = this.info.models[i];
      if (
        m.label.toLowerCase().includes(q) ||
        m.model.toLowerCase().includes(q) ||
        (m.providerName ?? m.instanceId).toLowerCase().includes(q)
      ) {
        out.push(m);
      }
    }
    return out;
  }

  private sideProviderIds(models: Array<SideModelDto>): Array<string> {
    const ids: Array<string> = [];
    for (let i = 0; i < models.length; i++) {
      const pid = models[i].instanceId;
      if (!ids.includes(pid)) ids.push(pid);
    }
    return ids;
  }

  private sideModelsForProvider(models: Array<SideModelDto>, providerId: string): Array<SideModelDto> {
    return models.filter((m: SideModelDto) => m.instanceId === providerId);
  }

  private sideIsWorking(): boolean {
    const status = this.detail?.session?.status ?? '';
    return status === 'running' || status === 'preparing' || status === 'queued' || this.sendingCount > 0;
  }

  private toggleStepExpanded(stepId: string): void {
    if (this.expandedStepIds.includes(stepId)) {
      this.expandedStepIds = this.expandedStepIds.filter((id: string) => id !== stepId);
    } else {
      this.expandedStepIds = [...this.expandedStepIds, stepId];
    }
  }

  private onQuoteSync(): void {
    if (!this.alive || this.parentId.length === 0) return;
    const saved = AppStore.instance.getComposerDraft(this.parentId + ':side');
    this.quotes = saved.quotes.slice();
    try {
      this.getUIContext().getFocusController().requestFocus('side-input');
    } catch {
      // Focus controller may be unavailable during transitions
    }
  }

  private persist(): void {
    AppStore.instance.saveComposerDraft(this.parentId + ':side', {
      text: this.draft, attachments: this.files, quotes: this.quotes, planMode: false,
    });
  }

  syncParent(): void {
    if (this.info.id === this.knownId) return;
    this.knownId = this.info.id;
    this.sideUnavailable = false;
    if (!this.stream || this.sideId !== this.knownId) this.follow(this.knownId);
  }

  private follow(id: string): void {
    this.stream?.close();
    clearTimeout(this.retryTimer);
    this.retryTimer = -1;
    this.retrying = false;
    if (id !== this.sideId) this.detail = null;
    this.sideId = id;
    if (this.backgroundPaused) return;
    if (this.sideUnavailable && id === this.knownId) return;
    const eng = AppStore.instance.getEngine();
    if (!eng || !id || !this.alive || id === this.parentId) return;
    eng.beginViewingSession(id);
    this.sideUnavailable = false;
    this.stream = eng.subscribeRichSessionDetail(this.machineId, id, (next: RichSessionDetailDto) => {
      this.sideUnavailable = false;
      this.detail = next;
      if (this.pendingPrompt.length > 0) {
        for (let i = 0; i < next.steps.length; i++) {
          const st = next.steps[i];
          if (st.kind === 'user' && st.text.trim() === this.pendingPrompt.trim()) {
            this.pendingPrompt = '';
            break;
          }
        }
      }
      if (next.session?.status !== 'running') {
        this.lastStopSideId = '';
        eng.recordSessionInteraction();
      }
      if (this.atEnd && this.timer < 0) {
        this.timer = setTimeout(() => {
          this.timer = -1;
          if (this.atEnd) {
            try {
              this.scroller.scrollEdge(Edge.Bottom);
            } catch {
              // Scroller may not be attached
            }
          }
        }, 60);
      }
    }, (err?: string) => {
      this.stream = null;
      if (!this.alive) return;
      const message: string = (err ?? '').toLowerCase();
      if (message.includes('not_found') || message.includes('not found')) {
        this.sideUnavailable = true;
        this.retrying = false;
        this.problem = '';
        return;
      }
      if (this.backgroundPaused) return;
      this.retrying = true;
      this.retryTimer = setTimeout(() => {
        this.retryTimer = -1;
        this.follow(id);
      }, 3000);
    });
  }

  private async act(action: string): Promise<void> {
    const eng = AppStore.instance.getEngine();
    if (!eng) return;
    if (action !== 'send' && this.busy) return;
    const id = this.sideId;
    if (id === this.parentId) return;
    this.problem = '';
    if (action === 'send') {
      this.sendingCount++;
    } else {
      this.busy = true;
    }
    const sentDraft = this.draft;
    const sentQuotes = this.quotes.slice();
    const sentFiles = this.files.slice();
    try {
      if (action === 'send') {
        if (this.isMachineOffline()) {
          this.problem = L('Offline');
          return;
        }
        const promptText = this.draft.trim() || (this.quotes.length ? L('Explain this part.') : '');

        this.pendingPrompt = promptText;
        this.draft = '';
        this.quotes = [];
        this.files = [];
        this.persist();
        const target = id || await eng.openSideChat(this.parentId);
        if (!this.alive) throw new Error(L('Offline'));
        this.atEnd = true;
        if (this.sideId !== target) this.follow(target);
        const draftKey = this.parentId + ':side';
        await eng.sendRichMessage(this.machineId, target, promptText,
          sentFiles, sentQuotes, undefined, undefined, this.model);
        if (!this.alive) {
          return;
        }
        this.pendingPrompt = '';
        if (!this.draft && !this.files.length && !this.quotes.length) AppStore.instance.clearComposerDraft(draftKey);
        triggerHaptic('sent');
      } else if (action === 'stop' && id) {
        const force = this.lastStopSideId === id;
        this.lastStopSideId = id;
        await eng.interruptSession(this.machineId, id, force);
      } else if (action === 'clear' && id) {
        await eng.deleteSession(this.machineId, id);
        this.follow('');
        this.confirming = false;
        this.model = undefined;
        this.quotes = [];
        this.persist();
      } else if (action === 'fork' && id) {
        const created = await eng.forkFromTurn(this.machineId, id, 0, '');
        if (created && this.alive) {
          this.close();
          AppStore.instance.openSessionById(created, this.machineId);
        }
      } else if (action === 'earlier' && id && this.detail) {
        this.atEnd = false;
        const older = await eng.loadRichSessionDetail(this.machineId, id, this.detail.earliestItemSeq);
        if (this.sideId === id) this.detail = older;
      }
    } catch (err) {
      if (action === 'send') {
        this.draft = [sentDraft, this.draft].filter((s: string) => s.length > 0).join('\n');
        this.files = sentFiles.concat(this.files);
        this.quotes = sentQuotes.concat(this.quotes);
        this.pendingPrompt = '';
        this.persist();
      }
      this.problem = err instanceof Error ? err.message : L('Something went wrong');
      triggerHaptic('error');
    } finally {
      if (action === 'send') {
        this.sendingCount = Math.max(0, this.sendingCount - 1);
      } else {
        this.busy = false;
      }
    }
  }

  @Builder
  message(step: RichTranscriptStepDto) {
    if (step.kind === 'user') {
      Column({ space: 4 }) {
        ForEach(step.quotes, (q: MessageQuoteDto) => {
          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Row({ space: 6 }) {
              Column()
                .width(2.5)
                .borderRadius(1.5)
                .alignSelf(ItemAlign.Stretch)
                .backgroundColor(q.mark ? this.palette.mark : this.palette.brandAccent)
              Text(q.text)
                .fontSize(12)
                .fontColor(this.palette.inkSecondary)
                .maxLines(3)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .layoutWeight(1)
            }
            .width('100%')
          }
          .width('100%')
          .padding({ left: 6, right: 6, top: 4, bottom: 4 })
          .buttonStyle(ButtonStyleMode.NORMAL)
          .backgroundColor(this.palette.surface)
          .borderRadius(8)
          .onClick(() => {
            if (q.itemId.length > 0) {
              this.jumpToMainQuote(q.itemId, q.text);
            }
          })
        })
        ForEach(step.attachments, (file: AttachmentRefDto) => {
          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Row({ space: 5 }) {
              SymbolGlyph($r('sys.symbol.doc')).fontSize(14).fontColor([this.palette.brandAccent])
              Text(file.name).fontSize(13).fontColor(this.palette.brandAccent).maxLines(1)
            }
          }
          .padding({ left: 8, right: 10, top: 5, bottom: 5 })
          .buttonStyle(ButtonStyleMode.NORMAL)
          .backgroundColor(this.palette.surface)
          .borderRadius(12)
          .onClick(() => {
            this.openAttachment(file);
          })
        })
        Text(step.text).fontColor(this.palette.ink).copyOption(CopyOptions.LocalDevice)
      }
      .padding(12).backgroundColor(this.palette.brandAccentSoft).borderRadius(16)
      .alignSelf(ItemAlign.End)
    } else if (step.kind === 'agent') {
      MarkdownView({
        markdown: step.text, streaming: step.streaming, palette: this.palette,
        allowBring: !this.info.archived,
        onBring: (text: string) => { this.bring(step, text); },
        onOpenFileRef: (path: string, line: number | null, end?: number | null) => {
          this.openFile(path, line ?? 0, end ?? 0);
        },
        onQuoteReply: (text: string) => {
          if (this.info.archived || this.busy) return;
          const quote: MessageQuoteDto = {
            text: text, itemId: step.itemId, own: false, partial: text !== step.text, note: '', mark: false,
          };
          this.quotes = [...this.quotes, quote];
          this.persist();
        },
      })
    } else if (step.stepSummary.length > 0) {
      Column({ space: 6 }) {
        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Row({ space: 8 }) {
            if (step.runningToolCount > 0) {
              LoadingProgress().width(13).height(13).color(this.palette.brandAccent)
            } else {
              HermeshSymbol({
                name: step.kind === 'tool_group' ? 'terminal' : 'checkmark.circle',
                sizeVp: 13.5,
                color: this.palette.inkSecondary,
              })
            }
            Text(step.stepSummary)
              .fontSize(12.5)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.ink)
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
            HermeshSymbol({
              name: this.expandedStepIds.includes(step.id) ? 'chevron.down' : 'chevron.right',
              sizeVp: 11,
              color: this.palette.inkTertiary,
            })
          }
          .width('100%')
        }
        .width('100%')
        .padding(0)
        .borderRadius(8)
        .buttonStyle(ButtonStyleMode.TEXTUAL)
        .backgroundColor(Color.Transparent)
        .onClick(() => {
          this.toggleStepExpanded(step.id);
        })
        if (this.expandedStepIds.includes(step.id)) {
          if (step.toolCalls.length > 0) {
            Column({ space: 6 }) {
              ForEach(step.toolCalls, (tc: ToolCallDetailDto) => {
                Column({ space: 3 }) {
                  Row({ space: 6 }) {
                    Text(tc.toolName.length > 0 ? tc.toolName : tc.toolVerb)
                      .fontSize(12)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(tc.isError ? this.palette.danger : this.palette.ink)
                      .maxLines(1)
                      .layoutWeight(1)
                    if (tc.toolObject.length > 0) {
                      Text(tc.toolObject)
                        .fontFamily('monospace')
                        .fontSize(11)
                        .fontColor(this.palette.inkTertiary)
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                    }
                  }
                  .width('100%')
                  if (tc.input.trim().length > 0) {
                    Text(tc.input.trim())
                      .fontFamily('monospace')
                      .fontSize(11.5)
                      .fontColor(this.palette.inkSecondary)
                      .maxLines(3)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                  if (tc.output.trim().length > 0) {
                    Text(tc.output.trim())
                      .fontFamily('monospace')
                      .fontSize(11.5)
                      .fontColor(this.palette.inkSecondary)
                      .maxLines(6)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .copyOption(CopyOptions.LocalDevice)
                  }
                }
                .width('100%')
                .padding(8)
                .backgroundColor(this.palette.bg)
                .borderRadius(8)
                .alignItems(HorizontalAlign.Start)
              }, (tc: ToolCallDetailDto) => `stc-${tc.callId}-${tc.running}-${tc.isError}`)
            }
            .width('100%')
          } else if (step.text.trim().length > 0) {
            Text(step.text)
              .fontSize(12)
              .fontFamily('monospace')
              .fontColor(this.palette.inkSecondary)
              .padding(8)
              .width('100%')
              .backgroundColor(this.palette.bg)
              .borderRadius(8)
              .copyOption(CopyOptions.LocalDevice)
          }
        }
      }
      .width('100%')
      .padding({ left: 10, right: 10, top: 8, bottom: 8 })
      .backgroundColor(this.palette.surface)
      .borderRadius(12)
      .border({ width: 0.5, color: this.palette.borderSubtle })
      .alignItems(HorizontalAlign.Start)
    }
    if ((step.kind === 'agent' || step.kind === 'user') && !step.streaming && step.text.trim()) {
      Row({ space: 12 }) {
        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Text(L('Copy')).fontColor(this.palette.inkSecondary).fontSize(13)
        }
        .buttonStyle(ButtonStyleMode.TEXTUAL)
        .backgroundColor(Color.Transparent)
        .padding({ left: 4, right: 4, top: 2, bottom: 2 })
        .borderRadius(6)
        .onClick(() => { copyTextToClipboard(step.text); })
        if (!this.info.archived) {
          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Text(L('Take to Main Chat')).fontColor(this.palette.brandAccent).fontSize(13)
          }
          .id('side-bring-' + step.id)
          .buttonStyle(ButtonStyleMode.TEXTUAL)
          .backgroundColor(Color.Transparent)
          .padding({ left: 4, right: 4, top: 2, bottom: 2 })
          .borderRadius(6)
          .onClick(() => { this.bring(step, step.text); })
        }
      }.alignSelf(step.kind === 'user' ? ItemAlign.End : ItemAlign.Start)
    }
  }

  build() {
    Column({ space: 10 }) {
      Row({ space: 8 }) {
        Column() {
          Text(L('Side Chat')).fontWeight(FontWeight.Bold).fontSize(19).fontColor(this.palette.ink)
          Text(this.mainStatus === 'running' ? L('The main chat is working') :
            this.mainStatus === 'waiting' ? L('The main chat is waiting for you') : L('The main chat is done'))
            .id('side-main-status').maxLines(1).fontSize(12).fontColor(this.palette.inkSecondary)
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        if (this.sideId.length > 0) {
          Button({ type: ButtonType.Circle, stateEffect: true }) {
            SymbolGlyph($r('sys.symbol.more')).fontSize(20).fontColor([this.palette.ink])
          }.width(40).height(40).id('side-more').accessibilityText(L('Side Chat Menu'))
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.surface)
            .enabled(!this.busy)
            .bindMenu(this.actions())
        }
        Button({ type: ButtonType.Circle, stateEffect: true }) {
          SymbolGlyph($r('sys.symbol.xmark')).fontSize(20).fontColor([this.palette.ink])
        }.width(40).height(40).id('side-close').accessibilityText(L('Close'))
          .buttonStyle(ButtonStyleMode.NORMAL)
          .backgroundColor(this.palette.surface)
          .onClick(() => { this.close(); })
      }.width('100%')
      if (this.mainStatus === 'waiting') {
        Button({ type: ButtonType.Capsule, stateEffect: true }) {
          Row({ space: 6 }) {
            SymbolGlyph($r('sys.symbol.arrow_left')).fontSize(13).fontColor([this.palette.brandAccent])
            Text(L('The main chat is waiting for you')).fontSize(13).fontWeight(FontWeight.Medium).fontColor(this.palette.brandAccent)
          }
        }
        .height(32)
        .padding({ left: 12, right: 12 })
        .buttonStyle(ButtonStyleMode.NORMAL)
        .backgroundColor(this.palette.brandAccentSoft)
        .onClick(() => { this.close(); })
      }
      if (this.confirming) {
        NativeConfirmDialogHost({
          title: L('Clear this side chat?'),
          message: L('Its questions and answers are deleted and can’t be restored. The main conversation isn’t affected.'),
          confirmLabel: L('Clear Side Chat'),
          cancelLabel: L('Cancel'),
          destructive: true,
          palette: this.palette,
          onConfirm: () => {
            this.confirming = false;
            void this.act('clear');
          },
          onCancel: () => {
            this.confirming = false;
          },
        })
      }
      Scroll(this.scroller) {
        Column({ space: 14 }) {
          if (!this.sideId || (this.detail !== null && this.detail.steps.length === 0)) {
            Text(L('Ask anything without interrupting')).fontWeight(FontWeight.Bold).fontSize(20).fontColor(this.palette.ink)
            Text(L('The side chat knows where the main conversation stands and can read the project’s files, but it changes nothing.'))
              .fontSize(15).lineHeight(22).fontColor(this.palette.inkSecondary)
            if (!this.info.archived && !this.quotes.length && !this.files.length && !this.draft && !this.busy && !this.sideId) {
              ForEach([L('How far along is it now?'), L('What has changed so far?'), L('Anything missed or risky?')],
                (question: string, index: number) => {
                  Button(question).id('side-suggestion-' + index).fontSize(14)
                    .fontColor(this.palette.ink).buttonStyle(ButtonStyleMode.NORMAL).backgroundColor(this.palette.surface)
                    .onClick(() => {
                      this.draft = question;
                      this.persist();
                      this.act('send');
                    })
                })
            }
          } else if (this.detail) {
            if (this.detail.hasEarlierItems) {
              Button(L('Load More'))
                .buttonStyle(ButtonStyleMode.NORMAL)
                .backgroundColor(this.palette.surfaceElevated)
                .fontColor(this.palette.ink)
                .onClick(() => { this.act('earlier'); })
            }
            ForEach(this.detail.steps, (step: RichTranscriptStepDto) => {
              this.message(step)
            }, (step: RichTranscriptStepDto) =>
              `${step.id}-${step.text.length}-${step.streaming}-${step.runningToolCount}-${step.stepSummary.length}-${this.expandedStepIds.includes(step.id) ? 1 : 0}`)
            if (this.pendingPrompt.length > 0) {
              Column() {
                Text(this.pendingPrompt).fontColor(this.palette.ink).opacity(0.75)
              }
              .padding(12)
              .backgroundColor(this.palette.brandAccentSoft)
              .borderRadius(16)
              .alignSelf(ItemAlign.End)
            }
            if (this.sideIsWorking()) {
              Row({ space: 8 }) {
                LoadingProgress()
                  .width(14)
                  .height(14)
                  .color(this.palette.brandAccent)
                Column({ space: 2 }) {
                  Text(this.detail?.focusText.length === 0 ? L('Working…') : (this.detail?.focusText ?? L('Working…')))
                    .fontSize(13)
                    .fontColor(this.palette.ink)
                  if ((this.detail?.reasoningText ?? '').length > 0) {
                    Text(this.detail!.reasoningText)
                      .fontSize(12)
                      .fontColor(this.palette.inkSecondary)
                      .maxLines(3)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)
              }
              .width('100%')
              .padding(10)
              .backgroundColor(this.palette.surface)
              .borderRadius(12)
            }
            if (this.detail.sessionFailure) {
              Text(this.detail.sessionFailure.message).fontColor(this.palette.danger)
            }
          } else {
            LoadingProgress().width(32)
          }
        }.width('100%').padding({ top: 14, bottom: this.keyboardOpen ? 32 : 28 })
      }.layoutWeight(1).width('100%').align(Alignment.Top)
      .onSizeChange(() => { if (this.atEnd) this.scroller.scrollEdge(Edge.Bottom); })
      .onWillScroll((offset: number) => { if (offset < 0) this.atEnd = false; })
      .onReachEnd(() => { this.atEnd = true; })
      if (this.retrying || this.problem) {
        Row({ space: 8 }) {
          SymbolGlyph($r('sys.symbol.exclamationmark_triangle'))
            .fontSize(15)
            .fontColor([this.palette.indicatorOrange])
          Text(this.problem || L('Retrying…'))
            .fontSize(13)
            .fontColor(this.palette.ink)
            .layoutWeight(1)
        }
        .width('100%')
        .padding({ left: 10, right: 10, top: 8, bottom: 8 })
        .backgroundColor(this.palette.warningSoft)
        .borderRadius(10)
        .border({ width: 0.5, color: this.palette.indicatorOrange })
      }
      if (!this.info.archived) {
        Column({ space: 6 }) {
          ForEach(this.quotes, (q: MessageQuoteDto, idx: number) => {
            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Row({ space: 6 }) {
                SymbolGlyph($r('sys.symbol.xmark')).fontSize(14).fontColor([this.palette.inkSecondary])
                Text(q.text).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
                  .fontColor(this.palette.inkSecondary)
              }.width('100%')
            }
            .width('100%')
            .padding({ left: 6, right: 6, top: 4, bottom: 4 })
            .borderRadius(8)
            .buttonStyle(ButtonStyleMode.TEXTUAL)
            .backgroundColor(Color.Transparent)
            .onClick(() => { this.quotes.splice(idx, 1); this.persist(); })
          })
          ForEach(this.files, (file: AttachmentRefDto, idx: number) => {
            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Row({ space: 6 }) {
                SymbolGlyph($r('sys.symbol.xmark')).fontSize(14).fontColor([this.palette.brandAccent])
                Text(file.name).maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
                  .fontColor(this.palette.brandAccent)
              }.width('100%')
            }
            .width('100%')
            .padding({ left: 6, right: 6, top: 4, bottom: 4 })
            .borderRadius(8)
            .buttonStyle(ButtonStyleMode.TEXTUAL)
            .backgroundColor(Color.Transparent)
            .onClick(() => { this.files.splice(idx, 1); this.persist(); })
          })
          TextArea({ text: this.draft, placeholder: this.sidePlaceholder() })
            .id('side-input').maxLines(6).fontColor(this.palette.ink).backgroundColor(this.palette.surface)
            .onChange((text: string) => { this.draft = text; this.persist(); })
          Row({ space: 8 }) {
            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Row({ space: 4 }) {
                Text(this.sideModelButtonLabel())
                  .id('side-model')
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .fontSize(13.5)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.palette.brandAccent)
                HermeshSymbol({
                  name: 'chevron.down',
                  sizeVp: 10.5,
                  color: this.palette.brandAccent,
                })
              }
              .width('100%')
            }
            .layoutWeight(1)
            .padding({ left: 4, right: 4, top: 6, bottom: 6 })
            .borderRadius(10)
            .buttonStyle(ButtonStyleMode.TEXTUAL)
            .backgroundColor(Color.Transparent)
            .onClick(() => {
              this.modelSearchQuery = '';
              this.modelPickerOpen = true;
            })
            if (this.sideIsWorking() && this.sideId.length > 0) {
              Button(L('Stop'))
                .id('side-stop')
                .buttonStyle(ButtonStyleMode.NORMAL)
                .backgroundColor(this.palette.dangerSoft)
                .fontColor(this.palette.danger)
                .onClick(() => { this.act('stop'); })
            }
            Button({ type: ButtonType.Circle, stateEffect: true }) {
              SymbolGlyph($r('sys.symbol.arrow_up')).fontSize(20).fontColor([$r('app.color.fixed_light_content')])
            }.width(40).height(40).id('side-send').accessibilityText(L('Send')).buttonStyle(ButtonStyleMode.EMPHASIZED).backgroundColor(this.palette.brandAccent)
              .enabled(!this.isMachineOffline() && (this.draft.trim().length > 0 || this.quotes.length > 0 || this.files.length > 0))
              .onClick(() => { this.act('send'); })
          }.width('100%')
        }.enabled(!this.confirming && !this.isMachineOffline())
      }
    }
    .id('side-chat').padding({ left: 16, right: 16, top: 16, bottom: this.keyboardOpen ? 12 : this.bottomInsetVp + 12 }).backgroundColor(this.palette.bg).height('100%').width('100%')
    .bindSheet($$this.modelPickerOpen, this.renderSideModelPickerModal(), {
      height: '74%',
      preferType: SheetType.BOTTOM,
      dragBar: true,
      showClose: false,
      backgroundColor: this.palette.surface,
      systemMaterial: hermeshImmersiveMaterial(this.palette.isDark, uiMaterial.ImmersiveStyle.THICK, false),
    })
  }

  @Builder
  renderSideModelPickerModal() {
      Column({ space: 10 }) {
        Row({ space: 8 }) {
          Text(L('Model'))
            .fontSize(16.5)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.ink)
            .layoutWeight(1)
          Button({ type: ButtonType.Capsule, stateEffect: true }) {
            Text(L('Done'))
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.brandAccent)
          }
          .buttonStyle(ButtonStyleMode.TEXTUAL)
          .backgroundColor(Color.Transparent)
          .padding({ left: 8, right: 8, top: 4, bottom: 4 })
          .onClick(() => {
            this.modelPickerOpen = false;
          })
        }
        .width('100%')

        Search({ value: this.modelSearchQuery, placeholder: L('Search models…') })
          .width('100%')
          .height(38)
          .margin(0)
          .textFont({ size: 13.5 })
          .placeholderFont({ size: 13.5 })
          .fontColor(this.palette.ink)
          .placeholderColor(this.palette.inkTertiary)
          .backgroundColor(this.palette.surfaceElevated)
          .borderRadius(10)
          .onChange((v: string) => {
            this.modelSearchQuery = v;
          })

        Scroll() {
          Column({ space: 10 }) {
            Button({ type: ButtonType.Normal, stateEffect: true }) {
              Row({ space: 8 }) {
                Text(L('Default'))
                  .fontSize(14)
                  .fontWeight(this.model === undefined ? FontWeight.Bold : FontWeight.Medium)
                  .fontColor(this.palette.ink)
                  .layoutWeight(1)
                if (this.model === undefined) {
                  HermeshSymbol({ name: 'checkmark', sizeVp: 14, color: this.palette.brandAccent })
                }
              }
              .width('100%')
            }
            .width('100%')
            .padding({ left: 12, right: 12, top: 10, bottom: 10 })
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.model === undefined ? this.palette.brandAccentSoft : this.palette.fill)
            .borderRadius(12)
            .accessibilitySelected(this.model === undefined)
            .onClick(() => {
              this.model = undefined;
              this.modelPickerOpen = false;
            })

            ForEach(
              this.sideProviderIds(this.filteredSideModels()),
              (pid: string) => {
                Column({ space: 6 }) {
                  Row({ space: 6 }) {
                    AgentLogoView({
                      agentId: pid,
                      sizeVp: 16,
                      isDark: this.palette.isDark,
                    })
                    Text(
                      this.sideModelsForProvider(this.filteredSideModels(), pid)[0]?.providerName ?? pid
                    )
                      .fontSize(12.5)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.palette.inkSecondary)
                  }
                  .width('100%')

                  ForEach(
                    this.sideModelsForProvider(this.filteredSideModels(), pid),
                    (m: SideModelDto) => {
                      Column({ space: 6 }) {
                        Button({ type: ButtonType.Normal, stateEffect: true }) {
                          Row({ space: 8 }) {
                            Text(m.label)
                              .fontSize(13.5)
                              .fontWeight(
                                this.model?.instanceId === m.instanceId && this.model?.model === m.model
                                  ? FontWeight.Bold
                                  : FontWeight.Medium
                              )
                              .fontColor(this.palette.ink)
                              .layoutWeight(1)
                            if (this.model?.instanceId === m.instanceId && this.model?.model === m.model) {
                              HermeshSymbol({ name: 'checkmark', sizeVp: 14, color: this.palette.brandAccent })
                            }
                          }
                          .width('100%')
                        }
                        .borderRadius(0)
                        .buttonStyle(ButtonStyleMode.TEXTUAL)
                        .backgroundColor(Color.Transparent)
                        .padding(0)
                        .width('100%')
                        .accessibilitySelected(this.model?.instanceId === m.instanceId && this.model?.model === m.model)
                        .onClick(() => {
                          this.pickModel(m);
                          if ((m.efforts ?? []).length === 0) {
                            this.modelPickerOpen = false;
                          }
                        })

                        if (
                          this.model?.instanceId === m.instanceId &&
                          this.model?.model === m.model &&
                          (m.efforts ?? []).length > 0
                        ) {
                          Flex({ wrap: FlexWrap.Wrap }) {
                            ForEach(m.efforts ?? [], (eff: string) => {
                              Button({ type: ButtonType.Capsule, stateEffect: true }) {
                                Text(eff)
                                  .fontSize(11.5)
                                  .fontWeight(this.model?.reasoningEffort === eff ? FontWeight.Bold : FontWeight.Medium)
                                  .fontColor(this.model?.reasoningEffort === eff ? this.palette.fixedLight : this.palette.ink)
                              }
                              .height(26)
                              .padding({ left: 10, right: 10 })
                              .margin({ right: 6, bottom: 4 })
                              .buttonStyle(ButtonStyleMode.NORMAL)
                              .backgroundColor(
                                this.model?.reasoningEffort === eff
                                  ? this.palette.brandAccent
                                  : this.palette.surfaceElevated
                              )
                              .accessibilitySelected(this.model?.reasoningEffort === eff)
                              .onClick(() => {
                                this.pickModel(m, eff);
                              })
                            }, (eff: string) => `seff-${m.instanceId}-${m.model}-${eff}`)
                          }
                          .width('100%')
                        }
                      }
                      .width('100%')
                      .padding({ left: 12, right: 12, top: 9, bottom: 9 })
                      .backgroundColor(
                        this.model?.instanceId === m.instanceId && this.model?.model === m.model
                          ? this.palette.brandAccentSoft
                          : this.palette.fill
                      )
                      .borderRadius(12)
                    },
                    (m: SideModelDto) => `sm-${m.instanceId}-${m.model}-${this.model?.reasoningEffort ?? ''}`
                  )
                }
                .width('100%')
                .alignItems(HorizontalAlign.Start)
              },
              (pid: string) => `sp-${pid}`
            )
          }
          .width('100%')
        }
        .align(Alignment.Top)
        .layoutWeight(1)
        .width('100%')
      }
      .width('100%')
      .height('100%')
      .padding(16)
  }

  @Builder
  actions() {
    Menu() {
      if (!this.info.archived) {
        MenuItem({
          content: L('Turn into a Session'),
          symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.arrow_right_up_and_square')).fontSize(18).fontColor([this.palette.ink]),
        }).id('side-promote').onClick(() => { this.act('fork'); })
      }
      MenuItem({
        content: L('Clear Side Chat'),
        symbolStartIcon: new SymbolGlyphModifier($r('sys.symbol.trash')).fontSize(18).fontColor([this.palette.danger]),
      }).id('side-clear').contentFontColor(this.palette.danger).onClick(() => { this.confirming = true; })
    }
  }
}
