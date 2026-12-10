#!/usr/bin/env python3
"""Ejecutar UNA vez tras `flutter create . --org com.iqra --project-name iqra`.
Añade permisos, nombre "Iqra" y la configuración necesaria para el servidor local
del selector de región (Android: tráfico a localhost; iOS: red local). Idempotente."""
import pathlib, re

root = pathlib.Path(__file__).resolve().parent.parent
MANIFEST = root / 'android/app/src/main/AndroidManifest.xml'
PLIST = root / 'ios/Runner/Info.plist'


def patch_manifest(t: str) -> str:
    perms = ['android.permission.INTERNET',
             'android.permission.ACCESS_COARSE_LOCATION',
             'android.permission.ACCESS_FINE_LOCATION']
    add = ''.join(f'\n    <uses-permission android:name="{p}"/>' for p in perms
                  if f'"{p}"' not in t)
    if add:
        t = re.sub(r'(<manifest[^>]*>)', lambda m: m.group(1) + add, t, count=1)
    if 'xmlns:tools' not in t:
        t = t.replace('<manifest ', '<manifest xmlns:tools="http://schemas.android.com/tools" ', 1)
    for p in ('android.permission.WAKE_LOCK', 'android.permission.FOREGROUND_SERVICE',
              'android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK', 'android.permission.POST_NOTIFICATIONS'):
        if f'"{p}"' not in t:
            t = re.sub(r'(<manifest[^>]*>)', lambda m: m.group(1) + f'\n    <uses-permission android:name="{p}"/>', t, count=1)
    if 'com.ryanheise.audioservice.AudioService' not in t:
        audio = ('\n        <service android:name="com.ryanheise.audioservice.AudioService"'
                 ' android:foregroundServiceType="mediaPlayback" android:exported="true" tools:ignore="Instantiatable">'
                 '\n            <intent-filter><action android:name="android.media.browse.MediaBrowserService"/></intent-filter>'
                 '\n        </service>'
                 '\n        <receiver android:name="com.ryanheise.audioservice.MediaButtonReceiver"'
                 ' android:exported="true" tools:ignore="Instantiatable">'
                 '\n            <intent-filter><action android:name="android.intent.action.MEDIA_BUTTON"/></intent-filter>'
                 '\n        </receiver>\n    ')
        t = t.replace('</application>', audio + '</application>', 1)
    if 'usesCleartextTraffic' not in t:
        t = t.replace('<application', '<application\n        android:usesCleartextTraffic="true"', 1)
    return re.sub(r'android:label="[^"]*"', 'android:label="Iqra"', t, count=1)


def _add_before_end(t: str, xml: str) -> str:
    i = t.rfind('</dict>')
    return t[:i] + '\t' + xml + '\n' + t[i:]


def patch_plist(t: str) -> str:
    for k in ('CFBundleDisplayName', 'CFBundleName'):
        if f'<key>{k}</key>' in t:
            t = re.sub(rf'(<key>{k}</key>\s*<string>)[^<]*(</string>)', r'\1Iqra\2', t)
        else:
            t = _add_before_end(t, f'<key>{k}</key>\n\t<string>Iqra</string>')
    if 'NSLocationWhenInUseUsageDescription' not in t:
        t = _add_before_end(
            t, '<key>NSLocationWhenInUseUsageDescription</key>\n\t'
               '<string>Iqra usa tu ubicación para calcular los horarios de oración y la dirección de la Qibla.</string>')
    if 'UIBackgroundModes' not in t:
        t = _add_before_end(t, '<key>UIBackgroundModes</key>\n\t<array>\n\t\t<string>audio</string>\n\t</array>')
    if 'NSAppTransportSecurity' not in t:
        t = _add_before_end(
            t, '<key>NSAppTransportSecurity</key>\n\t<dict>\n\t\t'
               '<key>NSAllowsLocalNetworking</key>\n\t\t<true/>\n\t</dict>')
    return t


def run(path: pathlib.Path, fn):
    if not path.exists():
        print(f'No existe {path}: ¿ejecutaste flutter create?')
        return
    path.write_text(fn(path.read_text(encoding='utf-8')), encoding='utf-8')
    print(f'OK {path.relative_to(root)}')


if __name__ == '__main__':
    run(MANIFEST, patch_manifest)
    run(PLIST, patch_plist)
