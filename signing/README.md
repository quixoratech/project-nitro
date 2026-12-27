# Signing

There are two identities in play, and confusing them is what produces
"invalid APK signature" on a phone that has installed the game before.

## The development identity: `nitro-dev.p12`

This file is committed on purpose.

```sh
openssl pkcs12 -in signing/nitro-dev.p12 -nokeys -passin pass:projectnitro -clcerts \
  | openssl x509 -noout -subject -fingerprint -sha256
# subject=CN = Project Nitro Dev, O = Project Nitro, C = BD
# sha256 Fingerprint=F0:55:08:C3:21:DD:74:F2:C9:41:25:A7:14:1B:52:A5:AB:68:89:A9:85:78:B1:E8:84:A1:06:B4:AE:E6:5E:62
```

alias `nitro`, password `projectnitro`, RSA 2048, valid until 2056.

Why commit a key at all: Android records the signing certificate of a package the
first time it installs it, and the *only* thing allowed to replace that package is
another APK carrying the same certificate. CI used to mint a throwaway key per
build, so every release was a different identity: installing a new APK over an
older one failed, and several OEM installers report that as
`INSTALL_PARSE_FAILED_NO_CERTIFICATES` or "invalid APK signature". A single stable
identity fixes the class of failure; the alternative is "uninstall the game, lose
your saves" on every update.

What it does not do: prove provenance. It is public, so anyone can sign an APK with
this name and version code that a phone will accept as an update. Treat it as
Android's debug keystore — convenient, not a trust anchor.

## The private identity (optional, preferred for real releases)

Set repository secrets and they win over the committed key:

| Secret | Meaning |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | `base64 -w0 your-release.jks` |
| `ANDROID_KEYSTORE_USER` | key alias, e.g. `nitro` |
| `ANDROID_KEYSTORE_PASSWORD` | keystore and key password |

The workflow reads them first, falls back to `nitro-dev.p12`, and only if neither
can be opened does it sign with a throwaway key (announced as a warning in the log
and in the release notes). The keystore is written to the runner workspace, never
committed, and dies with the runner.

## What the workflow now guarantees

1. `zipalign` runs **before** signing, never after: alignment rewrites the archive
   and would invalidate a v2/v3 signature.
2. The APK is signed with v1, v2 **and** v3, `--min-sdk-version 21`, v4 off. A
   v3-only APK is exactly what a phone answers with "no certificates".
3. `apksigner verify --verbose` is *asserted* per scheme, not merely printed.
4. The published asset is downloaded back, checksummed and verified again — a
   truncated upload or a clobbered asset fails the job instead of the phone.
5. The release notes carry the SHA-256 and the signing certificate's SHA-256, so a
   phone that refuses the file can be told apart from a bad download.

## Checklist before publishing an APK

1. `version/code` in `export_presets.cfg` is greater than the previous release.
2. The same signing identity is used as the previous release (see the certificate
   SHA-256 in the release notes).
3. `unzip -l ProjectNitro.apk` shows no `tests/` or `signing/` entries.
