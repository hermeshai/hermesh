import { uiMaterial } from '@kit.ArkUI';
import {
  AgentLogoView, copyTextToClipboard, hermeshImmersiveMaterial, HermeshPalette, HermeshSymbol, LIGHT_PALETTE,
  NativeConfirmDialogHost, SharedGitDeliveryGlyphView,
} from '../design/Theme';
import {
  ArchiveCheckResultDto,
  currentLanguage,
  L,
  SessionGitMemberDto,
  SessionPullRequestDto,
  SessionTreeRowDto,
} from '../gen/hermesh_sdk';
import { AppStore } from '../model/AppModel';

interface RowActionItemSpec {
  id: string;
  label: string;
  subtitle?: string;
  icon: string;
  destructive: boolean;
  disabled?: boolean;
}

interface ContinueOnTargetItem {
  machineId: string;
  name: string;
  platform: string;
  blockedReason: string;
}

interface ResolvedContinueOnMenu {
  kind: string;
  reason: string;
  targets: Array<ContinueOnTargetItem>;
}

export function gitPushedTone(palette: HermeshPalette): string {
  return palette.gitAdd;
}

export function gitMergedTone(palette: HermeshPalette): string {
  return palette.gitMergedBadge;
}

// A session's delivered-code mark (iOS Session.gitMark): merged draws the merged glyph in merged purple, a draft PR the
// pushed glyph in secondary ink, and pushed the pushed glyph in pushed green.
export function gitMarkGlyphState(gitMark: string): string {
  return gitMark === 'merged' ? 'merged' : 'pr_open';
}

export function gitMarkTone(gitMark: string, palette: HermeshPalette): string {
  if (gitMark === 'merged') return gitMergedTone(palette);
  if (gitMark === 'draft') return palette.inkSecondary;
  return gitPushedTone(palette);
}

function resolveContinueOnMenuForRow(row: SessionTreeRowDto): ResolvedContinueOnMenu | null {
  const eng = AppStore.instance.getEngine();
  if (eng === null) return null;
  const state = eng.continueOnMenuState(row.sessionId);
  const targets: Array<ContinueOnTargetItem> = [];
  for (let i = 0; i < state.targetMachineIds.length; i++) {
    const mid = state.targetMachineIds[i];
    const m = AppStore.instance.world.machines.find((x) => x.machineId === mid);
    const pre = eng.preflightSessionMigration(row.sessionId, mid);
    targets.push({
      machineId: mid,
      name: m !== undefined ? m.name : mid,
      platform: m?.platform ?? '',
      blockedReason: pre !== null && pre.level === 'blocked' ? pre.reason : '',
    });
  }
  return {
    kind: state.kind,
    reason: state.reason,
    targets,
  };
}

function buildContextMenuActionSpecs(row: SessionTreeRowDto): Array<RowActionItemSpec> {
  const items: Array<RowActionItemSpec> = [];
  const continueOn: ResolvedContinueOnMenu | null = resolveContinueOnMenuForRow(row);
  if (row.indentLevel === 0 && !row.isHer) {
    if (continueOn === null) {
      items.push({
        id: 'migrate',
        label: L('Continue On'),
        icon: 'arrow.left.arrow.right',
        destructive: false,
      });
    } else if (continueOn.kind === 'targets') {
      const targets = continueOn.targets;
      if (targets.length === 0) {
        items.push({
          id: 'migrate',
          label: L('Continue On'),
          icon: 'arrow.left.arrow.right',
          destructive: false,
        });
      } else {
        for (let i = 0; i < targets.length; i++) {
          const t = targets[i];
          items.push({
            id: `migrate:${t.machineId}`,
            label: `${L('Continue On')} · ${t.name}`,
            subtitle: t.blockedReason.length > 0 ? t.blockedReason : undefined,
            icon: 'arrow.left.arrow.right',
            destructive: false,
            disabled: t.blockedReason.length > 0,
          });
        }
      }
    } else if (continueOn.kind === 'disabled') {
      items.push({
        id: 'migrate_disabled',
        label: L('Continue On'),
        subtitle: continueOn.reason.length > 0 ? continueOn.reason : L('Unavailable'),
        icon: 'arrow.left.arrow.right',
        destructive: false,
        disabled: true,
      });
    }
  }
  if (row.status !== 'archived' && row.indentLevel === 0) {
    items.push({
      id: 'pin',
      label: row.pinned ? L('Unpin') : L('Pin'),
      icon: row.pinned ? 'pin.slash' : 'pin',
      destructive: false,
    });
  }
  items.push({
    id: 'rename',
    label: L('Rename'),
    icon: 'pencil',
    destructive: false,
  });
  if (row.isActive) {
    items.push({
      id: 'interrupt',
      label: L('Interrupt'),
      icon: 'stop.circle',
      destructive: false,
    });
  }
  if (!row.isHer) {
    if (row.canShare) {
      items.push({
        id: 'collaborate',
        label: L('Invite to Collaborate'),
        icon: 'person.badge.plus',
        destructive: false,
      });
    }
    if (row.canPublish) {
      items.push({
        id: 'share',
        label: L('Share'),
        icon: 'square.and.arrow.up',
        destructive: false,
      });
    }
  }
  if (row.status === 'archived') {
    items.push({
      id: 'archive',
      label: L('Unarchive'),
      icon: 'tray.and.arrow.up',
      destructive: false,
    });
  } else {
    items.push({
      id: 'archive',
      label: !row.isArchivable && row.childCount > 0 ? L('Tasks are still running') : row.childCount > 0 ? L('Archive…') : L('Archive'),
      icon: 'archivebox',
      destructive: false,
    });
  }
  return items;
}

@Builder
export function SessionRowContextMenu(
  row: SessionTreeRowDto,
  palette: HermeshPalette,
  onAction: (id: string) => void
) {
  Menu() {
    ForEach(
      buildContextMenuActionSpecs(row),
      (spec: RowActionItemSpec) => {
        MenuItem({
          content: spec.label,
          labelInfo: spec.subtitle ?? '',
        })
          .enabled(
            !spec.disabled &&
              (spec.id !== 'archive' || row.status === 'archived' || row.isArchivable === true)
          )
          .onClick(() => {
            if (!spec.disabled) {
              onAction(spec.id);
            }
          })
      },
      (spec: RowActionItemSpec) => `ctx-${row.sessionId}-${spec.id}-${spec.label}`
    )
    MenuItem({ content: L('Delete…') })
      .contentFontColor(palette.danger)
      .onClick(() => {
        onAction('delete');
      })
  }
}

export function sessionDeleteMessage(row: SessionTreeRowDto): string {
  const parts: Array<string> = [];
  if (row.branch.length > 0) {
    parts.push(
      L(
        'Its record, conversation and worktree are deleted for good. The agent’s changes stay on the branch %@.',
        row.branch
      )
    );
  } else {
    parts.push(L('Its record and conversation are deleted for good.'));
  }
  if (row.isActive) {
    parts.push(L('Its turn in progress is interrupted first.'));
  }
  if (row.isHer) {
    parts.push(L('The tasks it sent are kept.'));
  }
  if (row.sharedPeople > 0) parts.push(L('%lld people it’s shared with will lose access.', row.sharedPeople));
  if (row.published) parts.push(L('It also stops being shared, and its link stops working.'));
  const lang = currentLanguage();
  const sep = lang.startsWith('zh') || lang.startsWith('ja') ? '' : ' ';
  return parts.join(sep);
}

@Component
export struct SessionActions {
  @Prop @Watch('onActionRowChanged') actionMenuRow: SessionTreeRowDto | null = null;
  @Prop searchExcerpt: string = '';
  @Prop searchExcerptLabel: string = '';
  @Prop palette: HermeshPalette = LIGHT_PALETTE;
  onAction: (id: string) => void = () => {};
  onClose: () => void = () => {};

  @State continueOnExpanded: boolean = false;
  @State sheetOpen: boolean = false;

  aboutToAppear(): void {
    this.continueOnExpanded = false;
    this.sheetOpen = this.actionMenuRow !== null;
    this.inspectCurrentRowGit();
  }

  private onActionRowChanged(): void {
    this.continueOnExpanded = false;
    this.sheetOpen = this.actionMenuRow !== null;
    this.inspectCurrentRowGit();
  }

  private inspectCurrentRowGit(): void {
    const row = this.actionMenuRow;
    const eng = AppStore.instance.getEngine();
    if (row !== null && eng !== null && !row.isHer && row.sessionId.length > 0) {
      eng.inspectSessionsGit([row.sessionId], false).catch(() => {});
    }
  }

  private isRowRunning(row: SessionTreeRowDto): boolean {
    return (
      row.collapsedMark.length === 0 &&
      !row.needsAttention &&
      !row.isFailed &&
      row.status !== 'waiting' &&
      row.status !== 'failed' &&
      (row.isActive || row.status === 'running')
    );
  }

  private hasRowGitPreview(row: SessionTreeRowDto): boolean {
    return (
      row.branch.length > 0 ||
      row.gitMark.length > 0 ||
      row.gitState.length > 0 ||
      row.gitPrNumber > 0 ||
      row.pullRequests.length > 0 ||
      row.gitMembers.length > 0 ||
      row.filesChanged > 0 ||
      row.insertions > 0 ||
      row.deletions > 0
    );
  }

  private rowGitGlyphState(row: SessionTreeRowDto): string {
    // A delivered session shows the mark iOS Session.gitMark draws; the branch glyph below only names a branch.
    if (row.gitMark.length > 0) {
      return gitMarkGlyphState(row.gitMark);
    }
    if (row.gitState === 'pushed') {
      return 'pr_open';
    }
    if (row.gitState === 'unpushed' || row.filesChanged > 0 || row.insertions > 0 || row.deletions > 0) {
      return 'dirty';
    }
    if (row.gitPrNumber > 0) {
      return 'pr_open';
    }
    return 'branch';
  }

  private rowGitTone(row: SessionTreeRowDto): string {
    if (row.gitMark.length > 0) {
      return gitMarkTone(row.gitMark, this.palette);
    }
    // iOS keeps a closed PR in secondary ink unless unpushed or uncommitted work still reads first.
    if (row.gitPrNumber > 0 && row.gitPrState === 'closed' && row.gitState !== 'unpushed' && row.gitState !== 'dirty') {
      return this.palette.inkSecondary;
    }
    if (row.gitState === 'pushed') {
      return gitPushedTone(this.palette);
    }
    if (row.gitState === 'unpushed' || row.filesChanged > 0 || row.insertions > 0 || row.deletions > 0) {
      return this.palette.gitDirty;
    }
    return this.palette.inkSecondary;
  }

  // The box is tinted by the state line's tone, as iOS gitSpec tints it.
  private rowGitBoxBg(row: SessionTreeRowDto): string {
    const tone = this.rowGitTone(row);
    if (tone === gitMergedTone(this.palette)) return this.palette.gitMergedBadgeSoft;
    if (tone === gitPushedTone(this.palette)) return this.palette.gitAddSoft;
    if (tone === this.palette.gitDirty) return this.palette.gitDirtySoft;
    return this.palette.surfaceElevated;
  }

  private rowGitBoxBorder(row: SessionTreeRowDto): string {
    const tone = this.rowGitTone(row);
    if (tone === gitMergedTone(this.palette)) return this.palette.gitMergedBadgeBorder;
    if (tone === gitPushedTone(this.palette)) return this.palette.gitAddBorder;
    if (tone === this.palette.gitDirty) return this.palette.gitDirtyBorder;
    return this.palette.borderSubtle;
  }

  private rowGitHeadline(row: SessionTreeRowDto): string {
    if (row.gitPrNumber > 0) {
      if (row.gitPrState === 'merged') {
        return `PR #${row.gitPrNumber} · ${L('Merged')}`;
      }
      if (row.gitPrState === 'closed') {
        return `PR #${row.gitPrNumber} · Closed`;
      }
      if (row.gitPrState === 'draft') {
        return `PR #${row.gitPrNumber} · ${L('Draft PR')}`;
      }
      return `PR #${row.gitPrNumber} · Open`;
    }
    if (row.gitState === 'unpushed') {
      const n = Math.max(1, row.gitCommitsAhead);
      return n === 1 ? L('1 local commit unpushed') : L('%lld local commits unpushed', n);
    }
    if (row.gitMark === 'merged') {
      return L('Merged');
    }
    if (row.gitMark === 'pushed' || row.gitState === 'pushed') {
      return L('Committed & pushed');
    }
    if (row.filesChanged > 0) {
      return row.filesChanged === 1
        ? L('1 uncommitted file')
        : L('%lld uncommitted files', row.filesChanged);
    }
    if (row.insertions > 0 || row.deletions > 0) {
      return L('Changes');
    }
    return L('No code changes');
  }

  private memberStateLabel(m: SessionGitMemberDto): string {
    if (m.pullRequests.length > 0) {
      const pr = m.pullRequests[0];
      const suffix = m.pullRequests.length > 1 ? ` +${m.pullRequests.length - 1}` : '';
      return `PR #${pr.number}${suffix}`;
    }
    if (m.state === 'dirty' || m.dirtyFiles > 0) {
      return m.dirtyFiles === 1 ? L('1 uncommitted file') : L('%lld uncommitted files', Math.max(1, m.dirtyFiles));
    }
    if (m.state === 'unpushed' || m.commitsAhead > 0) {
      const n = Math.max(1, m.commitsAhead);
      return n === 1 ? L('1 local commit unpushed') : L('%lld local commits unpushed', n);
    }
    if (m.state === 'pushed') return L('Committed & pushed');
    if (m.state === 'merged') return L('Merged');
    return L('No code changes');
  }

  private memberStateColor(m: SessionGitMemberDto): string {
    if (m.pullRequests.length > 0) {
      const st = m.pullRequests[0].state;
      if (st === 'merged') return gitMergedTone(this.palette);
      if (st === 'draft' || st === 'closed') return this.palette.inkSecondary;
      return gitPushedTone(this.palette);
    }
    if (m.state === 'merged') return gitMergedTone(this.palette);
    if (m.state === 'pushed') return gitPushedTone(this.palette);
    if (m.state === 'dirty' || m.state === 'unpushed' || m.dirtyFiles > 0 || m.commitsAhead > 0) {
      return this.palette.gitDirty;
    }
    return this.palette.inkSecondary;
  }

  private diffBlockColor(block: string): string {
    if (block === 'add' || block === '+') {
      return this.palette.gitAdd;
    }
    if (block === 'del' || block === '-') {
      return this.palette.gitDel;
    }
    return this.palette.fill3;
  }

  private copyActionRowBranch(): void {
    const row = this.actionMenuRow;
    if (row !== null && row.branch.length > 0) {
      copyTextToClipboard(row.branch);
      AppStore.instance.showToast(L('Copied'));
    }
  }

  private openActionRowPrUrl(): void {
    const row = this.actionMenuRow;
    if (row !== null && row.gitPrUrl.length > 0) {
      AppStore.instance.openExternalUrl(row.gitPrUrl);
    }
  }

  private resolveContinueOnMenu(row: SessionTreeRowDto): ResolvedContinueOnMenu | null {
    const eng = AppStore.instance.getEngine();
    if (eng === null) return null;
    const state = eng.continueOnMenuState(row.sessionId);
    const targets: Array<ContinueOnTargetItem> = [];
    for (let i = 0; i < state.targetMachineIds.length; i++) {
      const mid = state.targetMachineIds[i];
      const m = AppStore.instance.world.machines.find((x) => x.machineId === mid);
      const pre = eng.preflightSessionMigration(row.sessionId, mid);
      targets.push({
        machineId: mid,
        name: m !== undefined ? m.name : mid,
        platform: m?.platform ?? '',
        blockedReason: pre !== null && pre.level === 'blocked' ? pre.reason : '',
      });
    }
    return {
      kind: state.kind,
      reason: state.reason,
      targets,
    };
  }

  private rowPrimaryActionSpecs(
    row: SessionTreeRowDto,
    continueOn: ResolvedContinueOnMenu | null = null
  ): Array<RowActionItemSpec> {
    const items: Array<RowActionItemSpec> = [];
    if (row.indentLevel === 0 && !row.isHer) {
      if (continueOn === null) {
        items.push({
          id: 'migrate',
          label: L('Continue On'),
          icon: 'arrow.left.arrow.right',
          destructive: false,
        });
      } else if (continueOn.kind === 'targets') {
        const targets = continueOn.targets;
        if (targets.length === 1) {
          const t = targets[0];
          items.push({
            id: `migrate:${t.machineId}`,
            label: `${L('Continue On')} · ${t.name}`,
            subtitle: t.blockedReason.length > 0 ? t.blockedReason : undefined,
            icon: 'arrow.left.arrow.right',
            destructive: false,
            disabled: t.blockedReason.length > 0,
          });
        } else {
          items.push({
            id: targets.length > 1 ? 'migrate_expand' : 'migrate',
            label: L('Continue On'),
            icon: 'arrow.left.arrow.right',
            destructive: false,
          });
          if (this.continueOnExpanded && targets.length > 1) {
            for (let i = 0; i < targets.length; i++) {
              const t = targets[i];
              items.push({
                id: `migrate:${t.machineId}`,
                label: t.name,
                subtitle: t.blockedReason.length > 0 ? t.blockedReason : undefined,
                icon: t.platform.toLowerCase().includes('linux') ? 'desktopcomputer' : 'laptopcomputer',
                destructive: false,
                disabled: t.blockedReason.length > 0,
              });
            }
          }
        }
      } else if (continueOn.kind === 'disabled') {
        items.push({
          id: 'migrate_disabled',
          label: L('Continue On'),
          subtitle: continueOn.reason.length > 0 ? continueOn.reason : L('Unavailable'),
          icon: 'arrow.left.arrow.right',
          destructive: false,
          disabled: true,
        });
      }
    }
    if (row.status !== 'archived' && row.indentLevel === 0) {
      const pinSpec: RowActionItemSpec = {
        id: 'pin',
        label: row.pinned ? L('Unpin') : L('Pin'),
        icon: row.pinned ? 'pin.slash' : 'pin',
        destructive: false,
      };
      items.push(pinSpec);
    }
    const renSpec: RowActionItemSpec = {
      id: 'rename',
      label: L('Rename'),
      icon: 'pencil',
      destructive: false,
    };
    items.push(renSpec);
    if (row.isActive) {
      const intSpec: RowActionItemSpec = {
        id: 'interrupt',
        label: L('Interrupt'),
        icon: 'stop.circle',
        destructive: false,
      };
      items.push(intSpec);
    }
    if (!row.isHer) {
      if (row.canShare) {
        const colSpec: RowActionItemSpec = {
          id: 'collaborate',
          label: L('Invite to Collaborate'),
          icon: 'person.badge.plus',
          destructive: false,
        };
        items.push(colSpec);
      }
      if (row.canPublish) {
        const shrSpec: RowActionItemSpec = {
          id: 'share',
          label: L('Share'),
          icon: 'square.and.arrow.up',
          destructive: false,
        };
        items.push(shrSpec);
      }
    }
    if (row.status === 'archived') {
      const unarchSpec: RowActionItemSpec = {
        id: 'archive',
        label: L('Unarchive'),
        icon: 'tray.and.arrow.up',
        destructive: false,
      };
      items.push(unarchSpec);
    } else {
      const archSpec: RowActionItemSpec = {
        id: 'archive',
        label: !row.isArchivable && row.childCount > 0 ? L('Tasks are still running') : row.childCount > 0 ? L('Archive…') : L('Archive'),
        icon: 'archivebox',
        destructive: false,
      };
      items.push(archSpec);
    }
    return items;
  }

  build() {
    Column()
      .width(0)
      .height(0)
      .hitTestBehavior(HitTestMode.None)
      .bindSheet(this.sheetOpen && this.actionMenuRow !== null, this.renderActionSheetContent(), {
        height: SheetSize.FIT_CONTENT,
        preferType: SheetType.BOTTOM,
        dragBar: true,
        showClose: false,
        backgroundColor: this.palette.bg,
        systemMaterial: hermeshImmersiveMaterial(this.palette.isDark, uiMaterial.ImmersiveStyle.THICK, false),
        onWillDismiss: (action: DismissSheetAction) => {
          this.sheetOpen = false;
          this.onClose();
          action.dismiss();
        },
      })
  }

  @Builder
  renderActionSheetContent() {
    if (this.actionMenuRow !== null) {
      Column({ space: 12 }) {
        // Rich Session & Git/PR Delivery Preview Header Card (matching iOS SessionGitPreviewCard)
        Column({ space: 10 }) {
          Row({ space: 10 }) {
            Column() {
              AgentLogoView({
                agentId: this.actionMenuRow.isHer ? 'her' : this.actionMenuRow.agent,
                sizeVp: 24,
                isDark: this.palette.isDark,
                running: this.isRowRunning(this.actionMenuRow),
              })
            }
            .padding({ top: 1 })

            Column({ space: 3 }) {
              Text(this.actionMenuRow.title)
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.ink)
                .maxLines(3)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('100%')

              Text(
                this.actionMenuRow.timeText.length > 0
                  ? `${this.actionMenuRow.subtitle} · ${this.actionMenuRow.timeText}`
                  : this.actionMenuRow.subtitle
              )
                .fontSize(12)
                .fontFeature('"tnum" 1')
                .fontColor(this.palette.inkSecondary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('100%')
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            Button({ type: ButtonType.Circle, stateEffect: true }) {
              HermeshSymbol({
                name: 'xmark',
                sizeVp: 13,
                color: this.palette.inkSecondary,
                strokeWidth: 2.1,
              })
            }
            .padding(0)
            .width(30)
            .height(30)
            .buttonStyle(ButtonStyleMode.NORMAL)
            .backgroundColor(this.palette.fill2)
            .accessibilityText(L('Close'))
            .onClick(() => {
              this.sheetOpen = false;
              this.onClose();
            })
          }
          .width('100%')
          .alignItems(VerticalAlign.Top)

            if (this.searchExcerpt.trim().length > 0) {
              Column({ space: 3 }) {
                if (this.searchExcerptLabel.trim().length > 0) {
                  Text(this.searchExcerptLabel)
                    .fontSize(11)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.palette.inkSecondary)
                }
                Text(this.searchExcerpt.trim())
                  .fontSize(12.5)
                  .lineHeight(17)
                  .fontColor(this.palette.ink)
                  .maxLines(3)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .width('100%')
              .padding({ left: 10, right: 10, top: 8, bottom: 8 })
              .backgroundColor(this.palette.surfaceElevated)
              .borderRadius(10)
              .border({ width: 0.5, color: this.palette.borderSubtle })
              .alignItems(HorizontalAlign.Start)
            }

            if (this.hasRowGitPreview(this.actionMenuRow)) {
              Column({ space: 7 }) {
                Row({ space: 6 }) {
                  SharedGitDeliveryGlyphView({
                    state: this.rowGitGlyphState(this.actionMenuRow),
                    sizeVp: 14,
                    color: this.rowGitTone(this.actionMenuRow),
                    isDark: this.palette.isDark,
                  })

                  Text(this.rowGitHeadline(this.actionMenuRow))
                    .fontSize(12.5)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.rowGitTone(this.actionMenuRow))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .layoutWeight(1)

                  if (this.actionMenuRow.gitPrUrl.length > 0) {
                    Button({ type: ButtonType.Normal, stateEffect: true }) {
                      HermeshSymbol({
                        name: 'arrow.up.right',
                        sizeVp: 12,
                        color: this.rowGitTone(this.actionMenuRow),
                        strokeWidth: 2.0,
                      })
                    }
                    .borderRadius(0)
                    .buttonStyle(ButtonStyleMode.TEXTUAL)
                    .backgroundColor(Color.Transparent)
                    .padding(0)
                    .width(24)
                    .height(22)
                    .onClick(() => {
                      this.openActionRowPrUrl();
                    })
                  }

                  if (this.actionMenuRow.insertions > 0 || this.actionMenuRow.deletions > 0) {
                    Row({ space: 4 }) {
                      Text(`+${this.actionMenuRow.insertions}`)
                        .fontSize(11.5)
                        .fontWeight(FontWeight.Medium)
                        .fontFeature('"tnum" 1')
                        .fontColor(this.palette.gitAdd)
                      Text(`−${this.actionMenuRow.deletions}`)
                        .fontSize(11.5)
                        .fontWeight(FontWeight.Medium)
                        .fontFeature('"tnum" 1')
                        .fontColor(this.palette.gitDel)

                      if (this.actionMenuRow.diffBlocks.length > 0) {
                        Row({ space: 1.5 }) {
                          ForEach(
                            this.actionMenuRow.diffBlocks,
                            (blk: string, bIdx: number) => {
                              Row()
                                .width(6)
                                .height(6)
                                .borderRadius(1.5)
                                .backgroundColor(this.diffBlockColor(blk))
                            },
                            (blk: string, bIdx: number) => `db-${bIdx}-${blk}`
                          )
                        }
                        .padding({ left: 1 })
                      }
                    }
                  }
                }
                .width('100%')

                if (this.actionMenuRow.branch.length > 0) {
                  Row({ space: 6 }) {
                    HermeshSymbol({
                      name: 'git.branch',
                      sizeVp: 12.5,
                      color: this.palette.inkTertiary,
                      strokeWidth: 1.8,
                    })

                    Text(
                      this.actionMenuRow.gitTargetRef.length > 0 &&
                        this.actionMenuRow.gitTargetRef !== this.actionMenuRow.branch
                        ? `${this.actionMenuRow.branch} → ${this.actionMenuRow.gitTargetRef}`
                        : this.actionMenuRow.branch
                    )
                      .fontFamily('monospace')
                      .fontSize(11.5)
                      .fontColor(this.palette.ink)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .backgroundColor(this.palette.fill2)
                      .borderRadius(5)
                      .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                      .constraintSize({ maxWidth: '78%' })

                    Blank()

                    Button({ type: ButtonType.Normal, stateEffect: true }) {
                      HermeshSymbol({
                        name: 'doc.on.doc',
                        sizeVp: 12.5,
                        color: this.palette.inkSecondary,
                        strokeWidth: 1.8,
                      })
                    }
                    .padding(0)
                    .width(26)
                    .height(24)
                    .borderRadius(7)
                    .buttonStyle(ButtonStyleMode.NORMAL)
                    .backgroundColor(this.palette.fill)
                    .accessibilityText(L('Copy'))
                    .onClick(() => {
                      this.copyActionRowBranch();
                    })
                  }
                  .width('100%')
                }

                if (this.actionMenuRow.headCommit.length > 0) {
                  Row({ space: 6 }) {
                    HermeshSymbol({
                      name: 'checkmark.circle',
                      sizeVp: 12,
                      color: this.palette.inkSecondary,
                    })
                    Text(
                      this.actionMenuRow.headSubject.length > 0
                        ? this.actionMenuRow.headSubject
                        : this.actionMenuRow.headCommit.slice(0, 8)
                    )
                      .fontSize(11.5)
                      .fontColor(this.palette.inkSecondary)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .layoutWeight(1)
                    Text(this.actionMenuRow.headCommit.slice(0, 8))
                      .fontFamily('monospace')
                      .fontSize(11)
                      .fontColor(this.palette.inkTertiary)
                  }
                  .width('100%')
                }

                if (
                  this.actionMenuRow.pullRequests.length > 1 ||
                  (this.actionMenuRow.pullRequests.length === 1 &&
                    (this.actionMenuRow.filesChanged > 0 || this.actionMenuRow.gitState === 'unpushed'))
                ) {
                  Column({ space: 4 }) {
                    ForEach(
                      this.actionMenuRow.pullRequests,
                      (pr: SessionPullRequestDto) => {
                        Row({ space: 6 }) {
                          SharedGitDeliveryGlyphView({
                            state: pr.state === 'merged' ? 'merged' : 'pr_open',
                            sizeVp: 12.5,
                            color: pr.state === 'merged'
                              ? gitMergedTone(this.palette)
                              : pr.state === 'draft' || pr.state === 'closed'
                                ? this.palette.inkSecondary
                                : gitPushedTone(this.palette),
                            isDark: this.palette.isDark,
                          })
                          Text(`PR #${pr.number}${pr.state.length > 0 ? ` · ${pr.state}` : ''}`)
                            .fontSize(12)
                            .fontWeight(FontWeight.Medium)
                            .fontColor(this.palette.ink)
                            .layoutWeight(1)
                          if (/^https?:\/\//i.test(pr.url)) {
                            HermeshSymbol({
                              name: 'arrow.up.right',
                              sizeVp: 11,
                              color: this.palette.inkSecondary,
                              strokeWidth: 2.0,
                            })
                          }
                        }
                        .width('100%')
                        .padding({ top: 3, bottom: 3 })
                        .onClick(() => {
                          if (/^https?:\/\//i.test(pr.url)) {
                            AppStore.instance.openExternalUrl(pr.url);
                          }
                        })
                      },
                      (pr: SessionPullRequestDto) => `act-pr-${pr.number}-${pr.state}`
                    )
                  }
                  .width('100%')
                }

                if (this.actionMenuRow.gitMembers.length > 0) {
                  Divider().color(this.palette.borderSubtle).strokeWidth(0.5)
                  Column({ space: 4 }) {
                    ForEach(
                      this.actionMenuRow.gitMembers,
                      (gm: SessionGitMemberDto) => {
                        Row({ space: 6 }) {
                          Text(gm.projectId)
                            .fontSize(11.5)
                            .fontWeight(FontWeight.Medium)
                            .fontColor(this.palette.ink)
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                            .layoutWeight(1)
                          Text(this.memberStateLabel(gm))
                            .fontSize(11)
                            .fontColor(this.memberStateColor(gm))
                          if (gm.pullRequests.length > 0 && /^https?:\/\//i.test(gm.pullRequests[0].url)) {
                            HermeshSymbol({
                              name: 'arrow.up.right',
                              sizeVp: 10.5,
                              color: this.memberStateColor(gm),
                              strokeWidth: 2.0,
                            })
                          }
                        }
                        .width('100%')
                        .padding({ top: 2, bottom: 2 })
                        .onClick(() => {
                          if (gm.pullRequests.length > 0 && /^https?:\/\//i.test(gm.pullRequests[0].url)) {
                            AppStore.instance.openExternalUrl(gm.pullRequests[0].url);
                          }
                        })
                      },
                      (gm: SessionGitMemberDto) => `act-gm-${gm.projectId}-${gm.state}-${gm.dirtyFiles}-${gm.commitsAhead}`
                    )
                  }
                  .width('100%')
                }
              }
              .width('100%')
              .padding({ left: 10, right: 10, top: 9, bottom: 9 })
              .borderRadius(11)
              .backgroundColor(this.rowGitBoxBg(this.actionMenuRow))
              .border({ width: 0.5, color: this.rowGitBoxBorder(this.actionMenuRow) })
            }
          }
          .width('100%')
          .padding(14)
          .backgroundColor(this.palette.surface)
          .borderRadius(16)
          .border({ width: 0.5, color: this.palette.borderSubtle })

          // Grouped primary actions card
          Column({ space: 0 }) {
            ForEach(
              this.rowPrimaryActionSpecs(this.actionMenuRow, this.resolveContinueOnMenu(this.actionMenuRow)),
              (spec: RowActionItemSpec, idx: number) => {
                if (idx > 0) {
                  Divider()
                    .strokeWidth(0.5)
                    .color(this.palette.separator)
                    .margin({ left: 42 })
                }
                Button({ type: ButtonType.Normal, stateEffect: true }) {
                  Row({ space: 12 }) {
                    HermeshSymbol({
                      name: spec.icon,
                      sizeVp: 17,
                      color: spec.disabled ? this.palette.disabledInk : this.palette.ink,
                      strokeWidth: 1.85,
                    })
                    Column({ space: 2 }) {
                      Text(spec.label)
                        .fontSize(15)
                        .fontColor(spec.disabled ? this.palette.disabledInk : this.palette.ink)
                      if (spec.subtitle !== undefined && spec.subtitle.length > 0) {
                        Text(spec.subtitle)
                          .fontSize(12)
                          .fontColor(this.palette.inkTertiary)
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                      }
                    }
                    .layoutWeight(1)
                    .alignItems(HorizontalAlign.Start)
                    if (spec.id === 'migrate_expand') {
                      HermeshSymbol({
                        name: this.continueOnExpanded ? 'chevron.down' : 'chevron.right',
                        sizeVp: 12,
                        color: this.palette.inkTertiary,
                      })
                    }
                  }
                  .width('100%')
                }
                .width('100%')
                .borderRadius(0)
                .buttonStyle(ButtonStyleMode.TEXTUAL)
                .backgroundColor(Color.Transparent)
                .padding({
                  left: spec.id.startsWith('migrate:') && this.continueOnExpanded ? 32 : 14,
                  right: 14,
                  top: 12,
                  bottom: 12,
                })
                .enabled(
                  !spec.disabled &&
                    (spec.id !== 'archive' || this.actionMenuRow?.status === 'archived' || this.actionMenuRow?.isArchivable === true)
                )
                .onClick(() => {
                  if (spec.id === 'migrate_expand') {
                    this.continueOnExpanded = !this.continueOnExpanded;
                    return;
                  }
                  if (!spec.disabled) {
                    this.onAction(spec.id);
                  }
                })
              },
              (spec: RowActionItemSpec, idx: number) => `act-${idx}-${spec.id}-${spec.label}`
            )
          }
          .width('100%')
          .backgroundColor(this.palette.surface)
          .borderRadius(16)
          .border({ width: 0.5, color: this.palette.borderSubtle })
          .clip(true)

          // Destructive Delete card
          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Row({ space: 12 }) {
              HermeshSymbol({
                name: 'trash',
                sizeVp: 17,
                color: this.palette.danger,
                strokeWidth: 1.85,
              })
              Text(L('Delete…'))
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.danger)
                .layoutWeight(1)
            }
            .width('100%')
          }
          .width('100%')
          .padding({ left: 14, right: 14, top: 12, bottom: 12 })
          .buttonStyle(ButtonStyleMode.NORMAL)
          .backgroundColor(this.palette.surface)
          .borderRadius(16)
          .border({ width: 0.5, color: this.palette.borderSubtle })
          .onClick(() => {
            this.onAction('delete');
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 24 })
      .backgroundColor(this.palette.bg)
    }
  }

}

@Component
export struct ArchiveConfirmModal {
  @Prop title: string = '';
  @Prop childCount: number = 0;
  @Prop @Watch('onCheckChanged') check: ArchiveCheckResultDto | null = null;
  @Prop palette: HermeshPalette = LIGHT_PALETTE;
  @State alsoDeleteFiles: boolean = false;
  @State showAllLocalFiles: boolean = false;
  @State localFilesSheetOpen: boolean = false;
  onConfirm: (files: string[]) => void = () => {};
  onClose: () => void = () => {};

  aboutToAppear(): void {
    this.alsoDeleteFiles = false;
    this.showAllLocalFiles = false;
    this.localFilesSheetOpen = this.shouldShowLocalFilesSheet();
  }

  private onCheckChanged(): void {
    this.alsoDeleteFiles = false;
    this.showAllLocalFiles = false;
    this.localFilesSheetOpen = this.shouldShowLocalFilesSheet();
  }

  private shouldShowLocalFilesSheet(): boolean {
    return (
      this.check !== null &&
      Math.max(this.childCount, this.check.childCount) === 0 &&
      this.check.localFiles.length > 0
    );
  }

  private visibleLocalFiles(): string[] {
    const files = this.check?.localFiles ?? [];
    return this.showAllLocalFiles ? files : files.slice(0, 3);
  }

  private archiveChildDialogTitle(title: string, count: number): string {
    if (count === 1) {
      return L('Archive “%@” and %lld task?', title, 1);
    }
    return L('Archive “%@” and %lld tasks?', title, count);
  }

  private archiveChildDialogBody(count: number, uncommittedCount: number): string {
    const parts: Array<string> = [];
    if (count === 1) {
      parts.push(
        L(
          'The %lld task it sent will be archived too, releasing its worktree while keeping changes on its branch. You can unarchive them later.',
          1
        )
      );
    } else {
      parts.push(
        L(
          'The %lld tasks it sent will be archived too, releasing their worktrees while keeping changes on their branches. You can unarchive them later.',
          count
        )
      );
    }
    if (uncommittedCount > 0) {
      parts.push(L('%lld of these tasks have uncommitted changes, which will be saved.', uncommittedCount));
    }
    const lang = currentLanguage();
    const sep = lang.startsWith('zh') || lang.startsWith('ja') ? '' : ' ';
    return parts.join(sep);
  }

  build() {
    Column() {
      if (this.check !== null) {
        if (Math.max(this.childCount, this.check.childCount) > 0) {
          NativeConfirmDialogHost({
            title: this.archiveChildDialogTitle(
              this.title,
              Math.max(this.childCount, this.check.childCount)
            ),
            message: this.archiveChildDialogBody(
              Math.max(this.childCount, this.check.childCount),
              this.check.uncommittedTaskCount
            ),
            confirmLabel: L('Archive All'),
            cancelLabel: L('Cancel'),
            palette: this.palette,
            onConfirm: () => {
              this.onConfirm([]);
            },
            onCancel: () => {
              this.onClose();
            },
          })
        } else if (this.check.localFiles.length === 0) {
          NativeConfirmDialogHost({
            title: L('Archive “%@”?', this.title),
            message: L(
              '%lld files are not committed. Archiving saves these changes; unarchive to restore them.',
              this.check.uncommittedFiles
            ),
            confirmLabel: L('Archive'),
            cancelLabel: L('Cancel'),
            palette: this.palette,
            onConfirm: () => {
              this.onConfirm([]);
            },
            onCancel: () => {
              this.onClose();
            },
          })
        }
      }
    }
    .width(0)
    .height(0)
    .hitTestBehavior(HitTestMode.None)
    .bindSheet(this.localFilesSheetOpen && this.shouldShowLocalFilesSheet(), this.renderLocalFilesArchiveSheet(), {
      height: SheetSize.FIT_CONTENT,
      preferType: SheetType.CENTER,
      dragBar: true,
      showClose: false,
      backgroundColor: this.palette.bg,
      systemMaterial: hermeshImmersiveMaterial(this.palette.isDark, uiMaterial.ImmersiveStyle.THICK, false),
      onWillDismiss: (action: DismissSheetAction) => {
        this.localFilesSheetOpen = false;
        this.onClose();
        action.dismiss();
      },
    })
  }

  @Builder
  renderLocalFilesArchiveSheet() {
    if (this.check !== null) {
      Column({ space: 14 }) {
        Row() {
          Text(L('Archive “%@”?', this.title))
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette.ink)
            .layoutWeight(1)

          Button({ type: ButtonType.Circle, stateEffect: true }) {
            HermeshSymbol({
              name: 'xmark',
              sizeVp: 13,
              color: this.palette.inkSecondary,
              strokeWidth: 2.1,
            })
          }
          .padding(0)
          .width(30)
          .height(30)
          .buttonStyle(ButtonStyleMode.NORMAL)
          .backgroundColor(this.palette.fill2)
          .accessibilityText(L('Close'))
          .onClick(() => {
            this.localFilesSheetOpen = false;
            this.onClose();
          })
        }
        .width('100%')

        if (this.check.uncommittedFiles > 0) {
          Text(
            L(
              '%lld files are not committed. Archiving saves these changes; unarchive to restore them.',
              this.check.uncommittedFiles
            )
          )
            .fontSize(13)
            .fontColor(this.palette.inkSecondary)
            .width('100%')
        }

        Column({ space: 0 }) {
          Column({ space: 6 }) {
            Text(L('%lld items may not be temporary', this.check.localFiles.length))
              .fontSize(13.5)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette.ink)
              .width('100%')

            if (this.visibleLocalFiles().length > 6) {
              Scroll() {
                Column({ space: 4 }) {
                  ForEach(
                    this.visibleLocalFiles(),
                    (filePath: string, fIdx: number) => {
                      Text(filePath)
                        .fontFamily('monospace')
                        .fontSize(11.5)
                        .fontColor(this.palette.inkSecondary)
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .width('100%')
                    },
                    (filePath: string, fIdx: number) => `lf-scr-${fIdx}-${filePath}`
                  )
                }
                .width('100%')
              }
              .width('100%')
              .constraintSize({ maxHeight: 150 })
              .align(Alignment.Top)
            } else {
              Column({ space: 4 }) {
                ForEach(
                  this.visibleLocalFiles(),
                  (filePath: string, fIdx: number) => {
                    Text(filePath)
                      .fontFamily('monospace')
                      .fontSize(11.5)
                      .fontColor(this.palette.inkSecondary)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .width('100%')
                  },
                  (filePath: string, fIdx: number) => `lf-${fIdx}-${filePath}`
                )
              }
              .width('100%')
            }

            if (!this.showAllLocalFiles && this.check.localFiles.length > 3) {
              Button(L('%lld more items', this.check.localFiles.length - 3), {
                type: ButtonType.Normal,
                stateEffect: true,
              })
                .fontSize(12.5)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.brandAccent)
                .buttonStyle(ButtonStyleMode.TEXTUAL)
                .backgroundColor(Color.Transparent)
                .padding({ left: 0, right: 8, top: 2, bottom: 2 })
                .onClick(() => {
                  this.showAllLocalFiles = true;
                })
            }
          }
          .width('100%')
          .padding({ left: 14, right: 14, top: 12, bottom: 12 })
          .alignItems(HorizontalAlign.Start)

          Divider()
            .strokeWidth(0.5)
            .color(this.palette.separator)

          Row({ space: 10 }) {
            Column({ space: 2 }) {
              Text(L('Also delete these files'))
                .fontSize(13.5)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette.ink)
              Text(L('This can’t be undone'))
                .fontSize(11.5)
                .fontColor(this.palette.inkSecondary)
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Toggle({ type: ToggleType.Switch, isOn: this.alsoDeleteFiles })
              .selectedColor(this.palette.danger)
              .onChange((isOn: boolean) => {
                this.alsoDeleteFiles = isOn;
              })
          }
          .width('100%')
          .padding({ left: 14, right: 14, top: 10, bottom: 10 })
        }
        .width('100%')
        .backgroundColor(this.palette.surface)
        .borderRadius(16)
        .border({ width: 0.5, color: this.palette.borderSubtle })

        Button(this.alsoDeleteFiles ? L('Archive and Delete') : L('Archive'))
          .width('100%')
          .height(44)
          .fontSize(14.5)
          .fontWeight(FontWeight.Bold)
          .buttonStyle(ButtonStyleMode.NORMAL)
          .backgroundColor(this.alsoDeleteFiles ? this.palette.danger : this.palette.brandAccent)
          .fontColor($r('app.color.fixed_light_content'))
          .borderRadius(22)
          .onClick(() => {
            this.localFilesSheetOpen = false;
            this.onConfirm(this.alsoDeleteFiles ? this.check!.localFiles : []);
          })

        Button(L('Cancel'))
          .width('100%')
          .height(42)
          .fontSize(14)
          .buttonStyle(ButtonStyleMode.NORMAL)
          .backgroundColor(this.palette.surfaceElevated)
          .fontColor(this.palette.inkSecondary)
          .borderRadius(21)
          .onClick(() => {
            this.localFilesSheetOpen = false;
            this.onClose();
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 24 })
      .backgroundColor(this.palette.bg)
    }
  }

}
