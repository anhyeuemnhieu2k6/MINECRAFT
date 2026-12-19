#import <UIKit/UIKit.h>
#import <GameController/GameController.h>
#import <mach-o/dyld.h>
#import <stdint.h>

// Must match FLAGS_VA in patch_trampolines.py (build 0.55, com.nintendosss.spice)
static constexpr uintptr_t kFlagsVA = 0x1076ABFE0ULL;

static volatile uint8_t *GetModFlags(void) {
    intptr_t slide = _dyld_get_image_vmaddr_slide(0);
    return (volatile uint8_t *)(kFlagsVA + (uintptr_t)slide);
}

@interface MCDModMenuController : NSObject
@property (nonatomic, strong) UIButton *floatingBtn;
@property (nonatomic, strong) UIView *panelView;
@property (nonatomic, strong) id virtualController; // GCVirtualController on iOS 15+
@end

@implementation MCDModMenuController

+ (instancetype)shared {
    static MCDModMenuController *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[MCDModMenuController alloc] init];
    });
    return inst;
}

- (UIWindow *)activeWindow {
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if ([scene isKindOfClass:[UIWindowScene class]]) {
            UIWindowScene *ws = (UIWindowScene *)scene;
            for (UIWindow *w in ws.windows) {
                if (w.isKeyWindow) return w;
            }
            if (ws.windows.count > 0) return ws.windows.firstObject;
        }
    }
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    return [UIApplication sharedApplication].keyWindow;
#pragma clang diagnostic pop
}

- (void)installUI {
    UIWindow *win = [self activeWindow];
    if (!win || self.floatingBtn.superview) return;

    // Draggable floating MOD button
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
    btn.frame = CGRectMake(20, 80, 56, 36);
    btn.backgroundColor = [[UIColor blackColor] colorWithAlphaComponent:0.82];
    btn.layer.cornerRadius = 10;
    btn.layer.borderWidth = 1.5;
    btn.layer.borderColor = [UIColor colorWithRed:0.20 green:0.85 blue:0.45 alpha:1.0].CGColor;
    [btn setTitle:@"MOD" forState:UIControlStateNormal];
    btn.titleLabel.font = [UIFont boldSystemFontOfSize:13];
    [btn setTitleColor:[UIColor colorWithRed:0.25 green:0.95 blue:0.55 alpha:1.0] forState:UIControlStateNormal];
    [btn addTarget:self action:@selector(togglePanel) forControlEvents:UIControlEventTouchUpInside];

    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handleDrag:)];
    [btn addGestureRecognizer:pan];
    [win addSubview:btn];
    self.floatingBtn = btn;

    // Mod panel
    NSArray<NSString *> *titles = @[
        @"Bất tử (God Mode)",
        @"999.999 Ngọc lục bảo",
        @"999 Điểm phù phép",
        @"999 Linh hồn (Souls)",
        @"Không hồi chiêu kỹ năng",
        @"Bình máu hồi tức thì",
        @"Vô hạn mũi tên & vật phẩm",
        @"Tay cầm ảo trên màn hình"
    ];

    CGFloat w = 285.0;
    CGFloat rowH = 42.0;
    CGFloat headerH = 44.0;
    CGFloat h = headerH + titles.count * rowH + 14.0;

    UIView *panel = [[UIView alloc] initWithFrame:CGRectMake(20, 125, w, h)];
    panel.backgroundColor = [UIColor colorWithRed:0.08 green:0.09 blue:0.12 alpha:0.94];
    panel.layer.cornerRadius = 14;
    panel.layer.borderWidth = 1.5;
    panel.layer.borderColor = [UIColor colorWithRed:0.20 green:0.85 blue:0.45 alpha:0.9].CGColor;
    panel.hidden = YES;

    UILabel *header = [[UILabel alloc] initWithFrame:CGRectMake(14, 0, w - 56, headerH)];
    header.text = @"MC Dungeons VN Mod";
    header.textColor = [UIColor whiteColor];
    header.font = [UIFont boldSystemFontOfSize:15];
    [panel addSubview:header];

    UIButton *closeBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    closeBtn.frame = CGRectMake(w - 40, 6, 32, 32);
    [closeBtn setTitle:@"✕" forState:UIControlStateNormal];
    [closeBtn setTitleColor:[UIColor lightGrayColor] forState:UIControlStateNormal];
    closeBtn.titleLabel.font = [UIFont boldSystemFontOfSize:16];
    [closeBtn addTarget:self action:@selector(togglePanel) forControlEvents:UIControlEventTouchUpInside];
    [panel addSubview:closeBtn];

    volatile uint8_t *flags = GetModFlags();
    for (NSUInteger i = 0; i < titles.count; i++) {
        CGFloat y = headerH + i * rowH;
        UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(14, y, w - 82, rowH)];
        lbl.text = titles[i];
        lbl.textColor = [UIColor colorWithWhite:0.94 alpha:1.0];
        lbl.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightMedium];
        [panel addSubview:lbl];

        UISwitch *sw = [[UISwitch alloc] init];
        sw.center = CGPointMake(w - 38, y + rowH * 0.5);
        sw.transform = CGAffineTransformMakeScale(0.82, 0.82);
        sw.onTintColor = [UIColor colorWithRed:0.20 green:0.85 blue:0.45 alpha:1.0];
        sw.tag = (NSInteger)i;
        sw.on = (i < 7) ? (flags[i] != 0) : YES;
        [sw addTarget:self action:@selector(onSwitchChanged:) forControlEvents:UIControlEventValueChanged];
        [panel addSubview:sw];
    }

    UIPanGestureRecognizer *panelPan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePanelDrag:)];
    [panel addGestureRecognizer:panelPan];

    [win addSubview:panel];
    self.panelView = panel;

    [self setVirtualGamepadEnabled:YES];
}

- (void)setVirtualGamepadEnabled:(BOOL)enabled {
    if (@available(iOS 15.0, *)) {
        if (enabled) {
            if (!self.virtualController) {
                GCVirtualControllerConfiguration *cfg = [[GCVirtualControllerConfiguration alloc] init];
                cfg.elements = [NSSet setWithObjects:
                    GCInputLeftThumbstick,
                    GCInputButtonA,
                    GCInputButtonB,
                    GCInputButtonX,
                    GCInputButtonY,
                    GCInputLeftShoulder,
                    GCInputRightShoulder,
                    GCInputRightTrigger,
                    nil];
                self.virtualController = [[GCVirtualController alloc] initWithConfiguration:cfg];
            }
            [(GCVirtualController *)self.virtualController connectWithReplyHandler:^(NSError * _Nullable error) {
                (void)error;
            }];
        } else if (self.virtualController) {
            [(GCVirtualController *)self.virtualController disconnect];
        }
    }
}

- (void)togglePanel {
    self.panelView.hidden = !self.panelView.hidden;
    if (!self.panelView.hidden) {
        [self.panelView.superview bringSubviewToFront:self.panelView];
        [self.floatingBtn.superview bringSubviewToFront:self.floatingBtn];
    }
}

- (void)onSwitchChanged:(UISwitch *)sw {
    if (sw.tag >= 0 && sw.tag < 7) {
        volatile uint8_t *flags = GetModFlags();
        flags[sw.tag] = sw.isOn ? 1 : 0;
    } else if (sw.tag == 7) {
        [self setVirtualGamepadEnabled:sw.isOn];
    }
}

- (void)handleDrag:(UIPanGestureRecognizer *)gr {
    CGPoint t = [gr translationInView:gr.view.superview];
    gr.view.center = CGPointMake(gr.view.center.x + t.x, gr.view.center.y + t.y);
    [gr setTranslation:CGPointZero inView:gr.view.superview];
}

- (void)handlePanelDrag:(UIPanGestureRecognizer *)gr {
    CGPoint t = [gr translationInView:gr.view.superview];
    gr.view.center = CGPointMake(gr.view.center.x + t.x, gr.view.center.y + t.y);
    [gr setTranslation:CGPointZero inView:gr.view.superview];
}

@end

__attribute__((constructor))
static void MCDModMenuEntry(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(4.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [[MCDModMenuController shared] installUI];
    });
}
