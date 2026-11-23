TARGET := iphone:clang:16.5:8.0
ARCHS := armv7
include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = MyVPSControl
MyVPSControl_FILES = App/main.m App/VPSAppDelegate.m \
	Domain/VPSProfile.m Domain/VPSHealth.m \
	Data/VPSStore.m Data/VPSKeyStore.m Data/VPSKeyImport.m Data/VPSReadingStore.m \
	Infrastructure/SSH/VPSProcess.m Infrastructure/SSH/VPSSSHError.m \
	Infrastructure/SSH/VPSHostTrust.m Infrastructure/SSH/VPSMetricsParser.m \
	Infrastructure/SSH/VPSRemoteCommands.m Infrastructure/SSH/VPSSSHClient.m \
	Design/VPSPalette.m Design/VPSTabIcon.m Design/VPSStatusCell.m \
	Features/Fleet/VPSServersController.m Features/Fleet/VPSFleetSection.m \
	Features/Alerts/VPSAlertsController.m Features/Settings/VPSSettingsController.m \
	Features/Profiles/VPSProfileController.m Features/Server/VPSDetailController.m \
	Features/Server/VPSResourceActions.m Features/Server/VPSLogsController.m
MyVPSControl_FRAMEWORKS = UIKit Foundation Security
MyVPSControl_CFLAGS = -fobjc-arc -Wno-deprecated-declarations \
	-IApp -IDomain -IData -IInfrastructure/SSH -IDesign \
	-IFeatures/Fleet -IFeatures/Alerts -IFeatures/Settings -IFeatures/Profiles -IFeatures/Server
MyVPSControl_CODESIGN_FLAGS = -SMyVPSControl.entitlements
MyVPSControl_RESOURCE_FILES = Info.plist Icon-72.png Icon-72@2x.png Icon-76.png Icon-76@2x.png
MyVPSControl_BUNDLE_IDENTIFIER = com.taisendev.myvpscontrol
include $(THEOS_MAKE_PATH)/application.mk
