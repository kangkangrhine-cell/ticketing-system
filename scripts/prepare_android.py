"""Configure a side-by-side rehearsal build after flutter create."""
from pathlib import Path
import re

root = Path(__file__).resolve().parents[1] / 'android/app'
main = root / 'src/main'
gradle = root / 'build.gradle.kts'
config = gradle.read_text()
config = re.sub(r'applicationId = "[^"]+"', 'applicationId = "com.rhineartshall.rhine_arts_hall.preview"', config)
gradle.write_text(config)
manifest = main / 'AndroidManifest.xml'
xml = manifest.read_text()
if 'android.permission.INTERNET' not in xml:
    xml = xml.replace('<application', '<uses-permission android:name="android.permission.INTERNET"/>\n    <application', 1)
if 'android:usesCleartextTraffic=' not in xml:
    xml = xml.replace('<application','<application android:usesCleartextTraffic="true" android:allowBackup="false"',1)
xml = re.sub(r'android:label="[^"]+"', 'android:label="莱茵艺术厅"', xml)
manifest.write_text(xml.replace('@mipmap/ic_launcher', '@drawable/rhine'))
(main/'res/drawable/rhine.xml').write_text("""<vector xmlns:android="http://schemas.android.com/apk/res/android"
 android:width="108dp" android:height="108dp" android:viewportWidth="108" android:viewportHeight="108">
 <path android:fillColor="#10253F" android:pathData="M0,0H108V108H0Z"/>
 <path android:strokeColor="#EBCB8F" android:strokeWidth="2.2" android:fillColor="#00000000"
 android:pathData="M24,76V49C24,8 84,8 84,49V76M30,76V49C30,16 78,16 78,49V76M24,82H84"/>
 <path android:fillColor="#F4D99F" android:pathData="M48,43L70,37V64C70,73 56,75 56,68C56,63 62,61 67,62V46L51,50V69C51,78 37,80 37,73C37,68 43,66 48,67Z"/>
</vector>""")
