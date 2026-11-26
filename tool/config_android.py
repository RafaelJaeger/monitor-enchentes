"""Ajusta o projeto gerado pelo flutter create (rodar na raiz)."""
from pathlib import Path

kts = Path('android/app/build.gradle.kts')
gradle = kts if kts.exists() else Path('android/app/build.gradle')
if 'desugar_jdk_libs' not in gradle.read_text():
    flag = 'isCoreLibraryDesugaringEnabled = true' if kts.exists() else 'coreLibraryDesugaringEnabled true'
    with gradle.open('a') as f:
        f.write('\nandroid {\n    compileOptions {\n        ' + flag + '\n    }\n}\n'
                'dependencies {\n    add("coreLibraryDesugaring", "com.android.tools:desugar_jdk_libs:2.1.4")\n}\n')

manifest = Path('android/app/src/main/AndroidManifest.xml')
texto = manifest.read_text()
for nome in ('INTERNET', 'POST_NOTIFICATIONS'):
    linha = f'<uses-permission android:name="android.permission.{nome}"/>'
    if linha not in texto:
        texto = texto.replace('<application', linha + '\n    <application', 1)
texto = texto.replace('android:label="monitor_enchentes"', 'android:label="Monitor de Enchentes"')
manifest.write_text(texto)
