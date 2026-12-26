#import <UIKit/UIKit.h>
#import <Metal/Metal.h>
#import <QuartzCore/CAMetalLayer.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import "TouchControlsView.h"

#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <pthread.h>

extern "C" {
uint8_t* vm_base = NULL;
uint32_t ppu_load_elf(const char* path);
void     ppu_recomp_register(void);
void     ppu_hle_init(void);
void     ppu_sysprx_register(void);
void     ppu_fs_register(void);
int      ppu_run(uint32_t entry_opd, uint32_t stack_top);
void     cellGame_init_from_paramsfo(const char* sfo_path);
void     rsx_metal_backend_set_layer(void* layer);
extern const char* ppu_vfs_root;
}

@interface MetalSurfaceView : UIView
@end

@implementation MetalSurfaceView
+ (Class)layerClass { return [CAMetalLayer class]; }
@end

@interface GameViewController : UIViewController
@property (nonatomic, copy) NSString* gameDir;
@end

@implementation GameViewController {
    MetalSurfaceView* _metalView;
    TouchControlsView* _controls;
}
- (BOOL)prefersStatusBarHidden { return YES; }
- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskLandscape; }

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];
    _metalView = [[MetalSurfaceView alloc] initWithFrame:self.view.bounds];
    _metalView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:_metalView];

    _controls = [[TouchControlsView alloc] initWithFrame:self.view.bounds];
    _controls.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:_controls];

    rsx_metal_backend_set_layer((__bridge void*)_metalView.layer);

    NSString* dir = self.gameDir;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString* sfoPath = [dir stringByAppendingPathComponent:@"PARAM.SFO"];
        NSString* elfPath = [dir stringByAppendingPathComponent:@"USRDIR/EBOOT.elf"];
        if ([[NSFileManager defaultManager] fileExistsAtPath:sfoPath]) {
            cellGame_init_from_paramsfo([sfoPath UTF8String]);
        }
        ppu_vfs_root = strdup([dir UTF8String]);
        ppu_hle_init();
        ppu_sysprx_register();
        ppu_fs_register();
        ppu_recomp_register();
        uint32_t entry = ppu_load_elf([elfPath UTF8String]);
        if (entry != 0) {
            ppu_run(entry, 0xD00FFF00u);
        } else {
            fprintf(stderr, "[iOS] Failed to load %s\n", [elfPath UTF8String]);
        }
    });
}
@end

@interface LauncherViewController : UIViewController <UIDocumentPickerDelegate>
@end

@implementation LauncherViewController {
    UILabel* _statusLbl;
    UIButton* _launchSavedBtn;
    NSString* _savedDir;
}
- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskLandscape; }

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0.08 green:0.10 blue:0.14 alpha:1.0];

    UILabel* title = [[UILabel alloc] initWithFrame:CGRectMake(20, 28, self.view.bounds.size.width - 40, 36)];
    title.text = @"LittleBigRecomp iOS (NPEA00241)";
    title.textColor = [UIColor whiteColor];
    title.font = [UIFont boldSystemFontOfSize:22];
    title.textAlignment = NSTextAlignmentCenter;
    [self.view addSubview:title];

    _statusLbl = [[UILabel alloc] initWithFrame:CGRectMake(30, 72, self.view.bounds.size.width - 60, 44)];
    _statusLbl.textColor = [UIColor lightGrayColor];
    _statusLbl.font = [UIFont systemFontOfSize:14];
    _statusLbl.numberOfLines = 2;
    _statusLbl.textAlignment = NSTextAlignmentCenter;
    [self.view addSubview:_statusLbl];

    UIButton* pickBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    pickBtn.frame = CGRectMake((self.view.bounds.size.width - 280)*0.5, 135, 280, 48);
    pickBtn.backgroundColor = [UIColor systemBlueColor];
    [pickBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    pickBtn.titleLabel.font = [UIFont boldSystemFontOfSize:16];
    pickBtn.layer.cornerRadius = 12;
    [pickBtn setTitle:@"Выбрать папку NPEA00241" forState:UIControlStateNormal];
    [pickBtn addTarget:self action:@selector(pickFolder) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:pickBtn];

    _launchSavedBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    _launchSavedBtn.frame = CGRectMake((self.view.bounds.size.width - 280)*0.5, 198, 280, 48);
    _launchSavedBtn.backgroundColor = [UIColor systemGreenColor];
    [_launchSavedBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    _launchSavedBtn.titleLabel.font = [UIFont boldSystemFontOfSize:16];
    _launchSavedBtn.layer.cornerRadius = 12;
    [_launchSavedBtn setTitle:@"Запустить сохранённую игру" forState:UIControlStateNormal];
    [_launchSavedBtn addTarget:self action:@selector(launchSaved) forControlEvents:UIControlEventTouchUpInside];
    _launchSavedBtn.hidden = YES;
    [self.view addSubview:_launchSavedBtn];

    [self checkExistingGame];
}

- (void)checkExistingGame {
    NSString* docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    NSString* cand = [docs stringByAppendingPathComponent:@"NPEA00241"];
    NSString* saved = [[NSUserDefaults standardUserDefaults] stringForKey:@"LBPGameDir"];
    if (saved && [[NSFileManager defaultManager] fileExistsAtPath:[saved stringByAppendingPathComponent:@"USRDIR/EBOOT.elf"]]) {
        _savedDir = saved;
    } else if ([[NSFileManager defaultManager] fileExistsAtPath:[cand stringByAppendingPathComponent:@"USRDIR/EBOOT.elf"]]) {
        _savedDir = cand;
    }
    if (_savedDir) {
        _statusLbl.text = [NSString stringWithFormat:@"Найдена игра: %@", _savedDir];
        _launchSavedBtn.hidden = NO;
    } else {
        _statusLbl.text = @"Положите папку NPEA00241 в Documents или выберите её через «Файлы»";
    }
}

- (void)pickFolder {
    UIDocumentPickerViewController* picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeFolder]];
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)documentPicker:(UIDocumentPickerViewController*)controller didPickDocumentsAtURLs:(NSArray<NSURL*>*)urls {
    NSURL* url = urls.firstObject;
    if (!url) return;
    [url startAccessingSecurityScopedResource];
    NSString* path = url.path;
    if (![[NSFileManager defaultManager] fileExistsAtPath:[path stringByAppendingPathComponent:@"USRDIR/EBOOT.elf"]]) {
        _statusLbl.text = @"Ошибка: внутри папки не найден USRDIR/EBOOT.elf";
        return;
    }
    [[NSUserDefaults standardUserDefaults] setObject:path forKey:@"LBPGameDir"];
    [self startGameAt:path];
}

- (void)launchSaved {
    if (_savedDir) [self startGameAt:_savedDir];
}

- (void)startGameAt:(NSString*)dir {
    GameViewController* gvc = [[GameViewController alloc] init];
    gvc.gameDir = dir;
    gvc.modalPresentationStyle = UIModalPresentationFullScreen;
    [self presentViewController:gvc animated:NO completion:nil];
}
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property (strong, nonatomic) UIWindow* window;
@end

@implementation AppDelegate
- (BOOL)application:(UIApplication*)application didFinishLaunchingWithOptions:(NSDictionary*)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.rootViewController = [[LauncherViewController alloc] init];
    [self.window makeKeyAndVisible];
    return YES;
}
@end

int main(int argc, char* argv[]) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([AppDelegate class]));
    }
}
