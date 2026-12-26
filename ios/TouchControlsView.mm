#import "TouchControlsView.h"
#include "cellPad.h"
#include <math.h>

@interface VirtualStickView : UIView
@property (nonatomic, assign) uint8_t axisX, axisY;
@property (nonatomic, copy) void (^onChange)(void);
@end

@implementation VirtualStickView {
    UIView* _knob;
    UITouch* _touch;
}
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.backgroundColor = [[UIColor whiteColor] colorWithAlphaComponent:0.12];
        self.layer.cornerRadius = f.size.width * 0.5;
        self.layer.borderWidth = 1.5;
        self.layer.borderColor = [[UIColor whiteColor] colorWithAlphaComponent:0.35].CGColor;
        _axisX = 128; _axisY = 128;
        CGFloat ks = f.size.width * 0.42;
        _knob = [[UIView alloc] initWithFrame:CGRectMake((f.size.width-ks)*0.5, (f.size.height-ks)*0.5, ks, ks)];
        _knob.backgroundColor = [[UIColor whiteColor] colorWithAlphaComponent:0.30];
        _knob.layer.cornerRadius = ks * 0.5;
        _knob.userInteractionEnabled = NO;
        [self addSubview:_knob];
    }
    return self;
}
- (void)upd:(CGPoint)p {
    CGPoint c = CGPointMake(self.bounds.size.width*0.5, self.bounds.size.height*0.5);
    CGFloat r = self.bounds.size.width*0.5 - _knob.bounds.size.width*0.3;
    CGFloat dx = p.x - c.x, dy = p.y - c.y, d = hypot(dx, dy);
    if (d > r && d > 0.001) { dx = dx/d*r; dy = dy/d*r; }
    _knob.center = CGPointMake(c.x+dx, c.y+dy);
    _axisX = (uint8_t)MAX(0, MIN(255, (int)round((dx/r)*127.0)+128));
    _axisY = (uint8_t)MAX(0, MIN(255, (int)round((dy/r)*127.0)+128));
    if (self.onChange) self.onChange();
}
- (void)rst {
    _touch = nil;
    _knob.center = CGPointMake(self.bounds.size.width*0.5, self.bounds.size.height*0.5);
    _axisX = 128; _axisY = 128;
    if (self.onChange) self.onChange();
}
- (void)touchesBegan:(NSSet*)t withEvent:(UIEvent*)e { if (!_touch) { _touch = [t anyObject]; [self upd:[_touch locationInView:self]]; } }
- (void)touchesMoved:(NSSet*)t withEvent:(UIEvent*)e { if (_touch && [t containsObject:_touch]) [self upd:[_touch locationInView:self]]; }
- (void)touchesEnded:(NSSet*)t withEvent:(UIEvent*)e { if (_touch && [t containsObject:_touch]) [self rst]; }
- (void)touchesCancelled:(NSSet*)t withEvent:(UIEvent*)e { if (_touch && [t containsObject:_touch]) [self rst]; }
@end

@interface VirtualButtonView : UIView
@property (nonatomic, assign) uint16_t mask;
@property (nonatomic, assign) BOOL pressed;
@property (nonatomic, copy) void (^onChange)(VirtualButtonView* b);
@end

@implementation VirtualButtonView {
    UILabel* _lbl;
}
- (instancetype)initWithFrame:(CGRect)f title:(NSString*)t mask:(uint16_t)m {
    if ((self = [super initWithFrame:f])) {
        _mask = m;
        self.backgroundColor = [[UIColor whiteColor] colorWithAlphaComponent:0.14];
        self.layer.cornerRadius = f.size.width * 0.5;
        self.layer.borderWidth = 1.5;
        self.layer.borderColor = [[UIColor whiteColor] colorWithAlphaComponent:0.35].CGColor;
        _lbl = [[UILabel alloc] initWithFrame:self.bounds];
        _lbl.text = t;
        _lbl.textColor = [[UIColor whiteColor] colorWithAlphaComponent:0.75];
        _lbl.font = [UIFont boldSystemFontOfSize:13];
        _lbl.textAlignment = NSTextAlignmentCenter;
        [self addSubview:_lbl];
    }
    return self;
}
- (void)setPressed:(BOOL)p {
    _pressed = p;
    self.backgroundColor = [[UIColor whiteColor] colorWithAlphaComponent:p ? 0.42 : 0.14];
    if (self.onChange) self.onChange(self);
}
- (void)touchesBegan:(NSSet*)t withEvent:(UIEvent*)e { self.pressed = YES; }
- (void)touchesEnded:(NSSet*)t withEvent:(UIEvent*)e { self.pressed = NO; }
- (void)touchesCancelled:(NSSet*)t withEvent:(UIEvent*)e { self.pressed = NO; }
@end

@implementation TouchControlsView {
    VirtualStickView *_ls, *_rs;
    NSMutableArray<VirtualButtonView*> *_btns, *_emos;
    BOOL _emoOpen;
}
- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.backgroundColor = [UIColor clearColor];
        self.multipleTouchEnabled = YES;
        _btns = [NSMutableArray array];
        _emos = [NSMutableArray array];
        [self buildLayout];
    }
    return self;
}
- (UIView*)hitTest:(CGPoint)p withEvent:(UIEvent*)e {
    UIView* v = [super hitTest:p withEvent:e];
    return (v == self) ? nil : v;
}
- (void)pushPadState {
    uint16_t m = 0; uint8_t l2 = 0, r2 = 0;
    for (VirtualButtonView* b in _btns) {
        if (b.pressed) {
            m |= b.mask;
            if (b.mask == CELL_PAD_CTRL_L2) l2 = 255;
            if (b.mask == CELL_PAD_CTRL_R2) r2 = 255;
        }
    }
    for (VirtualButtonView* eb in _emos) if (!eb.hidden && eb.pressed) m |= eb.mask;
    cellPad_set_touch_state(m, _ls.axisX, _ls.axisY, _rs.axisX, _rs.axisY, l2, r2);
}
- (VirtualButtonView*)addBtn:(CGRect)r title:(NSString*)t mask:(uint16_t)m {
    __weak typeof(self) ws = self;
    VirtualButtonView* b = [[VirtualButtonView alloc] initWithFrame:r title:t mask:m];
    b.onChange = ^(VirtualButtonView* btn) { [ws pushPadState]; };
    [self addSubview:b]; [_btns addObject:b]; return b;
}
- (void)toggleEmo:(VirtualButtonView*)s {
    if (!s.pressed) return;
    _emoOpen = !_emoOpen;
    for (VirtualButtonView* eb in _emos) eb.hidden = !_emoOpen;
}
- (void)buildLayout {
    CGFloat W = self.bounds.size.width, H = self.bounds.size.height;
    __weak typeof(self) ws = self;
    _ls = [[VirtualStickView alloc] initWithFrame:CGRectMake(26, H*0.28, 128, 128)];
    _ls.onChange = ^{ [ws pushPadState]; }; [self addSubview:_ls];
    _rs = [[VirtualStickView alloc] initWithFrame:CGRectMake(W*0.43, H*0.30, 120, 120)];
    _rs.onChange = ^{ [ws pushPadState]; }; [self addSubview:_rs];
    [self addBtn:CGRectMake(88, 18, 48, 48) title:@"L2" mask:CELL_PAD_CTRL_L2];
    VirtualButtonView* emo = [[VirtualButtonView alloc] initWithFrame:CGRectMake(210, 26, 48, 48) title:@":)" mask:0];
    emo.onChange = ^(VirtualButtonView* b) { [ws toggleEmo:b]; }; [self addSubview:emo];
    NSArray* sp = @[@[@(210),@(82),@"UP",@(CELL_PAD_CTRL_UP)],@[@(210),@(136),@"DN",@(CELL_PAD_CTRL_DOWN)],@[@(156),@(108),@"LT",@(CELL_PAD_CTRL_LEFT)],@[@(264),@(108),@"RT",@(CELL_PAD_CTRL_RIGHT)]];
    for (NSArray* s in sp) {
        VirtualButtonView* eb = [[VirtualButtonView alloc] initWithFrame:CGRectMake([s[0] floatValue],[s[1] floatValue],44,44) title:s[2] mask:(uint16_t)[s[3] intValue]];
        eb.hidden = YES; eb.onChange = ^(VirtualButtonView* b) { [ws pushPadState]; };
        [self addSubview:eb]; [_emos addObject:eb];
    }
    [self addBtn:CGRectMake(W*0.42, 18, 52, 52) title:@"R1" mask:CELL_PAD_CTRL_R1];
    [self addBtn:CGRectMake(W*0.54, 18, 48, 48) title:@"R2" mask:CELL_PAD_CTRL_R2];
    [self addBtn:CGRectMake(W*0.76, 22, 56, 56) title:@"FIX" mask:CELL_PAD_CTRL_CROSS];
    [self addBtn:CGRectMake(W*0.33, H*0.56, 48, 48) title:@"||" mask:CELL_PAD_CTRL_START];
    [self addBtn:CGRectMake(W*0.57, H*0.34, 52, 52) title:@"POP" mask:CELL_PAD_CTRL_SQUARE];
    [self addBtn:CGRectMake(W*0.64, H*0.24, 52, 52) title:@"O" mask:CELL_PAD_CTRL_CIRCLE];
    [self addBtn:CGRectMake(W*0.66, H*0.48, 62, 62) title:@"JUMP" mask:CELL_PAD_CTRL_CROSS];
    [self addBtn:CGRectMake(W*0.76, H*0.68, 54, 54) title:@"[]" mask:CELL_PAD_CTRL_SQUARE];
}
@end
