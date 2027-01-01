TARGET := iphone:clang:latest:15.0
ARCHS = arm64 arm64e
include $(THEOS)/makefiles/common.mk
TWEAK_NAME = TKGlass
TKGlass_FILES = Tweak.m zstd.c
TKGlass_LIBRARIES = sqlite3
TKGlass_CFLAGS = -fobjc-arc -Werror
include $(THEOS_MAKE_PATH)/tweak.mk
