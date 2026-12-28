// Shy Labels 17 - iOS 17 rootless port of ShyLabels by NoisyFlake (MIT)
#import <UIKit/UIKit.h>

#define PREFS_DOMAIN CFSTR("com.noisyflake.shylabels17")
#define PREFS_CHANGED CFSTR("com.noisyflake.shylabels17/prefsupdated")

@interface SBIcon : NSObject
@property (nonatomic, readonly) long long badgeValue;
@end

@interface SBIconView : UIView
@property (nonatomic, retain) SBIcon *icon;
- (double)effectiveIconLabelAlpha;
- (void)_applyIconLabelAlpha:(double)alpha;
@end

static BOOL enabled = YES;
static double delay = 1.0;
static BOOL labelsVisible = NO;
static BOOL usingGoodges = NO;
static BOOL refreshing = NO;
static uintptr_t hideGeneration = 0;
static Class folderViewClass;
static Class rootFolderViewClass;
// Every known icon view -> whether its label was last drawn hidden.
static NSMapTable *hiddenState;

// Only icons on the home screen pages: not the App Library, Spotlight or open folders.
static BOOL isHomeScreenIcon(UIView *view) {
	for (UIView *v = view.superview; v; v = v.superview) {
		if ([v isKindOfClass:folderViewClass]) return [v isKindOfClass:rootFolderViewClass];
	}
	return NO;
}

static BOOL shouldHideLabel(SBIconView *view) {
	if (!enabled || labelsVisible) return NO;
	if (usingGoodges && view.icon.badgeValue > 0) return NO;
	return isHomeScreenIcon(view);
}

static BOOL isLabelHidden(SBIconView *view) {
	return [[hiddenState objectForKey:view] boolValue];
}

// Sends the system's own value through the hook below, so SpringBoard's state is never overwritten.
static void refreshIconView(SBIconView *view) {
	if (refreshing) return;
	refreshing = YES;
	[view _applyIconLabelAlpha:[view effectiveIconLabelAlpha]];
	refreshing = NO;
}

static void refreshAllLabels(void) {
	[UIView animateWithDuration:0.5 delay:0
		options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState
		animations:^{
			for (SBIconView *view in [[hiddenState keyEnumerator] allObjects]) {
				if (isLabelHidden(view) != shouldHideLabel(view)) refreshIconView(view);
			}
		} completion:nil];
}

static void showLabels(void) {
	hideGeneration++; // cancels a pending hide
	if (!enabled || labelsVisible) return;
	labelsVisible = YES;
	refreshAllLabels();
}

static void scheduleHide(void) {
	uintptr_t generation = ++hideGeneration;
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
		if (generation != hideGeneration || !labelsVisible) return;
		labelsVisible = NO;
		refreshAllLabels();
	});
}

%hook SBRootFolderView
- (void)scrollViewWillBeginDragging:(id)scrollView {
	%orig;
	showLabels();
}

- (void)scrollViewDidEndDragging:(id)scrollView willDecelerate:(BOOL)decelerate {
	%orig;
	scheduleHide();
}

- (void)pageControlDidBeginScrubbing:(id)pageControl {
	%orig;
	showLabels();
}

- (void)pageControlDidEndScrubbing:(id)pageControl {
	%orig;
	scheduleHide();
}
%end

%hook SBIconView
- (void)_applyIconLabelAlpha:(double)alpha {
	BOOL hide = shouldHideLabel(self);
	[hiddenState setObject:@(hide) forKey:self];
	%orig(hide ? 0.0 : alpha);
}

// The label view was rebuilt (new name, wallpaper change...), so hide it again if needed.
- (void)_updateLabel {
	%orig;
	if (isLabelHidden(self)) refreshIconView(self);
}

// Catches icons that were just created, reused, moved or got a new badge.
- (void)layoutSubviews {
	%orig;
	if (![hiddenState objectForKey:self]) [hiddenState setObject:@NO forKey:self];
	if (isLabelHidden(self) != shouldHideLabel(self)) refreshIconView(self);
}

- (void)prepareForReuse {
	%orig;
	[hiddenState setObject:@NO forKey:self];
}
%end

static void loadPrefs(void) {
	CFPreferencesAppSynchronize(PREFS_DOMAIN);
	id enabledValue = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("enabled"), PREFS_DOMAIN));
	id delayValue = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("delay"), PREFS_DOMAIN));
	enabled = [enabledValue isKindOfClass:[NSNumber class]] ? [enabledValue boolValue] : YES;
	delay = [delayValue isKindOfClass:[NSNumber class]] ? [delayValue doubleValue] : 1.0;
	if (!(delay >= 0.0 && delay <= 10.0)) delay = 1.0;
}

static void prefsChanged(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef info) {
	dispatch_async(dispatch_get_main_queue(), ^{
		loadPrefs();
		refreshAllLabels();
	});
}

%ctor {
	@autoreleasepool {
		folderViewClass = objc_getClass("SBFolderView");
		rootFolderViewClass = objc_getClass("SBRootFolderView");
		Class iconViewClass = objc_getClass("SBIconView");
		// Stay inactive instead of crashing SpringBoard if Apple renamed something.
		if (!folderViewClass || !rootFolderViewClass
			|| ![iconViewClass instancesRespondToSelector:@selector(_applyIconLabelAlpha:)]
			|| ![iconViewClass instancesRespondToSelector:@selector(effectiveIconLabelAlpha)]
			|| ![iconViewClass instancesRespondToSelector:@selector(_updateLabel)]) {
			NSLog(@"[ShyLabels17] Unsupported iOS version, not loading");
			return;
		}
		hiddenState = [NSMapTable mapTableWithKeyOptions:NSPointerFunctionsWeakMemory | NSPointerFunctionsObjectPointerPersonality
			valueOptions:NSPointerFunctionsStrongMemory];
		usingGoodges = [[NSFileManager defaultManager] fileExistsAtPath:@"/var/jb/Library/MobileSubstrate/DynamicLibraries/Goodges.dylib"];
		loadPrefs();
		CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL, prefsChanged,
			PREFS_CHANGED, NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
		%init;
	}
}
