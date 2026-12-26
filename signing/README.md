# Signing

**The release keystore that used to live here (`signing/key.jks`, alias `nitro`,
password `android`) was committed to Git and must be considered public and
compromised.** Anyone with a copy can build an APK with the same package name
(`org.projectnitro.game`) and a higher `version/code`, which Android will install
as an *update* over the real game. It can never be used to prove an APK came from
you again, so it has been removed from the working tree.

Removing the file does not remove it from Git history. Treat that key as burned:
generate a new one and never commit it.

## Generate a new keystore (once, kept outside the repository)

```sh
mkdir -p ~/keys
keytool -genkeypair -v \
  -keystore ~/keys/nitro-release.jks \
  -alias nitro \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -storepass "$(cat ~/keys/nitro.pass)" \
  -keypass "$(cat ~/keys/nitro.pass)" \
  -dname "CN=Project Nitro, O=Project Nitro, C=BD"
```

Back the keystore and its password up somewhere safe (password manager, encrypted
disk). If you lose them you cannot ship an update over an installed game; if they
leak, the same is true for anyone else.

## Point the exporter at it without committing secrets

`export_presets.cfg` intentionally contains no keystore path, alias or password.
Provide them at export time, either through the Godot Android export dialog
(which stores them in `export_credentials.cfg`, already gitignored) or through
the environment variables the Android exporter reads:

```sh
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$HOME/keys/nitro-release.jks"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="nitro"
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$(cat ~/keys/nitro.pass)"

godot --headless --path . --export-release "Android" ProjectNitro.apk
```

In CI, store the keystore as a base64-encoded secret and the password as a
separate secret; never check either into the repository.

## Checklist before publishing an APK

1. `version/code` in `export_presets.cfg` is greater than the previous release.
2. The APK was signed with the release key (`apksigner verify --print-certs`).
3. The keystore used is **not** in the repository and **not** the key described at
   the top of this file.
4. `unzip -l ProjectNitro.apk` shows no `tests/` or `signing/` entries.
