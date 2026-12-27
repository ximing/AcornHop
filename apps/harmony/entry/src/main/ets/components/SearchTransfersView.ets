import { TimeFilter, TransferSession } from '../model/Types';
import { filterTransfers } from '../model/Formatters';
import { ThemePalette } from '../theme/ThemeTokens';
import { TransferCard } from './TransferCard';

interface TimeFilterOption {
  label: string;
  value: TimeFilter;
}

const TIME_OPTIONS: TimeFilterOption[] = [
  { label: '全部', value: 'all' },
  { label: '今天', value: 'today' },
  { label: '本周', value: 'week' },
  { label: '本月', value: 'month' },
];

@Component
export struct SearchTransfersView {
  @Prop palette: ThemePalette;
  @Prop transfers: TransferSession[] = [];
  @Prop selectedTransferId: string = '';
  @Prop showBackButton: boolean = false;
  @Link searchQuery: string;

  onBack: () => void = () => {};
  onSelectTransfer: (transfer: TransferSession) => void = () => {};
  onDownloadTransfer: (transfer: TransferSession) => void = () => {};

  @State timeFilter: TimeFilter = 'all';

  private getResults(): TransferSession[] {
    return filterTransfers(this.transfers, 'all', this.searchQuery, this.timeFilter);
  }

  build() {
    Column() {
      // Search header
      Row({ space: 8 }) {
        if (this.showBackButton) {
          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Image($r('app.media.ic_back'))
              .width(22)
              .height(22)
              .fillColor(this.palette.textPrimary)
          }
          .width(38)
          .height(38)
          .borderRadius(8)
          .backgroundColor(Color.Transparent)
          .onClick(() => {
            this.onBack();
          })
        }

        TextInput({ text: this.searchQuery, placeholder: '搜索文件名或文本内容...' })
          .layoutWeight(1)
          .height(40)
          .fontSize(14)
          .fontColor(this.palette.textPrimary)
          .placeholderColor(this.palette.textMuted)
          .backgroundColor(this.palette.bgElevated)
          .borderRadius(10)
          .padding({ left: 14, right: 14 })
          .onChange((val: string) => {
            this.searchQuery = val;
          })

        if (this.searchQuery.length > 0) {
          Button({ type: ButtonType.Normal, stateEffect: true }) {
            Image($r('app.media.ic_close'))
              .width(18)
              .height(18)
              .fillColor(this.palette.textSecondary)
          }
          .width(34)
          .height(34)
          .borderRadius(8)
          .backgroundColor(Color.Transparent)
          .onClick(() => {
            this.searchQuery = '';
          })
        }
      }
      .width('100%')
      .height(54)
      .padding({ left: 12, right: 12 })
      .backgroundColor(this.palette.bgSurface)
      .border({ width: { bottom: 1 }, color: this.palette.borderSubtle })

      // Time filter pills
      Row({ space: 8 }) {
        ForEach(
          TIME_OPTIONS,
          (opt: TimeFilterOption) => {
            Button({ type: ButtonType.Capsule, stateEffect: true }) {
              Text(opt.label)
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(
                  this.timeFilter === opt.value ? this.palette.onAccent : this.palette.textPrimary
                )
            }
            .height(34)
            .padding({ left: 16, right: 16 })
            .backgroundColor(
              this.timeFilter === opt.value ? this.palette.accent : this.palette.bgSurface
            )
            .onClick(() => {
              this.timeFilter = opt.value;
            })
          },
          (opt: TimeFilterOption) => opt.value
        )
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 10 })

      if (this.getResults().length === 0) {
        Column({ space: 12 }) {
          Image($r('app.media.ic_search'))
            .width(42)
            .height(42)
            .fillColor(this.palette.textMuted)
          Text('没有匹配的传输记录')
            .fontSize(14)
            .fontColor(this.palette.textSecondary)
        }
        .layoutWeight(1)
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      } else {
        List({ space: 8 }) {
          ForEach(
            this.getResults(),
            (item: TransferSession) => {
              ListItem() {
                TransferCard({
                  transfer: item,
                  palette: this.palette,
                  selected: this.selectedTransferId === item.id,
                  onSelect: (t: TransferSession) => {
                    this.onSelectTransfer(t);
                  },
                  onDownload: (t: TransferSession) => {
                    this.onDownloadTransfer(t);
                  },
                })
              }
            },
            (item: TransferSession) => `${item.id}_${item.createdAt}`
          )
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 16, right: 16, top: 4, bottom: 16 })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.palette.bgPrimary)
  }
}
