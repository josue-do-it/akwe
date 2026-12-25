import shutil
shutil.copy('native/MainActivity.kt', 'android/app/src/main/kotlin/bj/akwe/akwe/MainActivity.kt')
p = 'android/app/src/main/AndroidManifest.xml'
s = open(p).read()
perms = ''.join(f'<uses-permission android:name="android.permission.{n}"/>\n    ' for n in ['READ_SMS', 'RECEIVE_SMS', 'POST_NOTIFICATIONS', 'RECEIVE_BOOT_COMPLETED'])
receiver = '''<receiver android:name=".Alerts" android:exported="true">
            <intent-filter>
                <action android:name="android.provider.Telephony.SMS_RECEIVED"/>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
            </intent-filter>
        </receiver>
    </application>'''
open(p, 'w').write(s.replace('<application', perms + '<application', 1).replace('</application>', receiver))
