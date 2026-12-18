#import <Cocoa/Cocoa.h>
#import "Controls.h"

static NSImage *symbol(NSString *name, CGFloat size) {
    NSImage *image = [NSImage imageWithSystemSymbolName:name accessibilityDescription:nil];
    return [image imageWithSymbolConfiguration:[NSImageSymbolConfiguration configurationWithPointSize:size weight:NSFontWeightMedium]];
}
static NSColor *gray(CGFloat value) { return [NSColor colorWithWhite:value alpha:1]; }
static void label(NSString *text, CGFloat y, CGFloat size, CGFloat weight, NSColor *tint) {
    if (!text.length) return;
    NSMutableParagraphStyle *style = [NSMutableParagraphStyle new];
    style.lineBreakMode = NSLineBreakByTruncatingTail;
    NSFont *font = [NSFont systemFontOfSize:size weight:weight];
    NSDictionary *attrs = @{ NSFontAttributeName:font, NSForegroundColorAttributeName:tint, NSParagraphStyleAttributeName:style };
    [text drawInRect:NSMakeRect(619,y,215,ceil([text sizeWithAttributes:attrs].height)) withAttributes:attrs];
}

// Draw with consistent contrast even while another application has keyboard focus.
@interface StripKey : NSButton
@end
@implementation StripKey
- (void)drawRect:(NSRect)rect {
    [gray(self.highlighted ? 0.40 : 0.21) setFill];
    [[NSBezierPath bezierPathWithRoundedRect:self.bounds xRadius:6 yRadius:6] fill];
    NSImage *image = self.image;
    NSSize s = image.size;
    NSRect target = NSMakeRect(round(self.bounds.size.width-s.width)/2,round(30-s.height)/2,s.width,s.height);
    CGContextRef context = NSGraphicsContext.currentContext.CGContext;
    CGContextBeginTransparencyLayer(context,NULL);
    [image drawInRect:target];
    [NSColor.whiteColor setFill];
    NSRectFillUsingOperation(target,NSCompositingOperationSourceIn);
    CGContextEndTransparencyLayer(context);
}
@end

// The artwork stays in the row. This button only paints feedback during a tap.
@interface CoverButton : NSButton
@end
@implementation CoverButton
- (void)drawRect:(NSRect)rect {
    if (self.highlighted) {
        [[NSColor colorWithWhite:0 alpha:0.3] setFill];
        [[NSBezierPath bezierPathWithRoundedRect:self.bounds xRadius:4 yRadius:4] fill];
    }
}
@end

@interface PlayerRow : NSView
@property CoverButton *coverButton;
@property(nonatomic, strong) NSDictionary *info;
@property NSImage *art;
@property NSButton *toggle;
@end
@implementation PlayerRow
- (NSSize)intrinsicContentSize { return NSMakeSize(1004,30); }
- (NSButton *)addButton:(NSImage *)icon text:(NSString *)text x:(CGFloat)x width:(CGFloat)w target:(id)target action:(SEL)action {
    StripKey *b = [[StripKey alloc] initWithFrame:NSMakeRect(x,0,w,30)];
    b.image = icon;
    b.bordered = NO;
    b.title = @"";
    b.imagePosition = NSImageOnly;
    b.target = target;
    b.action = action;
    b.accessibilityLabel = text;
    [self addSubview:b];
    return b;
}
- (instancetype)initWithTarget:(id)target {
    if ((self=[super initWithFrame:NSMakeRect(0,0,1004,30)])) {
        // Preserve the seven key centers and group spacing from the expanded Control Strip.
        CGFloat positions[] = {0,76.5,168,244.5,336,412.5,489};
        NSArray *keys = @[@"Display brightness down",@"Display brightness up",@"Keyboard brightness down",@"Keyboard brightness up",@"Mute",@"Volume down",@"Volume up"];
        NSArray *icons = @[@"sun.min.fill",@"sun.max.fill",@"light.min",@"light.max",@"speaker.slash.fill",@"speaker.wave.1.fill",@"speaker.wave.3.fill"];
        NSArray *templates = @[@"DisplayBrightnessDown",@"DisplayBrightnessUp",@"",@"",@"",@"VolumeDown",@"VolumeUp"];
        for (NSInteger k=0;k<7;k++) {
            NSImage *image = nil;
            if ([templates[k] length]) image = [NSImage imageNamed:[NSString stringWithFormat:@"NSTouchBarControlStrip%@Template",templates[k]]];
            NSButton *b = [self addButton:image ?: symbol(icons[k],17) text:keys[k] x:positions[k] width:75 target:target action:@selector(adjust:)];
            b.tag = k;
            if (k != Mute) {
                b.continuous = YES;
                [b setPeriodicDelay:0.42 interval:0.095];
            }
        }
        _coverButton = [[CoverButton alloc] initWithFrame:NSMakeRect(580,0,30,30)];
        _coverButton.bordered = NO;
        _coverButton.title = @"";
        _coverButton.accessibilityLabel = @"Show Spotify";
        _coverButton.target = target;
        _coverButton.action = @selector(showSpotify:);
        [self addSubview:_coverButton];
        [self addButton:symbol(@"backward.end.fill",15) text:@"Previous track" x:846 width:51 target:target action:@selector(previous:)];
        self.toggle = [self addButton:symbol(@"play.fill",16) text:@"Play" x:899.5 width:51 target:target action:@selector(togglePlayback:)];
        [self addButton:symbol(@"forward.end.fill",15) text:@"Next track" x:953 width:51 target:target action:@selector(next:)];
    }
    return self;
}
- (void)setInfo:(NSDictionary *)info {
    _info = info;
    BOOL playing = [info[@"playing"] boolValue];
    self.toggle.image = symbol(playing ? @"pause.fill" : @"play.fill",16);
    self.toggle.accessibilityLabel = playing ? @"Pause" : @"Play";
    self.needsDisplay = YES;
}
- (void)drawRect:(NSRect)rect {
    [NSColor.blackColor setFill];
    NSRectFill(self.bounds);
    NSRect cover = _coverButton.frame;
    [NSGraphicsContext saveGraphicsState];
    [[NSBezierPath bezierPathWithRoundedRect:cover xRadius:4 yRadius:4] addClip];
    if (_art) [_art drawInRect:cover];
    else {
        [gray(0.18) setFill];
        NSRectFill(cover);
        [symbol(@"music.note",16) drawInRect:NSMakeRect(588,6,14,18)];
    }
    [NSGraphicsContext restoreGraphicsState];
    NSString *artist = _info[@"artist"];
    label(_info[@"title"],artist.length ? 14 : 7,13.5,NSFontWeightSemibold,NSColor.whiteColor);
    label(artist,0,12,NSFontWeightRegular,gray(0.70));
}
@end
