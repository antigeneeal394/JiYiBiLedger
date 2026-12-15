import { AppConstants } from '../common/constants/AppConstants';
import { LedgerRepository } from '../data/LedgerRepository';
import { RdbHelper } from '../data/RdbHelper';
import { CategoryItem } from '../model/CategoryModel';
import { TransactionType } from '../model/TransactionModel';

/**
 * 收支分类管理半模态组件：支持查看预置分类、添加与删除自定义分类
 */
@Component
export struct CategoryManageSheet {
  onDismiss: () => void = () => {};

  @State activeType: TransactionType = TransactionType.EXPENSE;
  @State categories: CategoryItem[] = [];
  @State newName: string = '';
  @State selectedIcon: string = '⭐';
  @State selectedColor: string = '#0F9D7A';

  private repo: LedgerRepository = LedgerRepository.getInstance();

  aboutToAppear(): void {
    this.loadCategories();
  }

  private async loadCategories(): Promise<void> {
    if (!RdbHelper.getInstance().isReady()) {
      return;
    }
    this.categories = await this.repo.getCategoriesByType(this.activeType);
  }

  private switchTab(type: TransactionType): void {
    this.activeType = type;
    this.loadCategories();
  }

  private async addCustomCategory(): Promise<void> {
    const trimmed: string = this.newName.trim();
    if (trimmed.length === 0) {
      this.getUIContext().getPromptAction().showToast({ message: '请输入分类名称', duration: 1600 });
      return;
    }
    for (let i: number = 0; i < this.categories.length; i++) {
      if (this.categories[i].name === trimmed) {
        this.getUIContext().getPromptAction().showToast({ message: `已存在同名分类「${trimmed}」`, duration: 1600 });
        return;
      }
    }
    const cat: CategoryItem = new CategoryItem();
    cat.name = trimmed;
    cat.transactionType = this.activeType;
    cat.icon = this.selectedIcon;
    cat.color = this.selectedColor;
    cat.isPreset = false;
    cat.sortOrder = this.categories.length + 1;

    await this.repo.saveCategory(cat);
    this.newName = '';
    await this.loadCategories();
    this.getUIContext().getPromptAction().showToast({ message: `已新增分类「${trimmed}」`, duration: 1500 });
  }

  private async deleteCategory(cat: CategoryItem): Promise<void> {
    if (cat.isPreset) {
      this.getUIContext().getPromptAction().showToast({ message: '系统预置分类不可删除', duration: 1600 });
      return;
    }
    const ok: boolean = await this.repo.deleteCustomCategory(cat.id);
    if (ok) {
      await this.loadCategories();
      this.getUIContext().getPromptAction().showToast({ message: `已删除分类「${cat.name}」`, duration: 1500 });
    }
  }

  build() {
    Column() {
      Row() {
        Text('分类管理')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
        Text('完成')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.brand_primary'))
          .onClick(() => this.onDismiss())
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)
      .padding({ left: 20, right: 20, top: 16, bottom: 12 })

      // 支出 / 收入切换
      Row({ space: 8 }) {
        Text('支出分类')
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
          .padding({ top: 8, bottom: 8 })
          .borderRadius(10)
          .fontSize(14)
          .fontWeight(this.activeType === TransactionType.EXPENSE ? FontWeight.Bold : FontWeight.Normal)
          .fontColor(this.activeType === TransactionType.EXPENSE ? Color.White : $r('app.color.text_secondary'))
          .backgroundColor(
            this.activeType === TransactionType.EXPENSE ? $r('app.color.expense_color') : $r('app.color.bg_input')
          )
          .onClick(() => this.switchTab(TransactionType.EXPENSE))

        Text('收入分类')
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
          .padding({ top: 8, bottom: 8 })
          .borderRadius(10)
          .fontSize(14)
          .fontWeight(this.activeType === TransactionType.INCOME ? FontWeight.Bold : FontWeight.Normal)
          .fontColor(this.activeType === TransactionType.INCOME ? Color.White : $r('app.color.text_secondary'))
          .backgroundColor(
            this.activeType === TransactionType.INCOME ? $r('app.color.income_color') : $r('app.color.bg_input')
          )
          .onClick(() => this.switchTab(TransactionType.INCOME))
      }
      .width('100%')
      .padding({ left: 20, right: 20, bottom: 12 })

      Scroll() {
        Column({ space: 14 }) {
          // 新增自定义分类区域
          Column({ space: 10 }) {
            Text('添加自定义分类')
              .fontSize(14)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.text_primary'))
              .width('100%')

            Row({ space: 8 }) {
              TextInput({ placeholder: '输入新分类名称（如：健身、育儿）', text: this.newName })
                .layoutWeight(1)
                .height(40)
                .borderRadius(10)
                .backgroundColor($r('app.color.bg_input'))
                .fontColor($r('app.color.text_primary'))
                .padding({ left: 12, right: 12 })
                .maxLength(8)
                .onChange((val: string) => {
                  this.newName = val;
                })

              Button('添加')
                .height(40)
                .padding({ left: 16, right: 16 })
                .borderRadius(10)
                .fontSize(14)
                .fontColor(Color.White)
                .backgroundColor($r('app.color.brand_primary'))
                .onClick(() => this.addCustomCategory())
            }
            .width('100%')

            // 图标选择行
            Scroll() {
              Row({ space: 8 }) {
                ForEach(AppConstants.CATEGORY_ICONS, (icon: string) => {
                  Stack({ alignContent: Alignment.Center }) {
                    Circle()
                      .width(36)
                      .height(36)
                      .fill(this.selectedIcon === icon ? this.selectedColor : $r('app.color.bg_input'))
                    Text(icon).fontSize(17)
                  }
                  .onClick(() => {
                    this.selectedIcon = icon;
                  })
                }, (icon: string) => `cicon_${icon}_${this.selectedIcon === icon}_${this.selectedColor}`)
              }
            }
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .width('100%')

            // 颜色选择行（支持横向滚动适配窄屏）
            Scroll() {
              Row({ space: 10 }) {
                ForEach(AppConstants.COLOR_PALETTE, (colorHex: string) => {
                  Stack({ alignContent: Alignment.Center }) {
                    Circle()
                      .width(24)
                      .height(24)
                      .fill(colorHex)
                    if (this.selectedColor === colorHex) {
                      Circle()
                        .width(9)
                        .height(9)
                        .fill(Color.White)
                    }
                  }
                  .onClick(() => {
                    this.selectedColor = colorHex;
                  })
                }, (colorHex: string) => `ccolor_${colorHex}_${this.selectedColor === colorHex}`)
              }
            }
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .width('100%')
          }
          .width('100%')
          .padding(14)
          .borderRadius(14)
          .backgroundColor($r('app.color.bg_card_elevated'))

          // 已有分类列表
          Column() {
            ForEach(this.categories, (cat: CategoryItem, idx: number) => {
              Column() {
                Row() {
                  Row({ space: 12 }) {
                    Stack({ alignContent: Alignment.Center }) {
                      Circle()
                        .width(36)
                        .height(36)
                        .fill(cat.color)
                      Text(cat.icon).fontSize(17)
                    }
                    Text(cat.name)
                      .fontSize(15)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.text_primary'))
                  }

                  if (cat.isPreset) {
                    Text('预置')
                      .fontSize(11)
                      .fontColor($r('app.color.text_tertiary'))
                      .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                      .borderRadius(8)
                      .backgroundColor($r('app.color.bg_input'))
                  } else {
                    Text('删除')
                      .fontSize(13)
                      .fontColor($r('app.color.expense_color'))
                      .padding({ left: 10, right: 4, top: 4, bottom: 4 })
                      .onClick(() => this.deleteCategory(cat))
                  }
                }
                .width('100%')
                .justifyContent(FlexAlign.SpaceBetween)
                .padding({ top: 10, bottom: 10 })

                if (idx < this.categories.length - 1) {
                  Divider().color($r('app.color.divider')).strokeWidth(0.5)
                }
              }
            }, (cat: CategoryItem) => `manage_cat_${cat.id}_${cat.name}_${cat.icon}_${cat.color}`)
          }
          .width('100%')
          .padding({ left: 14, right: 14, top: 4, bottom: 4 })
          .borderRadius(14)
          .backgroundColor($r('app.color.bg_card_elevated'))
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 28 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.bg_card'))
  }
}
