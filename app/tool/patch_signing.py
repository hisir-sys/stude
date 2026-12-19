"""Adds release signing to the generated Android project.

Uses android/key.properties when it exists (the release workflow writes it from
GitHub secrets, a developer can create it locally), otherwise the debug key.
"""
import os

KTS_PROPS = (
    "val keystoreProperties = Properties().apply {\n"
    "    val f = rootProject.file(\"key.properties\")\n"
    "    if (f.exists()) load(FileInputStream(f))\n"
    "}\n\n"
    "android {"
)
KTS_SIGN = (
    "    signingConfigs {\n"
    "        create(\"release\") {\n"
    "            if (keystoreProperties.containsKey(\"storeFile\")) {\n"
    "                keyAlias = keystoreProperties[\"keyAlias\"] as String\n"
    "                keyPassword = keystoreProperties[\"keyPassword\"] as String\n"
    "                storeFile = file(keystoreProperties[\"storeFile\"] as String)\n"
    "                storePassword = keystoreProperties[\"storePassword\"] as String\n"
    "            }\n"
    "        }\n"
    "    }\n\n"
    "    buildTypes {"
)
GR_PROPS = (
    "def keystoreProperties = new Properties()\n"
    "def keystorePropertiesFile = rootProject.file(\"key.properties\")\n"
    "if (keystorePropertiesFile.exists()) { keystoreProperties.load(new FileInputStream(keystorePropertiesFile)) }\n\n"
    "android {"
)
GR_SIGN = (
    "    signingConfigs {\n"
    "        release {\n"
    "            if (keystoreProperties.containsKey('storeFile')) {\n"
    "                keyAlias keystoreProperties['keyAlias']\n"
    "                keyPassword keystoreProperties['keyPassword']\n"
    "                storeFile file(keystoreProperties['storeFile'])\n"
    "                storePassword keystoreProperties['storePassword']\n"
    "            }\n"
    "        }\n"
    "    }\n\n"
    "    buildTypes {"
)

for name in ("android/app/build.gradle.kts", "android/app/build.gradle"):
    if not os.path.exists(name):
        continue
    s = open(name).read()
    if "key.properties" in s:
        break
    if name.endswith(".kts"):
        s = "import java.io.FileInputStream\nimport java.util.Properties\n\n" + s
        s = s.replace("android {", KTS_PROPS, 1)
        s = s.replace("    buildTypes {", KTS_SIGN, 1)
        old = 'signingConfig = signingConfigs.getByName("debug")'
        new = ('signingConfig = if (keystoreProperties.containsKey("storeFile")) '
               'signingConfigs.getByName("release") else signingConfigs.getByName("debug")')
    else:
        s = s.replace("android {", GR_PROPS, 1)
        s = s.replace("    buildTypes {", GR_SIGN, 1)
        old = "signingConfig signingConfigs.debug"
        new = ("signingConfig keystoreProperties.containsKey('storeFile') "
               "? signingConfigs.release : signingConfigs.debug")
    if old not in s:
        raise SystemExit("could not find the release signingConfig line in " + name)
    s = s.replace(old, new, 1)
    open(name, "w").write(s)
    print("signing configured in", name)
    break
