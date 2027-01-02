import { HermeshSymbol } from '../design/Theme';
import { L } from '../gen/hermesh_sdk';

@Component
export struct CollapsibleBubbleText {
  @Prop expanded: boolean = false;
  @Prop showAll: boolean = false;
  @Prop fadeColor: string;
  @Prop foreground: string;
  @Prop accent: string;
  @Prop spacing: number = 21;
  menu?: EditMenuOptions;
  onToggle: () => void = () => {};
  @BuilderParam spans: () => void;
  @State private overflow: boolean = false;
  private controller: TextController = new TextController();

  // Probe one extra rendered line. Once clamped, six visible lines alone cannot
  // distinguish a perfect fit from overflow, so re-probe when the width changes.
  private updateOverflow(oldSize: SizeOptions, size: SizeOptions): void {
    if (this.showAll) return;
    const lines = this.controller.getLayoutManager().getLineCount();
    if (!this.expanded && this.overflow && lines === 6 && (oldSize.width === size.width || oldSize.height !== size.height)) return;
    this.overflow = lines > 6;
  }

  build() {
    Column({ space: 5 }) {
      Stack({ alignContent: Alignment.Bottom }) {
        Text(undefined, { controller: this.controller }) {
          this.spans()
        }
        .fontSize(15)
        .lineHeight(this.spacing)
        .fontColor(this.foreground)
        .wordBreak(WordBreak.BREAK_WORD)
        .maxLines(this.expanded ? 0x7fffffff : (this.showAll || this.overflow ? 6 : 7))
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .copyOption(CopyOptions.LocalDevice)
        .editMenuOptions(this.menu!)
        .onSizeChange((oldSize: SizeOptions, size: SizeOptions) => this.updateOverflow(oldSize, size))

        if (!this.expanded && (this.showAll || this.overflow)) {
          Row().height(32).width('100%')
            .linearGradient({ angle: 180, colors: [['transparent', 0], [this.fadeColor, 1]] })
            .hitTestBehavior(HitTestMode.None)
        }
      }
      if (this.showAll || this.overflow) {
        Row({ space: 4 }) {
          Text(this.showAll ? L('Show All') : this.expanded ? L('Collapse') : L('Expand'))
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.accent)
          HermeshSymbol({
            name: this.expanded ? 'chevron.up' : 'chevron.down',
            sizeVp: 11,
            color: this.accent,
            strokeWidth: 2.0,
          })
        }
        .constraintSize({ minHeight: 32, minWidth: 64 })
        .hitTestBehavior(HitTestMode.Block)
        .onClick(() => this.onToggle())
      }
    }
    .alignItems(HorizontalAlign.Start)
  }
}
