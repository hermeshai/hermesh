import { AgentLogoView, HermeshPalette, LIGHT_PALETTE } from '../design/Theme';
import { AgentQuotaDto, L } from '../gen/hermesh_sdk';
import { AppStore, createSheetEntry } from '../model/AppModel';

const STRIP_RING = 40;
export const QUOTA_ITEM_WIDTH = 48;
const LABEL_HEIGHT = 16;
const LABEL_GAP = 2;
export const CARD_QUOTA_HEIGHT = QUOTA_ITEM_WIDTH + LABEL_GAP + LABEL_HEIGHT;
export const QUOTA_LIST_INSET = 16 + QUOTA_ITEM_WIDTH + 8;
const ITEM_HEIGHT = STRIP_RING + LABEL_GAP + LABEL_HEIGHT;
const MAX_ITEMS = 3;
const GAP = 8;
const MORE_HEIGHT = 44;

@Component
export struct AgentQuotaStrip {
  @Prop palette: HermeshPalette = LIGHT_PALETTE;
  @Prop heldLeft: boolean = false;
  @Prop aboveButton: boolean = false;
  @Link hasItems: boolean;
  @State private items: AgentQuotaDto[] = [];
  private unsubscribe: (() => void) | null = null;

  aboutToAppear(): void {
    this.unsubscribe = AppStore.instance.agentLimits.subscribe((items: AgentQuotaDto[]) => {
      this.items = items;
      this.hasItems = items.length > 0;
    });
  }

  aboutToDisappear(): void {
    if (this.unsubscribe !== null) this.unsubscribe();
  }

  build() {
    AgentQuotaColumn({ palette: this.palette, heldLeft: this.heldLeft, aboveButton: this.aboveButton, items: this.items })
  }
}

@Component
export struct AgentQuotaIcon {
  @Prop palette: HermeshPalette = LIGHT_PALETTE;
  @Prop item: AgentQuotaDto = { agent: '', title: '', left: null, low: false };
  @Prop card: boolean = false;

  private color(item: AgentQuotaDto): string {
    if (item.left === null) return this.palette.inkSecondary;
    if (item.left === 0) return this.palette.danger;
    return item.low ? this.palette.indicatorOrange : this.palette.brandAccent;
  }

  private description(item: AgentQuotaDto): string {
    if (item.left === null) return L('%@ quota unknown', item.title);
    return item.low ? L('%@ low quota, %@ remaining', item.title, item.left + '%') :
      L('%@ quota, %@ remaining', item.title, item.left + '%');
  }

  build() {
    Button({ type: ButtonType.Normal, stateEffect: true }) {
      Column({ space: LABEL_GAP }) {
        Stack({ alignContent: Alignment.Center }) {
          Progress({ value: this.item.left ?? 0, total: 100, type: ProgressType.Ring })
            .width(this.card ? QUOTA_ITEM_WIDTH : STRIP_RING)
            .height(this.card ? QUOTA_ITEM_WIDTH : STRIP_RING)
            .style({ strokeWidth: 3, enableSmoothEffect: false })
            .color(this.color(this.item))
            .backgroundColor(this.item.left === null ? this.palette.inkTertiary : this.palette.border)
          AgentLogoView({ agentId: this.item.agent, sizeVp: this.card ? 32 : 20, isDark: this.palette.isDark })
        }
        Text(this.item.left === null ? '—' : this.item.left + '%')
          .fontSize(this.card ? 12 : 13)
          .fontWeight(FontWeight.Medium)
          .fontFeature('"tnum" 1')
          .fontColor(this.color(this.item))
          .maxLines(1)
          .minFontSize(10)
          .maxFontSize(this.card ? 12 : 13)
          .width(QUOTA_ITEM_WIDTH)
          .height(LABEL_HEIGHT)
          .textAlign(TextAlign.Center)
      }
      .width(QUOTA_ITEM_WIDTH)
      .height(this.card ? CARD_QUOTA_HEIGHT : ITEM_HEIGHT)
      .alignItems(HorizontalAlign.Center)
    }
    .id(this.card ? 'her-delegated-agent-quota' : 'agent-quota-' + this.item.agent)
    .width(QUOTA_ITEM_WIDTH)
    .height(this.card ? CARD_QUOTA_HEIGHT : ITEM_HEIGHT)
    .padding(0)
    .borderRadius(12)
    .buttonStyle(ButtonStyleMode.TEXTUAL)
    .backgroundColor(Color.Transparent)
    .accessibilityGroup(true)
    .accessibilityText(this.description(this.item))
    .hitTestBehavior(HitTestMode.Block)
    .onClick(() => AppStore.instance.openSheet(createSheetEntry('UsageLimits')))
  }
}

@Component
export struct AgentQuotaColumn {
  @Prop palette: HermeshPalette = LIGHT_PALETTE;
  @Prop heldLeft: boolean = false;
  @Prop aboveButton: boolean = false;
  @Prop items: AgentQuotaDto[] = [];
  @State private heightVp: number = 0;

  private bottomInset(): number {
    return this.aboveButton ? 12 + 44 + GAP : 12;
  }

  private count(): number {
    const available = this.heightVp - this.bottomInset();
    const step = ITEM_HEIGHT + GAP;
    if (this.items.length <= MAX_ITEMS && this.items.length * step - GAP <= available) {
      return this.items.length;
    }
    return Math.max(0, Math.min(MAX_ITEMS, Math.floor((available - MORE_HEIGHT) / step)));
  }

  build() {
    Column({ space: GAP }) {
      ForEach(this.items.slice(0, this.count()), (item: AgentQuotaDto) => {
        AgentQuotaIcon({ palette: this.palette, item: item })
      }, (item: AgentQuotaDto) => JSON.stringify(item))
      if (this.count() < this.items.length) {
        Button({ type: ButtonType.Normal, stateEffect: true }) {
          Text('+' + (this.items.length - this.count()))
            .width(QUOTA_ITEM_WIDTH)
            .textAlign(TextAlign.Center)
            .fontSize(13)
            .fontColor(this.palette.inkSecondary)
        }
        .id('agent-quota-more')
        .width(QUOTA_ITEM_WIDTH)
        .height(MORE_HEIGHT)
        .padding(0)
        .borderRadius(12)
        .buttonStyle(ButtonStyleMode.TEXTUAL)
        .backgroundColor(Color.Transparent)
        .accessibilityText(L('View quotas for %@ more agents', this.items.length - this.count()))
        .onClick(() => AppStore.instance.openSheet(createSheetEntry('UsageLimits')))
      }
    }
    .id('agent-quota-strip')
    .width('100%')
    .height('100%')
    .padding({ left: 16, right: 16, bottom: this.bottomInset() })
    .alignItems(this.heldLeft ? HorizontalAlign.Start : HorizontalAlign.End)
    .justifyContent(FlexAlign.End)
    .hitTestBehavior(HitTestMode.Transparent)
    .onAreaChange((_oldArea: Area, area: Area) => {
      this.heightVp = Number(area.height);
    })
  }
}
