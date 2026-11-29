"""Configure generated native runners; safe to run again after flutter create."""
from pathlib import Path
import re

root = Path(__file__).resolve().parents[1]

def update(relative, transform):
    path = root / relative
    if path.exists():
        old = path.read_text()
        new = transform(old)
        if new != old:
            path.write_text(new)

# LiteRT-LM's current Android native assets target Android 11+ / arm64.
for gradle in ['android/app/build.gradle.kts', 'android/app/build.gradle']:
    update(gradle, lambda s: re.sub(r'minSdk\s*(?:=\s*)?flutter.minSdkVersion', 'minSdk = 30' if gradle.endswith('.kts') else 'minSdk 30', s))
update('android/app/src/main/AndroidManifest.xml', lambda s: s if 'android.permission.INTERNET' in s else s.replace('<application', '<uses-permission android:name="android.permission.INTERNET"/>\n    <application', 1))
update('android/app/src/main/AndroidManifest.xml', lambda s: s.replace('android:label="pocket_lab"', 'android:label="Pocket Lab"'))
# Apple-Silicon macOS is supported by the native LiteRT-LM bundle.
update('macos/Runner.xcodeproj/project.pbxproj', lambda s: re.sub(r'MACOSX_DEPLOYMENT_TARGET = [0-9.]+;', 'MACOSX_DEPLOYMENT_TARGET = 14.0;', s))
update('ios/Runner.xcodeproj/project.pbxproj', lambda s: re.sub(r'IPHONEOS_DEPLOYMENT_TARGET = [0-9.]+;', 'IPHONEOS_DEPLOYMENT_TARGET = 16.0;', s))
for name in ['macos/Podfile', 'ios/Podfile']:
    target = "platform :osx, '14.0'" if name.startswith('macos') else "platform :ios, '16.0'"
    update(name, lambda s: re.sub(r"#?\s*platform :(?:osx|ios), '[0-9.]+'", '\n' + target, s))
update('ios/Podfile', lambda s: s.replace('use_frameworks!', 'use_frameworks! :linkage => :static') if 'use_frameworks! :linkage' not in s else s)
for name in ['macos/Runner/DebugProfile.entitlements', 'macos/Runner/Release.entitlements']:
    def network(s):
        entries = ''
        if 'com.apple.security.network.client' not in s:
            entries += '\n\t<key>com.apple.security.network.client</key>\n\t<true/>\n'
        if 'com.apple.security.files.user-selected.read-only' not in s:
            entries += '\n\t<key>com.apple.security.files.user-selected.read-only</key>\n\t<true/>\n'
        return s.replace('</dict>', entries + '</dict>', 1)
    update(name, network)
update('macos/Runner/Configs/AppInfo.xcconfig', lambda s: re.sub(r'PRODUCT_NAME = .*', 'PRODUCT_NAME = Pocket Lab', s))
update('ios/Runner/Info.plist', lambda s: s.replace('<string>pocket_lab</string>', '<string>Pocket Lab</string>'))
# No web inference setup is installed: this build intentionally exposes a UI
# preview in browsers. The app never initializes the inference engine on web.
print('Configured Android, iOS and macOS runners. Web is UI preview only.')
