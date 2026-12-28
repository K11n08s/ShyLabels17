// Copyright (c) 2026 K11n08s. Released under the MIT License.
#import <Preferences/PSListController.h>
#import <objc/runtime.h>
#import <spawn.h>

@interface SBSRelaunchAction : NSObject
+ (instancetype)actionWithReason:(NSString *)reason options:(NSUInteger)options targetURL:(NSURL *)url;
@end

@interface FBSSystemService : NSObject
+ (instancetype)sharedService;
- (void)sendActions:(NSSet *)actions withResult:(id)result;
@end

@interface SL17RootListController : PSListController
@end

@implementation SL17RootListController

- (void)viewDidLoad {
	[super viewDidLoad];
	self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Respring"
		style:UIBarButtonItemStylePlain target:self action:@selector(respring)];
}

- (NSArray *)specifiers {
	if (!_specifiers) _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
	return _specifiers;
}

- (void)respring {
	Class actionClass = objc_getClass("SBSRelaunchAction");
	Class serviceClass = objc_getClass("FBSSystemService");
	if (actionClass && serviceClass) {
		SBSRelaunchAction *action = [actionClass actionWithReason:@"RestartRenderServer" options:1 << 2 targetURL:nil];
		[[serviceClass sharedService] sendActions:[NSSet setWithObject:action] withResult:nil];
		return;
	}
	pid_t pid;
	const char *args[] = {"killall", "-9", "SpringBoard", NULL};
	posix_spawn(&pid, "/var/jb/usr/bin/killall", NULL, NULL, (char *const *)args, NULL);
}

@end
