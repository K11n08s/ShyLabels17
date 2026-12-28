include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = ShyLabels17
ShyLabels17_FILES = SL17RootListController.m
ShyLabels17_INSTALL_PATH = /Library/PreferenceBundles
ShyLabels17_FRAMEWORKS = UIKit
ShyLabels17_PRIVATE_FRAMEWORKS = Preferences
ShyLabels17_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/bundle.mk

internal-stage::
	$(ECHO_NOTHING)mkdir -p $(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences$(ECHO_END)
	$(ECHO_NOTHING)cp entry.plist $(THEOS_STAGING_DIR)/Library/PreferenceLoader/Preferences/ShyLabels17.plist$(ECHO_END)
