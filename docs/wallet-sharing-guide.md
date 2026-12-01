# Wallet Sharing Technical Guide

## Preface

The Wallet SDK **requires a set of certificates** when the **sharing** feature is **enabled**.

> **_Note:_** Wallet Sharing is a feature that requires an environment that supports it. Each environment requires **their own set** of certificates.

## Introduction

Each certificate is expected to be encoded in a [PEM format](https://en.wikipedia.org/wiki/Privacy-Enhanced_Mail). The One Login app uses an "Asset Catalog", namely `Certificates.xcassets` to store each certificate (e.g. `root-ca-2026-v2.pem`) as a data file.

By using an Assset Catalog to store the certificates, the One Login app piggybacks on Xcode's support to [copy the catalog as a resource](https://developer.apple.com/documentation/xcode/customizing-the-build-phases-of-a-target#Copy-files-to-the-finished-product) in the One Login app bundle by default and make each certificate available to be loaded at runtime as data.

With an Asset Catalog[^1], certificates can be both qualified and grouped by their respective environment, identified by creating a [namespace](https://developer.apple.com/videos/play/wwdc2018/227/?time=2074) in the asset catalog.


## Add the certificates for an environment using a `namespace` in the Asset Catalog

By creating a `namespace` in the Asset Catalog to identify an environment, every certificate added under that `namespace` can be loaded by the One Login app built with the respective build configuration[^2].

![Screenshot of the the `Certificate.xcassets` catalog that show a certificate added under the **integration** `namespace`](assets/wallet-sharing-guide/assets-catalog.png)

> **_Note:_** The fully qualified name, `namespace` + `filename`, of a certificate [must be unique](https://developer.apple.com/library/archive/documentation/Xcode/Reference/xcode_ref-Asset_Catalog_Format/FolderStructure.html#//apple_ref/doc/uid/TP40015170-CH33-SW4) **across all the asset catalogs** (e.g. `Assets.xcassets`, `Certificates.xcassets`) and **across all asset types** that are included in the One Login app bundle.


A `namespace` **must** match the name of the "Build Configuration" (i.e. [$(CONFIGURATION)](https://developer.apple.com/documentation/xcode/build-settings-reference#CONFIGURATION])".

> **_Alert:_** The name of the `namespace` **must be in lowercase**.

As of today, the available build configurations are:
* debug
* build
* staging
* integration
* release

![Screenshot of the Xcode One Login project showing the existing configurations](assets/wallet-sharing-guide/configurations.png)

> **_Note:_** The One Login project is configured to use a [build configuration](https://developer.apple.com/documentation/xcode/adding-a-build-configuration-file-to-your-project) per environment. Effectively, a build configuration identifies the environment which in turn qualifies the certificates used by the One Login app at runtime.

## Configure wallet sharing

> **_Alert:_** Ensure you have added the certificates for an environment in the `Certificates.xcassets` Asset Catalog.

Once the certificates have been added to the Asset Catalog, use the corresponding[^3] `Info.plist` to **enable sharing** and **identify the certificates** required by the respective environment.

![Screenshot of the Xcode One Login workspace showing the existing property list files. Also shows the entries under the `Wallet` key to configure sharing.](assets/wallet-sharing-guide/property-file.png)

Under the `Wallet` key in the `Info.plist`, there are two entries:
* `Feature Flags`: An array of `String`s each identifying the Wallet SDK feature to enable. The absence of a feature flag indicates that feature is false; while its presence in the array indicates the feature should be enabled. To enable sharing, add `sharing` as of the them items in the array.
* `Trusted Certificate Names`: An array of `String`s each identifying the **filename** of the certificate under which it has been added in the Asset Catalog (e.g. `root-ca-2026-v2.pem`).

The code will use the fully qualified name, `namespace` + `filename`, of a certificate (e.g. `integration\root-ca-2026-v2.pem`) passed as a name to the [`NSDataAsset`](https://developer.apple.com/documentation/uikit/nsdataasset/init(name:)) initialiser.

|Key|Value|
| --- | --- |
|Feature Flags|sharing|
|Trusted Certificate Names|root-ca-2026-v2.pem|

> **_Alert:_** When `sharing` is present, you **must** add at least one certificate in the asset catalog and list its name in the `Info.plist`. Enabling `sharing` yet failing to name any certificate may lead to unexpected behaviour in the Wallet SDK. Listing a certificate name but omitting `sharing` is undefined.


## Debugging

All of the assets across the catalogs are "compiled' to an `Assets.car` file which is copied in the One Login app bundle. You can use the following command line tools to debug issues and/or validate the certificates present in the `Assets.car` file.


### assetutil

> **_Note_:** process asset catalog .car files

As an example, you can print the "metadata" of the `Assets.car` file to confirm the presence of a certificate.

e.g.
Assuming you have build the app using the `Debug` configuration, targeting the `iPhone Simulator`:

```bash
assetutil --info ~/Library/Developer/Xcode/DerivedData/OneLogin-hgityyynzqdilodrqfutdysavkrp/Build/Products/Debug-iphonesimulator/OneLogin.app/Assets.car | grep -i "root-ca-2026-v2.pem"
```

Will print the following entry:

```bash
"Name" : "integration\/root-ca-2026-v2.pem",
```

> **_Note:_** The `OneLogin-hgityyynzqdilodrqfutdysavkrp` may be different in your environment.

### strings

> **_Note:_** strings - find the printable strings in a object, or other binary, file

The certificate data is stored within the  `Assets.car`. You can use the `string` command to print the PEM string.


e.g.
To match the begining of a certificate string and match 14 lines

```bash
strings -a ~/Library/Developer/Xcode/DerivedData/OneLogin-hgityyynzqdilodrqfutdysavkrp/Build/Products/Debug-iphonesimulator/OneLogin.app/Assets.car | grep -i "^-----BEGIN CERTIFICATE-----$" -A 14
```


Will print hte following entry:
```bash
-----BEGIN CERTIFICATE-----
MIICTDCCAdKgAwIBAgIQfeCkdRR7TjhHlBtDU/aMRTAKBggqhkjOPQQDAzBnMQsw
CQYDVQQGEwJHQjEjMCEGA1UECgwaR292ZXJubWVudCBEaWdpdGFsIFNlcnZpY2Ux
MzAxBgNVBAMMKkdPVlVLIE1vYmlsZSBXYWxsZXQgVmVyaWZpZXIgUm9vdCBDQSBb
SU5UXTAeFw0yNjEwMDUxMDUzNDJaFw0zNjEwMDUxMTUzNDJaMGcxCzAJBgNVBAYT
AkdCMSMwIQYDVQQKDBpHb3Zlcm5tZW50IERpZ2l0YWwgU2VydmljZTEzMDEGA1UE
AwwqR09WVUsgTW9iaWxlIFdhbGxldCBWZXJpZmllciBSb290IENBIFtJTlRdMHYw
EAYHKoZIzj0CAQYFK4EEACIDYgAEl2JHxdb5g6QRYcEv/NT3YyUPrpvnA4kg7nXO
Lh0nMoUzQFgncoEURTikORnuTyYlDlEUjQH6BvcF6OOjjxZoRP9Ntfn61B6RcRNo
ESGJEAVkGjNmbbLYzyg/DRAmi8IBo0MwQTAPBgNVHRMBAf8EBTADAQH/MB0GA1Ud
DgQWBBT+/o2tagVLgYMHTCoFMPXiei8sKjAPBgNVHQ8BAf8EBQMDBwYAMAoGCCqG
SM49BAMDA2gAMGUCMG2Mimqr3vwRlsARBIrX8uM0802Hp5XY24uPsaOY4aSzfFkZ
dkl3TjVojPO266eL5gIxAJjjeeOheSupr/3vDeQcKi9HxQ0RWJMq8lPfsGu3/xQy
Ej0SbsljPXgGSEsIQrc+3A==
-----END CERTIFICATE-----
```


## References
* [NSDataAsset](https://developer.apple.com/documentation/uikit/nsdataasset), NSDataAsset - An object from a data set type stored in an asset catalog.
* [Optimizing App Assets](https://developer.apple.com/videos/play/wwdc2018/227/?time=2074), Apple, WWDC 2018
* [Managing assets with asset catalogs](https://developer.apple.com/documentation/xcode/managing-assets-with-asset-catalogs), Xcode, Asset management, Managing assets with asset catalogs
* [swift-certificates](https://github.com/apple/swift-certificates), A library for working with X.509 certificates.
* [TD : Sharing | Reader Auth Certificate Provisioning](https://govukverify.atlassian.net/wiki/spaces/DCMAW/pages/6978176952/TD+Sharing+Reader+Auth+Certificate+Provisioning)


[^1]: Using an Asset Catalog neither requires a directory structure to group certificates by their configuration nor come up with a unique naming convention to qualify them. An Asset Catalog is also natively supported by a build phase. The alternative would require an extraneous script to identify and copy the correct certificate in the One Login app bundle.
[^2]: The One Login app uses a number of build configurations, each typically used to target a different environment (e.g. the `build` configuration builds the app for the `build` environment, the `staging` configuration for the `staging` environment, so does `integration` and `release`). Each app bundle is expected to use a different set of certificates as requried by the respective environment.
[^3]: The One Login app uses a different `plist` file for every "Build Configuration" (i.e. environment). 
