/// Browser environment detection with a safe non-web fallback.
import 'browser_environment_stub.dart'
    if (dart.library.html) 'browser_environment_web.dart' as platform;

/// True when the page is opened inside Facebook's embedded browser.
bool get isFacebookInAppBrowser => platform.isFacebookInAppBrowser;
