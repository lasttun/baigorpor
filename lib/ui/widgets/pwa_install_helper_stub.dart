bool isPwaStandalone() => false;
bool isPwaInstalled() => false;
bool canPromptPwaInstall() => false;
bool isMobileIosSafariContext() => false;
bool isMobileInAppBrowser() => false;
Future<String> triggerPwaInstallPrompt() async => 'unavailable';
void subscribePwaInstallChange(void Function() onChange) {}
