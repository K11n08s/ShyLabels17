#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import <Preferences/PSTableCell.h>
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

// Reading and saving is left to PSListController, which goes through cfprefsd
// and therefore works with the rootless preference location.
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

- (void)paypal {
	[[UIApplication sharedApplication] openURL:[NSURL URLWithString:@"https://www.paypal.me/noisyflake"] options:@{} completionHandler:nil];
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

@interface SL17LogoCell : PSTableCell
@end

@implementation SL17LogoCell

- (id)initWithSpecifier:(PSSpecifier *)specifier {
	self = [super initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"SL17Banner" specifier:specifier];
	if (self) {
		UILabel *name = [UILabel new];
		name.font = [UIFont systemFontOfSize:36 weight:UIFontWeightLight];
		name.textColor = UIColor.whiteColor;
		name.text = @"Shy Labels 17";

		UILabel *version = [UILabel new];
		version.font = [UIFont systemFontOfSize:15];
		version.textColor = UIColor.whiteColor;
		version.text = @"Version 1.2.0";

		UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[name, version]];
		stack.axis = UILayoutConstraintAxisVertical;
		stack.alignment = UIStackViewAlignmentCenter;

		UIView *banner = [UIView new];
		banner.backgroundColor = [UIColor colorWithRed:0.0 green:0.45 blue:0.75 alpha:1.0];
		banner.layer.cornerRadius = 12;

		banner.translatesAutoresizingMaskIntoConstraints = NO;
		stack.translatesAutoresizingMaskIntoConstraints = NO;
		[self addSubview:banner];
		[banner addSubview:stack];
		[NSLayoutConstraint activateConstraints:@[
			[banner.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:16],
			[banner.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-16],
			[banner.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
			[banner.heightAnchor constraintEqualToConstant:90],
			[stack.centerXAnchor constraintEqualToAnchor:banner.centerXAnchor],
			[stack.centerYAnchor constraintEqualToAnchor:banner.centerYAnchor],
		]];
	}
	return self;
}

- (CGFloat)preferredHeightForWidth:(CGFloat)width {
	return 110.0;
}

@end
