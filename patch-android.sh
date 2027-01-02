#!/usr/bin/env bash
# Menyesuaikan proyek Android hasil `npx cap add android`:
# landscape, layar penuh sungguhan (area poni/kamera + bilah navigasi), ikon opsional, versi.
set -euo pipefail
RES=android/app/src/main/res
MAN=android/app/src/main/AndroidManifest.xml

# 1) Kunci landscape (game dirancang landscape; di portrait hanya muncul overlay "putar HP")
if ! grep -q 'screenOrientation' "$MAN"; then
  sed -i 's#android:name="\.MainActivity"#android:name=".MainActivity"\n            android:screenOrientation="sensorLandscape"#' "$MAN"
fi

# 2) Tema layar penuh tanpa bilah status
STY="$RES/values/styles.xml"
if ! grep -q 'windowFullscreen' "$STY"; then
  sed -i 's#<item name="windowNoTitle">true</item>#<item name="windowNoTitle">true</item>\n        <item name="android:windowFullscreen">true</item>#' "$STY"
fi

# 2b) Area poni/kamera diatur sejak jendela dibuat; latar jendela hitam (bawaan tema gelap = abu-abu #303030)
if ! grep -q 'windowLayoutInDisplayCutoutMode' "$STY"; then
  sed -i 's#\(<style name="AppTheme\.NoActionBar[^>]*>\)#\1\n        <item name="android:windowLayoutInDisplayCutoutMode">shortEdges</item>#' "$STY"
  sed -i 's#\(<style name="AppTheme\.NoActionBar" [^>]*>\)#\1\n        <item name="android:windowBackground">@android:color/black</item>#' "$STY"
fi
# HP Xiaomi/Redmi memotong area kamera kecuali aplikasi menyatakannya sendiri
if ! grep -q 'notch.config' "$MAN"; then
  sed -i 's#</application>#    <meta-data android:name="notch.config" android:value="portrait|landscape" />\n    </application>#' "$MAN"
fi

# 3) Layar penuh sungguhan: gambar sampai ke area poni/kamera dan sembunyikan bilah navigasi.
#    Tanpa ini Android menyisakan strip abu-abu di sisi poni dan strip hitam di sisi tombol navigasi.
MA=$(find android/app/src/main/java -name MainActivity.java | head -n1)
PKG=$(grep -m1 '^package ' "$MA" | sed 's/package \(.*\);/\1/')
cat > "$MA" <<JAVA
package $PKG;

import android.os.Build;
import android.os.Bundle;
import android.view.WindowManager;
import androidx.core.view.WindowCompat;
import androidx.core.view.WindowInsetsCompat;
import androidx.core.view.WindowInsetsControllerCompat;
import com.getcapacitor.BridgeActivity;

public class MainActivity extends BridgeActivity {
  @Override
  public void onCreate(Bundle savedInstanceState) {
    super.onCreate(savedInstanceState);
    if (Build.VERSION.SDK_INT >= 28) {
      WindowManager.LayoutParams lp = getWindow().getAttributes();
      lp.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES;
      getWindow().setAttributes(lp);
    }
    // tanpa ini isi aplikasi tetap digeser menjauhi kamera dan latar jendela terlihat sebagai strip
    WindowCompat.setDecorFitsSystemWindows(getWindow(), false);
    getWindow().getDecorView().setBackgroundColor(0xFF000000);
    hideSystemBars();
  }

  @Override
  public void onWindowFocusChanged(boolean hasFocus) {
    super.onWindowFocusChanged(hasFocus);
    if (hasFocus) hideSystemBars();
  }

  private void hideSystemBars() {
    WindowInsetsControllerCompat c = WindowCompat.getInsetsController(getWindow(), getWindow().getDecorView());
    c.setSystemBarsBehavior(WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE);
    c.hide(WindowInsetsCompat.Type.systemBars());
  }
}
JAVA

# 4) Ikon (opsional): hanya bila folder resources/icon ada
if [ -d resources/icon ]; then
  rm -rf "$RES"/mipmap-anydpi-v26
  for d in resources/icon/mipmap-*; do
    [ -d "$d" ] || continue
    n=$(basename "$d"); mkdir -p "$RES/$n"; cp "$d"/*.png "$RES/$n/"
  done
fi

# 5) Splash polos (opsional): hanya bila resources/splash.png ada
if [ -f resources/splash.png ]; then
  find "$RES" -name 'splash.png' -exec cp resources/splash.png {} \;
fi

# 6) Versi aplikasi
GR=android/app/build.gradle
VC="${GITHUB_RUN_NUMBER:-1}"
sed -i "s/versionCode [0-9]*/versionCode $VC/; s/versionName \"[^\"]*\"/versionName \"8.0.$VC\"/" "$GR"
echo "Patch Android selesai (versionCode $VC)"
