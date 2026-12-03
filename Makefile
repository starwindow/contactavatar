ARCHS = arm64 arm64e
TARGET = iphone:clang:latest:15.0
THEOS_PACKAGE_SCHEME = rootless

INSTALL_TARGET_PROCESSES = contactavatar

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = YGContactVIP

YGContactVIP_FILES = Tweak.x
YGContactVIP_CFLAGS = -fobjc-arc
YGContactVIP_FRAMEWORKS = Foundation UIKit StoreKit

include $(THEOS_MAKE_PATH)/tweak.mk

after-install::
	install.exec "killall -9 contactavatar 2>/dev/null; killall -9 SpringBoard"
