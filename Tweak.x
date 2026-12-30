// ShyLabels17
// Copyright (c) 2026 K11n08s. Released under the MIT License.
#import <UIKit/UIKit.h>

#define PREFS_DOMAIN CFSTR("com.k11n08s.shylabels17")
#define PREFS_CHANGED CFSTR("com.k11n08s.shylabels17/changed")

static const NSTimeInterval kFadeDuration = 0.6;
static const double kDefaultDelay = 1.0;
static NSString *const kFadeKey = @"ShyLabels17Fade";

@interface SBIconView : UIView
- (UIView *)labelView;
- (double)effectiveIconLabelAlpha;
- (void)_applyIconLabelAlpha:(double)alpha;
@end

static BOOL enabled = YES;
static double hideDelay = kDefaultDelay;
static BOOL labelsVisible = NO;
static BOOL fadingOut = NO;
static BOOL applying = NO;
static CFTimeInterval fadeInBegan = 0.0;
static NSUInteger timerGeneration = 0; // bumped to cancel a pending hide
static NSUInteger fadeGeneration = 0;  // bumped to cancel a running fade-out
static NSArray *fadingLayers;
static Class folderViewClass;
static Class rootFolderViewClass;
// Icon views seen so far -> whether their label is currently hidden by us.
static NSMapTable *hiddenByUs;

#pragma mark - Icons

// The nearest folder view decides: only the root folder is the Home Screen itself.
// This leaves open folders, the App Library and Spotlight alone.
static BOOL isOnHomeScreen(UIView *view) {
	for (UIView *v = view.superview; v; v = v.superview) {
		if ([v isKindOfClass:folderViewClass]) return [v isKindOfClass:rootFolderViewClass];
	}
	return NO;
}

static BOOL shouldHide(SBIconView *view) {
	return enabled && !labelsVisible && isOnHomeScreen(view);
}

static BOOL isHidden(SBIconView *view) {
	return [[hiddenByUs objectForKey:view] boolValue];
}

static NSArray *homeScreenIcons(void) {
	NSMutableArray *icons = [NSMutableArray array];
	for (SBIconView *view in [[hiddenByUs keyEnumerator] allObjects]) {
		if (isOnHomeScreen(view) || isHidden(view)) [icons addObject:view];
	}
	return icons;
}

// Passes SpringBoard's own alpha through the hook below, which replaces it when needed.
static void applyAlpha(SBIconView *view) {
	if (applying) return;
	applying = YES;
	[UIView performWithoutAnimation:^{
		[view _applyIconLabelAlpha:[view effectiveIconLabelAlpha]];
	}];
	applying = NO;
}

#pragma mark - Fading

// The label (SBUILegibilityView) overrides setAlpha: and hides its text as soon as the
// alpha becomes 0, which cuts a UIView animation short. Animate the layer instead.
static void animateOpacity(CALayer *layer, float from, float to, CFTimeInterval beganAt, BOOL holdAtEnd) {
	if (!layer) return;
	CABasicAnimation *fade = [CABasicAnimation animationWithKeyPath:@"opacity"];
	fade.fromValue = @(from);
	fade.toValue = @(to);
	fade.duration = kFadeDuration;
	fade.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
	if (beganAt > 0.0) fade.beginTime = [layer convertTime:beganAt fromLayer:nil];
	if (holdAtEnd) {
		// Stay invisible until the label is really hidden in the completion below.
		fade.fillMode = kCAFillModeForwards;
		fade.removedOnCompletion = NO;
	}
	[layer addAnimation:fade forKey:kFadeKey];
}

static float opacityOnScreen(SBIconView *view) {
	if (isHidden(view)) return 0.0f;
	CALayer *layer = view.labelView.layer;
	return layer.presentationLayer ? layer.presentationLayer.opacity : layer.opacity;
}

// Ends a running fade-out without waiting for it.
static void stopFadeOut(void) {
	fadeGeneration++;
	fadingOut = NO;
	for (CALayer *layer in fadingLayers) [layer removeAnimationForKey:kFadeKey];
	fadingLayers = nil;
}

static void fadeLabelsIn(void) {
	timerGeneration++;
	NSArray *icons = homeScreenIcons();
	// Continue from what is on screen, so interrupting a fade does not jump.
	NSMutableArray *starts = [NSMutableArray array];
	for (SBIconView *view in icons) [starts addObject:@(opacityOnScreen(view))];
	stopFadeOut();
	labelsVisible = YES;
	fadeInBegan = CACurrentMediaTime();
	[icons enumerateObjectsUsingBlock:^(SBIconView *view, NSUInteger index, BOOL *stop) {
		applyAlpha(view);
		CALayer *layer = view.labelView.layer;
		animateOpacity(layer, [starts[index] floatValue], layer.opacity, 0.0, NO);
	}];
}

static void fadeLabelsOut(void) {
	if (!enabled || !labelsVisible) return;
	timerGeneration++;
	NSUInteger current = ++fadeGeneration;
	labelsVisible = NO;
	fadingOut = YES;
	NSMutableArray *layers = [NSMutableArray array];
	[CATransaction begin];
	[CATransaction setCompletionBlock:^{
		if (current != fadeGeneration) return;
		fadingOut = NO;
		// Hide the labels for real first, then drop the animation that kept them invisible.
		for (SBIconView *view in homeScreenIcons()) applyAlpha(view);
		stopFadeOut();
	}];
	for (SBIconView *view in homeScreenIcons()) {
		CALayer *layer = view.labelView.layer;
		if (!layer || isHidden(view)) continue;
		animateOpacity(layer, opacityOnScreen(view), 0.0f, 0.0, YES);
		[layers addObject:layer];
	}
	[CATransaction commit];
	fadingLayers = layers;
}

static void scheduleFadeOut(void) {
	NSUInteger current = ++timerGeneration;
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(hideDelay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
		if (current == timerGeneration) fadeLabelsOut();
	});
}

static void showLabels(void) {
	if (!enabled) return;
	if (labelsVisible) timerGeneration++; // already visible, just cancel the pending hide
	else fadeLabelsIn();
}

#pragma mark - Hooks

%group HomeScreen

%hook SBRootFolderView
- (void)scrollViewWillBeginDragging:(id)scrollView {
	%orig;
	showLabels();
}

- (void)scrollViewDidEndDragging:(id)scrollView willDecelerate:(BOOL)decelerate {
	%orig;
	if (enabled) scheduleFadeOut();
}

- (void)pageControlDidBeginScrubbing:(id)pageControl {
	%orig;
	showLabels();
}

- (void)pageControlDidEndScrubbing:(id)pageControl {
	%orig;
	if (enabled) scheduleFadeOut();
}
%end

%hook SBIconView
- (void)_applyIconLabelAlpha:(double)alpha {
	BOOL hide = shouldHide(self);
	// Leave the label to the running fade; it calls this again when it is done.
	if (hide && fadingOut) return;
	BOOL wasHidden = isHidden(self);
	[hiddenByUs setObject:@(hide) forKey:self];
	double target = hide ? 0.0 : alpha;
	%orig(target);
	if (hide || wasHidden) self.labelView.alpha = target;
}

// Called when the label is rebuilt, e.g. after a rename or wallpaper change.
- (void)_updateLabel {
	%orig;
	if (!fadingOut && isHidden(self)) applyAlpha(self);
}

// Catches icons that were just created, reused or moved.
- (void)layoutSubviews {
	%orig;
	if (![hiddenByUs objectForKey:self]) {
		[hiddenByUs setObject:@NO forKey:self];
		// The next page is often created mid-swipe: let it join the running fade-in.
		if (labelsVisible && CACurrentMediaTime() - fadeInBegan < kFadeDuration && isOnHomeScreen(self)) {
			CALayer *layer = self.labelView.layer;
			animateOpacity(layer, 0.0f, layer.opacity, fadeInBegan, NO);
		}
	}
	if (fadingOut) return;
	BOOL hide = shouldHide(self);
	if (hide != isHidden(self) || (hide && self.labelView.alpha > 0.01)) applyAlpha(self);
}
%end

%end

// Icons fly in with their labels after unlocking; hide the labels again without a touch.
%group UnlockAnimation

%hook SBCoverSheetIconFlyInAnimator
- (void)_prepareAnimation {
	if (enabled) {
		timerGeneration++;
		stopFadeOut();
		labelsVisible = YES;
		for (SBIconView *view in homeScreenIcons()) applyAlpha(view);
	}
	%orig;
}

- (void)_cleanupAnimation {
	%orig;
	if (enabled && !fadingOut) {
		labelsVisible = YES;
		scheduleFadeOut();
	}
}
%end

%end

// Fallback for unlocks without that animation, e.g. with Reduce Motion.
%group LockScreen

%hook SBLockScreenManager
- (void)lockScreenViewControllerDidDismiss {
	%orig;
	showLabels();
	if (enabled) scheduleFadeOut();
}
%end

%end

#pragma mark - Preferences

static void loadPreferences(void) {
	CFPreferencesAppSynchronize(PREFS_DOMAIN);
	id enabledValue = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("enabled"), PREFS_DOMAIN));
	id delayValue = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("hideDelay"), PREFS_DOMAIN));
	enabled = [enabledValue isKindOfClass:[NSNumber class]] ? [enabledValue boolValue] : YES;
	hideDelay = [delayValue isKindOfClass:[NSNumber class]] ? [delayValue doubleValue] : kDefaultDelay;
	if (!(hideDelay >= 0.0 && hideDelay <= 10.0)) hideDelay = kDefaultDelay;
}

static void preferencesChanged(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef info) {
	dispatch_async(dispatch_get_main_queue(), ^{
		BOOL wasEnabled = enabled;
		loadPreferences();
		if (wasEnabled && !enabled) fadeLabelsIn();
		else if (!wasEnabled && enabled) scheduleFadeOut();
	});
}

static BOOL responds(Class cls, SEL selector) {
	return cls && [cls instancesRespondToSelector:selector];
}

%ctor {
	@autoreleasepool {
		Class iconViewClass = objc_getClass("SBIconView");
		folderViewClass = objc_getClass("SBFolderView");
		rootFolderViewClass = objc_getClass("SBRootFolderView");
		// Do nothing rather than crash SpringBoard if a private method is missing.
		if (!folderViewClass || !rootFolderViewClass
			|| !responds(iconViewClass, @selector(labelView))
			|| !responds(iconViewClass, @selector(effectiveIconLabelAlpha))
			|| !responds(iconViewClass, @selector(_applyIconLabelAlpha:))
			|| !responds(iconViewClass, @selector(_updateLabel))) {
			NSLog(@"[ShyLabels17] Unsupported iOS version, not loading");
			return;
		}

		hiddenByUs = [NSMapTable mapTableWithKeyOptions:NSPointerFunctionsWeakMemory | NSPointerFunctionsObjectPointerPersonality
			valueOptions:NSPointerFunctionsStrongMemory];
		loadPreferences();
		CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL, preferencesChanged,
			PREFS_CHANGED, NULL, CFNotificationSuspensionBehaviorDeliverImmediately);

		%init(HomeScreen);
		Class flyInClass = objc_getClass("SBCoverSheetIconFlyInAnimator");
		if (responds(flyInClass, @selector(_prepareAnimation)) && responds(flyInClass, @selector(_cleanupAnimation))) {
			%init(UnlockAnimation);
		}
		if (responds(objc_getClass("SBLockScreenManager"), @selector(lockScreenViewControllerDidDismiss))) {
			%init(LockScreen);
		}
	}
}
