import { common } from '@kit.AbilityKit';
import { AppConstants } from '../common/constants/AppConstants';
import { IconRegistry } from '../common/utils/IconRegistry';
import { LedgerRepository } from '../data/LedgerRepository';
import { RdbHelper } from '../data/RdbHelper';
import { CategoryItem, CategoryUsageSummary } from '../model/CategoryModel';
import { TransactionType } from '../model/TransactionModel';
import { AppIcon } from './AppIcon';

/**
 * 收支分类管理半模态组件：
 * - 支持全部支出/收入分类（含预置与自定义）修改名称、图标、配色
 * - 支持添加新分类与删除分类（每类至少保留 1 个）
 * - 删除有关联账单/周期规则/分类预算的分类时，弹窗询问是否将记录迁移到指定分类
 */
@Component
export struct CategoryManageSheet {
  @Prop initialType: TransactionType = TransactionType.EXPENSE;
  onDismiss: () => void = () => {};

  @StorageProp(AppConstants.KEY_THEME_PRIMARY) themePrimary: string = '#12B896';
  @StorageProp(AppConstants.KEY_THEME_PRIMARY_SOFT) themePrimarySoft: string = '#E4FAF4';

  @State activeType: TransactionType = TransactionType.EXPENSE;
  @State categories: CategoryItem[] = [];
  @State txCountMap: Map<number, number> = new Map<number, number>();

  // 新增 / 编辑表单状态
  @State editingCategory: CategoryItem | null = null;
  @State inputName: string = '';
  @State selectedIcon: string = 'ic_cat_star';
  @State selectedColor: string = '#12B896';
  @State isSubmitting: boolean = false;

  // 删除确认 & 记录迁移弹窗状态
  @State showMigrateModal: boolean = false;
  @State pendingDeleteCat: CategoryItem | null = null;
  @State pendingUsage: CategoryUsageSummary = new CategoryUsageSummary();
  @State migrateTargetId: number = 0;

  private repo: LedgerRepository = LedgerRepository.getInstance();
  private scroller: Scroller = new Scroller();
  private loadSeq: number = 0;
  private isDisposed: boolean = false;

  aboutToAppear(): void {
    this.isDisposed = false;
    this.activeType = this.initialType === TransactionType.INCOME
      ? TransactionType.INCOME
      : TransactionType.EXPENSE;
    this.selectedIcon = this.activeType === TransactionType.INCOME ? 'ic_cat_salary' : 'ic_cat_star';
    this.loadCategories();
  }

  aboutToDisappear(): void {
    this.isDisposed = true;
  }

  private async loadCategories(): Promise<void> {
    const seq: number = ++this.loadSeq;
    const requestedType: TransactionType = this.activeType;
    try {
      if (!RdbHelper.getInstance().isReady()) {
        const hostCtx: common.Context | undefined = this.getUIContext().getHostContext();
        if (hostCtx !== undefined) {
          await RdbHelper.getInstance().init(hostCtx);
        } else {
          return;
        }
      }
      const nextCats: CategoryItem[] = await this.repo.getCategoriesByType(requestedType);
      const nextCounts: Map<number, number> = await this.repo.getCategoryTransactionCountMap();
      if (seq !== this.loadSeq || this.isDisposed || this.activeType !== requestedType) {
        return;
      }
      this.categories = nextCats;
      this.txCountMap = nextCounts;
    } catch (_err) {
      // 忽略瞬态加载异常
    }
  }

  private switchTab(type: TransactionType): void {
    if (this.isSubmitting || this.activeType === type) {
      return;
    }
    this.activeType = type;
    this.resetForm();
    this.closeMigrateModal();
    this.loadCategories();
  }

  private startEditCategory(cat: CategoryItem): void {
    if (this.isSubmitting) {
      return;
    }
    this.editingCategory = cat.clone();
    this.inputName = cat.name;
    this.selectedIcon = IconRegistry.normalizeKey(cat.icon);
    this.selectedColor = cat.color;
    this.scroller.scrollEdge(Edge.Top);
  }

  private resetForm(): void {
    this.editingCategory = null;
    this.inputName = '';
    this.selectedIcon = this.activeType === TransactionType.INCOME ? 'ic_cat_salary' : 'ic_cat_star';
    this.selectedColor = '#12B896';
  }

  private closeMigrateModal(): void {
    if (this.isSubmitting) {
      return;
    }
    this.showMigrateModal = false;
    this.pendingDeleteCat = null;
    this.pendingUsage = new CategoryUsageSummary();
    this.migrateTargetId = 0;
  }

  private getRecordCount(categoryId: number): number {
    return this.txCountMap.get(categoryId) ?? 0;
  }

  private getCategoryIconGridRows(): number[][] {
    const cols: number = 5;
    const total: number = AppConstants.CATEGORY_ICONS.length;
    const rows: number[][] = [];
    for (let i: number = 0; i < total; i += cols) {
      const row: number[] = [];
      for (let c: number = 0; c < cols; c++) {
        row.push(i + c < total ? i + c : -1);
      }
      rows.push(row);
    }
    return rows;
  }

  private getMigrationCandidates(): CategoryItem[] {
    const deletingId: number = this.pendingDeleteCat !== null ? this.pendingDeleteCat.id : -1;
    const list: CategoryItem[] = [];
    for (let i: number = 0; i < this.categories.length; i++) {
      if (this.categories[i].id !== deletingId) {
        list.push(this.categories[i]);
      }
    }
    return list;
  }

  private getMigrationGridRows(): number[][] {
    const cands: CategoryItem[] = this.getMigrationCandidates();
    const cols: number = 3;
    const rows: number[][] = [];
    for (let i: number = 0; i < cands.length; i += cols) {
      const row: number[] = [];
      for (let c: number = 0; c < cols; c++) {
        row.push(i + c < cands.length ? i + c : -1);
      }
      rows.push(row);
    }
    return rows;
  }

  private getMigrationRowKey(rowIdx: number): string {
    const cands: CategoryItem[] = this.getMigrationCandidates();
    const start: number = rowIdx * 3;
    let sig: string = `mig_r_${rowIdx}_${this.migrateTargetId}_${cands.length}`;
    for (let c: number = 0; c < 3; c++) {
      const idx: number = start + c;
      if (idx < cands.length) {
        sig += `|${cands[idx].id}:${cands[idx].name}:${cands[idx].icon}:${cands[idx].color}`;
      }
    }
    return sig;
  }

  private getSelectedTargetName(): string {
    const candidates: CategoryItem[] = this.getMigrationCandidates();
    for (let i: number = 0; i < candidates.length; i++) {
      if (candidates[i].id === this.migrateTargetId) {
        return candidates[i].name;
      }
    }
    return '其他分类';
  }

  private buildUsageDescription(): string {
    const parts: string[] = [];
    if (this.pendingUsage.transactionCount > 0) {
      parts.push(`${this.pendingUsage.transactionCount} 笔账单`);
    }
    if (this.pendingUsage.recurringCount > 0) {
      parts.push(`${this.pendingUsage.recurringCount} 条周期账单`);
    }
    if (this.pendingUsage.budgetCount > 0) {
      parts.push(`${this.pendingUsage.budgetCount} 项分类预算`);
    }
    return parts.join('、');
  }

  private async submitCategory(): Promise<void> {
    if (this.isSubmitting) {
      return;
    }
    const trimmed: string = this.inputName.trim();
    if (trimmed.length === 0) {
      this.getUIContext().getPromptAction().showToast({ message: '请输入分类名称', duration: 1600 });
      return;
    }
    const editingId: number = this.editingCategory !== null ? this.editingCategory.id : 0;
    for (let i: number = 0; i < this.categories.length; i++) {
      if (this.categories[i].name === trimmed && this.categories[i].id !== editingId) {
        this.getUIContext().getPromptAction().showToast({ message: `已存在同名分类「${trimmed}」`, duration: 1600 });
        return;
      }
    }

    this.isSubmitting = true;
    try {
      if (this.editingCategory !== null) {
        const updated: CategoryItem = this.editingCategory.clone();
        updated.name = trimmed;
        updated.icon = this.selectedIcon;
        updated.color = this.selectedColor;
        await this.repo.saveCategory(updated);
        if (this.isDisposed) {
          return;
        }
        this.resetForm();
        await this.loadCategories();
        if (!this.isDisposed) {
          this.getUIContext().getPromptAction().showToast({ message: `已保存分类「${trimmed}」`, duration: 1500 });
        }
      } else {
        const cat: CategoryItem = new CategoryItem();
        cat.name = trimmed;
        cat.transactionType = this.activeType;
        cat.icon = this.selectedIcon;
        cat.color = this.selectedColor;
        cat.isPreset = false;
        cat.sortOrder = this.categories.length + 1;
        await this.repo.saveCategory(cat);
        if (this.isDisposed) {
          return;
        }
        this.resetForm();
        await this.loadCategories();
        if (!this.isDisposed) {
          this.getUIContext().getPromptAction().showToast({ message: `已新增分类「${trimmed}」`, duration: 1500 });
        }
      }
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '保存分类失败';
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({ message: msg, duration: 1800 });
      }
    } finally {
      this.isSubmitting = false;
    }
  }

  private async requestDeleteCategory(cat: CategoryItem): Promise<void> {
    if (this.isSubmitting) {
      return;
    }
    if (this.categories.length <= 1) {
      this.getUIContext().getPromptAction().showToast({ message: '至少需要保留 1 个分类，无法删除', duration: 1800 });
      return;
    }

    this.isSubmitting = true;
    try {
      const usage: CategoryUsageSummary = await this.repo.getCategoryUsageSummary(cat.id);
      if (this.isDisposed || this.activeType !== cat.transactionType) {
        return;
      }
      if (usage.hasRelatedRecords()) {
        this.pendingDeleteCat = cat.clone();
        this.pendingUsage = usage;
        // 优先默认选中「其他支出 / 其他收入」，否则选第一个剩余分类
        const preferredName: string = this.activeType === TransactionType.INCOME ? '其他收入' : '其他支出';
        let defaultTargetId: number = 0;
        for (let i: number = 0; i < this.categories.length; i++) {
          const item: CategoryItem = this.categories[i];
          if (item.id === cat.id) {
            continue;
          }
          if (defaultTargetId === 0) {
            defaultTargetId = item.id;
          }
          if (item.name === preferredName) {
            defaultTargetId = item.id;
            break;
          }
        }
        this.migrateTargetId = defaultTargetId;
        this.showMigrateModal = true;
      } else {
        this.getUIContext().showAlertDialog({
          title: '删除分类',
          message: `确认删除「${cat.name}」？该分类暂无关联记录。`,
          autoCancel: true,
          alignment: DialogAlignment.Center,
          primaryButton: {
            value: '取消',
            action: () => {}
          },
          secondaryButton: {
            value: '删除',
            fontColor: $r('app.color.expense_color'),
            action: () => {
              if (this.isDisposed) {
                return;
              }
              this.executeDeleteCategory(cat, 0);
            }
          }
        });
      }
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '读取分类记录失败';
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({ message: msg, duration: 1800 });
      }
    } finally {
      this.isSubmitting = false;
    }
  }

  private async executeDeleteCategory(cat: CategoryItem, migrateToId: number): Promise<void> {
    if (this.isSubmitting) {
      return;
    }
    this.isSubmitting = true;
    try {
      const targetName: string = migrateToId > 0 ? this.getSelectedTargetName() : '';
      const ok: boolean = await this.repo.deleteCategory(cat.id, migrateToId);
      if (this.isDisposed) {
        return;
      }
      if (ok) {
        if (this.editingCategory !== null && this.editingCategory.id === cat.id) {
          this.resetForm();
        }
        this.showMigrateModal = false;
        this.pendingDeleteCat = null;
        this.pendingUsage = new CategoryUsageSummary();
        this.migrateTargetId = 0;
        await this.loadCategories();
        if (!this.isDisposed) {
          const toastMsg: string = migrateToId > 0
            ? `已将记录迁至「${targetName}」并删除「${cat.name}」`
            : `已删除分类「${cat.name}」`;
          this.getUIContext().getPromptAction().showToast({ message: toastMsg, duration: 1800 });
        }
      }
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '删除分类失败';
      if (!this.isDisposed) {
        this.getUIContext().getPromptAction().showToast({ message: msg, duration: 1800 });
      }
    } finally {
      this.isSubmitting = false;
    }
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      // 底层纯叶子防穿透挡板（无子节点，安全使用 HitTestMode.Block 拦截触摸穿透，不阻塞主内容区子控件交互）
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor($r('app.color.bg_card'))
        .hitTestBehavior(HitTestMode.Block)

      Column() {
        Row() {
          Text('分类管理')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text_primary'))
          Text('完成')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.themePrimary)
            .padding({ left: 10, right: 4, top: 6, bottom: 6 })
            .onClick(() => this.onDismiss())
        }
        .width('100%')
        .justifyContent(FlexAlign.SpaceBetween)
        .alignItems(VerticalAlign.Center)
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

        Scroll(this.scroller) {
          Column({ space: 14 }) {
            // 新增 / 编辑分类表单区
            Column({ space: 10 }) {
              Row({ space: 8 }) {
                Text(
                  this.editingCategory !== null
                    ? `编辑分类「${this.editingCategory.name}」`
                    : '添加新分类'
                )
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(
                    this.editingCategory !== null ? this.themePrimary : $r('app.color.text_primary')
                  )
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .flexShrink(1)

                if (this.editingCategory !== null) {
                  Text('取消编辑')
                    .fontSize(12)
                    .fontColor($r('app.color.text_secondary'))
                    .padding({ left: 8, right: 4, top: 2, bottom: 2 })
                    .onClick(() => this.resetForm())
                }
              }
              .width('100%')
              .justifyContent(FlexAlign.SpaceBetween)
              .alignItems(VerticalAlign.Center)

              Row({ space: 8 }) {
                TextInput({
                  placeholder: this.editingCategory !== null ? '输入修改后的分类名称' : '输入新分类名称（如：健身、育儿）',
                  text: this.inputName
                })
                  .layoutWeight(1)
                  .height(40)
                  .borderRadius(10)
                  .backgroundColor($r('app.color.bg_input'))
                  .fontColor($r('app.color.text_primary'))
                  .padding({ left: 12, right: 12 })
                  .maxLength(10)
                  .onChange((val: string) => {
                    this.inputName = val;
                  })
                  .onSubmit(() => {
                    this.submitCategory();
                  })

                Button(this.editingCategory !== null ? '保存' : '添加')
                  .height(40)
                  .padding({ left: 16, right: 16 })
                  .borderRadius(10)
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(Color.White)
                  .backgroundColor(this.themePrimary)
                  .enabled(!this.isSubmitting)
                  .onClick(() => this.submitCategory())
              }
              .width('100%')

              // 矢量图标全量网格（确定性 5×5 展开全部 25 枚图标，无需横向滚动）
              Row({ space: 6 }) {
                Column()
                  .width(3.5)
                  .height(12)
                  .borderRadius(2)
                  .backgroundColor(this.themePrimary)
                Text('选择图标')
                  .fontSize(13)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)

              Column({ space: 8 }) {
                ForEach(this.getCategoryIconGridRows(), (rowIndices: number[], rIdx: number) => {
                  Row() {
                    ForEach(rowIndices, (iconIdx: number, cIdx: number) => {
                      if (iconIdx >= 0 && iconIdx < AppConstants.CATEGORY_ICONS.length) {
                        Column() {
                          Stack({ alignContent: Alignment.Center }) {
                            Circle()
                              .width(38)
                              .height(38)
                              .fill(
                                this.selectedIcon === AppConstants.CATEGORY_ICONS[iconIdx]
                                  ? this.selectedColor
                                  : $r('app.color.bg_input')
                              )
                            AppIcon({
                              icon: AppConstants.CATEGORY_ICONS[iconIdx],
                              iconSize: 19,
                              tintColor: this.selectedIcon === AppConstants.CATEGORY_ICONS[iconIdx]
                                ? Color.White
                                : $r('app.color.text_secondary')
                            })
                          }
                        }
                        .layoutWeight(1)
                        .alignItems(HorizontalAlign.Center)
                        .onClick(() => {
                          this.selectedIcon = AppConstants.CATEGORY_ICONS[iconIdx];
                        })
                      } else {
                        Column()
                          .layoutWeight(1)
                          .height(38)
                      }
                    }, (iconIdx: number, cIdx: number) => {
                      if (iconIdx >= 0 && iconIdx < AppConstants.CATEGORY_ICONS.length) {
                        const icon: string = AppConstants.CATEGORY_ICONS[iconIdx];
                        return `cicon_${rIdx}_${cIdx}_${icon}_${this.selectedIcon === icon}_${this.selectedColor}`;
                      }
                      return `cicon_empty_${rIdx}_${cIdx}`;
                    })
                  }
                  .width('100%')
                }, (_row: number[], rIdx: number) => `cicon_row_${rIdx}_${this.selectedIcon}_${this.selectedColor}`)
              }
              .width('100%')
              .padding({ top: 2, bottom: 2 })

              // 颜色全量展示行（10 色等分平铺，无需横向滚动）
              Row({ space: 6 }) {
                Column()
                  .width(3.5)
                  .height(12)
                  .borderRadius(2)
                  .backgroundColor(this.themePrimary)
                Text('选择配色')
                  .fontSize(13)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary'))
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)

              Row() {
                ForEach(AppConstants.COLOR_PALETTE, (colorHex: string) => {
                  Column() {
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
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Center)
                  .padding({ top: 3, bottom: 3 })
                  .onClick(() => {
                    this.selectedColor = colorHex;
                  })
                }, (colorHex: string) => `ccolor_${colorHex}_${this.selectedColor === colorHex}`)
              }
              .width('100%')
            }
            .width('100%')
            .padding(14)
            .borderRadius(14)
            .backgroundColor($r('app.color.bg_card_elevated'))

            // 提示行
            Row() {
              Text(`共 ${this.categories.length} 个分类 · 点击可修改名称/图标/颜色`)
                .fontSize(12)
                .fontColor($r('app.color.text_tertiary'))
            }
            .width('100%')
            .padding({ left: 4, right: 4 })

            // 已有分类列表（全部支持改名、换图标/色与删除迁移）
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
                        AppIcon({
                          icon: cat.icon,
                          iconSize: 18,
                          tintColor: Color.White
                        })
                      }

                      Column({ space: 2 }) {
                        Row({ space: 6 }) {
                          Text(cat.name)
                            .fontSize(15)
                            .fontWeight(FontWeight.Medium)
                            .fontColor($r('app.color.text_primary'))
                            .maxLines(1)
                            .textOverflow({ overflow: TextOverflow.Ellipsis })
                            .flexShrink(1)
                          if (this.editingCategory !== null && this.editingCategory.id === cat.id) {
                            Text('编辑中')
                              .fontSize(10)
                              .fontColor(this.themePrimary)
                              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                              .borderRadius(6)
                              .backgroundColor(this.themePrimarySoft)
                          }
                        }

                        if (this.getRecordCount(cat.id) > 0) {
                          Text(`${this.getRecordCount(cat.id)} 笔相关账单`)
                            .fontSize(11)
                            .fontColor($r('app.color.text_tertiary'))
                        }
                      }
                      .alignItems(HorizontalAlign.Start)
                      .layoutWeight(1)
                    }
                    .layoutWeight(1)
                    .onClick(() => this.startEditCategory(cat))

                    Row({ space: 8 }) {
                      Text('编辑')
                        .fontSize(12)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(this.themePrimary)
                        .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                        .borderRadius(10)
                        .backgroundColor(this.themePrimarySoft)
                        .onClick(() => this.startEditCategory(cat))

                      Text('删除')
                        .fontSize(12)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(
                          this.categories.length > 1
                            ? $r('app.color.expense_color')
                            : $r('app.color.text_tertiary')
                        )
                        .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                        .borderRadius(10)
                        .backgroundColor(
                          this.categories.length > 1
                            ? $r('app.color.danger_soft')
                            : $r('app.color.bg_input')
                        )
                        .onClick(() => this.requestDeleteCategory(cat))
                    }
                  }
                  .width('100%')
                  .justifyContent(FlexAlign.SpaceBetween)
                  .alignItems(VerticalAlign.Center)
                  .padding({ top: 10, bottom: 10 })

                  if (idx < this.categories.length - 1) {
                    Divider().color($r('app.color.divider')).strokeWidth(0.5)
                  }
                }
              }, (cat: CategoryItem) =>
                `manage_cat_${cat.id}_${cat.name}_${cat.icon}_${cat.color}_${this.getRecordCount(cat.id)}_${this.editingCategory !== null && this.editingCategory.id === cat.id}_${this.categories.length}_${this.themePrimary}`
              )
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
        .align(Alignment.TopStart)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.bg_card'))

      // 删除带有关联记录的分类时：咨询用户是否迁移到其他分类的弹层
      if (this.showMigrateModal && this.pendingDeleteCat !== null) {
        Stack({ alignContent: Alignment.Center }) {
          Column()
            .width('100%')
            .height('100%')
            .backgroundColor('#80000000')
            .hitTestBehavior(HitTestMode.Block)
            .onClick(() => this.closeMigrateModal())

          Column() {
            Scroll() {
              Column({ space: 12 }) {
                Row({ space: 8 }) {
                  Stack({ alignContent: Alignment.Center }) {
                    Circle()
                      .width(30)
                      .height(30)
                      .fill(this.pendingDeleteCat.color)
                    AppIcon({
                      icon: this.pendingDeleteCat.icon,
                      iconSize: 16,
                      tintColor: Color.White
                    })
                  }
                  Text(`删除「${this.pendingDeleteCat.name}」`)
                    .fontSize(17)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                    .layoutWeight(1)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)

                Text(`该分类下关联了 ${this.buildUsageDescription()}。是否将这些记录迁移到其他分类后再删除？`)
                  .fontSize(13)
                  .lineHeight(20)
                  .fontColor($r('app.color.text_secondary'))
                  .width('100%')

                Row({ space: 6 }) {
                  Column()
                    .width(3.5)
                    .height(13)
                    .borderRadius(2)
                    .backgroundColor(this.themePrimary)
                  Text('选择迁入的目标分类')
                    .fontSize(13)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary'))
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)

                // 确定性 3 列网格（杜绝 FlexWrap 高度误算或截断按钮）
                Scroll() {
                  Column({ space: 8 }) {
                    ForEach(this.getMigrationGridRows(), (rowIndices: number[], rIdx: number) => {
                      Row({ space: 8 }) {
                        ForEach(rowIndices, (candIdx: number, cIdx: number) => {
                          if (candIdx >= 0 && candIdx < this.getMigrationCandidates().length) {
                            Row({ space: 4 }) {
                              AppIcon({
                                icon: this.getMigrationCandidates()[candIdx].icon,
                                iconSize: 14,
                                tintColor: this.migrateTargetId === this.getMigrationCandidates()[candIdx].id
                                  ? Color.White
                                  : this.getMigrationCandidates()[candIdx].color
                              })
                              Text(this.getMigrationCandidates()[candIdx].name)
                                .fontSize(12)
                                .fontWeight(
                                  this.migrateTargetId === this.getMigrationCandidates()[candIdx].id
                                    ? FontWeight.Bold
                                    : FontWeight.Normal
                                )
                                .fontColor(
                                  this.migrateTargetId === this.getMigrationCandidates()[candIdx].id
                                    ? Color.White
                                    : $r('app.color.text_primary')
                                )
                                .maxLines(1)
                                .textOverflow({ overflow: TextOverflow.Ellipsis })
                            }
                            .layoutWeight(1)
                            .height(34)
                            .justifyContent(FlexAlign.Center)
                            .alignItems(VerticalAlign.Center)
                            .padding({ left: 6, right: 6 })
                            .borderRadius(12)
                            .backgroundColor(
                              this.migrateTargetId === this.getMigrationCandidates()[candIdx].id
                                ? this.getMigrationCandidates()[candIdx].color
                                : $r('app.color.bg_input')
                            )
                            .onClick(() => {
                              const cands: CategoryItem[] = this.getMigrationCandidates();
                              if (candIdx >= 0 && candIdx < cands.length) {
                                this.migrateTargetId = cands[candIdx].id;
                              }
                            })
                          } else {
                            Column()
                              .layoutWeight(1)
                              .height(34)
                          }
                        }, (candIdx: number, cIdx: number) => {
                          const cands: CategoryItem[] = this.getMigrationCandidates();
                          if (candIdx >= 0 && candIdx < cands.length) {
                            const t: CategoryItem = cands[candIdx];
                            return `mig_${rIdx}_${cIdx}_${t.id}_${t.name}_${t.icon}_${t.color}_${this.migrateTargetId === t.id}`;
                          }
                          return `mig_empty_${rIdx}_${cIdx}`;
                        })
                      }
                      .width('100%')
                    }, (rowIndices: number[], rIdx: number) => this.getMigrationRowKey(rIdx))
                  }
                  .width('100%')
                }
                .constraintSize({ maxHeight: 168 })
                .scrollBar(BarState.Off)
                .nestedScroll({
                  scrollForward: NestedScrollMode.SELF_FIRST,
                  scrollBackward: NestedScrollMode.SELF_FIRST
                })
                .width('100%')

                // 推荐按钮：迁移记录并删除
                Button(`迁移至「${this.getSelectedTargetName()}」并删除`)
                  .width('100%')
                  .height(42)
                  .borderRadius(12)
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(Color.White)
                  .backgroundColor(this.themePrimary)
                  .enabled(!this.isSubmitting && this.migrateTargetId > 0)
                  .onClick(() => {
                    if (this.pendingDeleteCat !== null && this.migrateTargetId > 0) {
                      this.executeDeleteCategory(this.pendingDeleteCat, this.migrateTargetId);
                    }
                  })

                // 次要按钮：不迁移直接删除
                Button('不迁移，直接删除分类')
                  .width('100%')
                  .height(40)
                  .borderRadius(12)
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.expense_color'))
                  .backgroundColor($r('app.color.danger_soft'))
                  .enabled(!this.isSubmitting)
                  .onClick(() => {
                    if (this.pendingDeleteCat !== null) {
                      this.executeDeleteCategory(this.pendingDeleteCat, 0);
                    }
                  })

                Text('若不迁移，历史账单将保留并显示为“未分类”，账户余额不受影响')
                  .fontSize(11)
                  .fontColor($r('app.color.text_tertiary'))
                  .textAlign(TextAlign.Center)
                  .width('100%')

                Text('取消')
                  .fontSize(14)
                  .fontColor($r('app.color.text_secondary'))
                  .width('100%')
                  .textAlign(TextAlign.Center)
                  .padding({ top: 4, bottom: 2 })
                  .onClick(() => this.closeMigrateModal())
              }
              .width('100%')
              .padding(18)
            }
            .scrollBar(BarState.Off)
            .align(Alignment.TopStart)
            .width('100%')
          }
          .width('88%')
          .constraintSize({ maxWidth: 400, maxHeight: '88%' })
          .borderRadius(18)
          .backgroundColor($r('app.color.bg_card'))
          .shadow({ radius: 24, color: '#33000000', offsetX: 0, offsetY: 8 })
          .clip(true)
          .onClick(() => {})
        }
        .width('100%')
        .height('100%')
        .zIndex(100)
      }
    }
    .width('100%')
    .height('100%')
  }
}
