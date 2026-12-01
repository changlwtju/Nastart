# Nastart 第三方许可审计

核对日期为 2026-11-26。范围是 iOS 主 App 的 SwiftPM 锁文件、CocoaPods 锁文件、本地包及实际进入 Release 的内嵌组件。仓库中的 Apple TV 锁文件也作了交叉核对。供应商预编译件缺少可核实的字段时，清单标出证据边界。 [iOS SwiftPM 锁文件](../../ios/Nastart/Nastart.xcworkspace/xcshareddata/swiftpm/Package.resolved) · [iOS CocoaPods 锁文件](../../ios/Nastart/Podfile.lock) · [Apple TV 锁文件](../../tvos/NastartTV/NastartTV.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved)

## KSPlayer、FFmpegKit 与 MobileVLCKit

**KSPlayer 当前按 GPL v3 处理。** Nastart 使用本地 SwiftPM 快照。快照的 `LICENSE` 是 GPL v3，英文和中文 README 都说明默认 GPL，并明确要求分发使用该默认许可的项目时提供项目源码。两个 podspec 的 `MIT` 和 `1.1.0` 与当前快照的授权声明及纳入方式冲突。当前 iOS target 通过本地 SwiftPM 链接 KSPlayer 和其 DisplayCriteria target，审计用仓库快照标识。两个 podspec 的许可元数据需由上游权利人核对并更正，当前本地文件保留供来源追溯。DisplayCriteria 位于同一包内，未找到独立覆盖整个 target 的 MIT 授权正文。 [GPL 正文](../../ios/Nastart/Packages/KSPlayer/LICENSE) · [README](../../ios/Nastart/Packages/KSPlayer/README.md#license) · [SwiftPM 清单](../../ios/Nastart/Packages/KSPlayer/Package.swift) · [KSPlayer podspec](../../ios/Nastart/Packages/KSPlayer/KSPlayer.podspec) · [DisplayCriteria podspec](../../ios/Nastart/Packages/KSPlayer/DisplayCriteria.podspec)

**FFmpegKit 6.1.4 当前按 GPL v3 处理。** 此处是 kingslay 的包。锁定版本的 `LICENSE` 是 GPL v3，README 说明默认包含 Samba 的 libsmbclient，构建 FFmpeg/mpv 时开启 GPL。FFmpeg 官方也说明，与 GPL v3 的 libsmbclient 组合需要同时启用 GPL 和版本 3。Nastart 使用 FFmpegKit target，mpv 属于该包的其他产品。README 提到另有付费 LGPL 构建，FFmpeg 上游对自身代码的授权仍见其官方许可说明。 [锁定 LICENSE](https://github.com/kingslay/FFmpegKit/blob/c32be9bfb628042737ad3ef622e930c5c7b15954/LICENSE) · [锁定 README](https://github.com/kingslay/FFmpegKit/blob/c32be9bfb628042737ad3ef622e930c5c7b15954/README.md#license) · [FFmpeg 官方许可](https://ffmpeg.org/legal.html) · [FFmpeg 外部库条款](https://ffmpeg.org/doxygen/7.0/md_LICENSE.html)

**MobileVLCKit 3.7.3 的 CocoaPods 声明和随附文本均为 LGPL v2.1。** Podspec 指向官方归档 `MobileVLCKit-3.7.3-319ed2c0-79128878.tar.xz`。SDK 内的 LibVLC 为 3.0.23，内嵌 FFmpeg 为 4.4.5，该二进制中的 libavutil、libavformat 和 libavcodec 许可字符串报告 LGPL v2.1 或更高版本。这是另一份媒体代码，单独于 KSPlayer 所用的 FFmpegKit 记录。LGPL v2.1 §6 涉及附带许可与声明、库及修改的源码、用户修改与调试所需的反向工程，以及适用的替换或重链接机制。iOS 动态 framework 的存在本身无法确认这些条件已经满足。 [VideoLAN 说明](https://images.videolan.org/vlc/libvlc.html) · [CocoaPods 规格](https://cdn.cocoapods.org/Specs/b/f/7/MobileVLCKit/3.7.3/MobileVLCKit.podspec.json) · [LGPL v2.1 §6](https://www.gnu.org/licenses/old-licenses/lgpl-2.1.html#SEC6)

### iOS 分发的三种选择

| 选择 | 对当前 App 的含义 |
| --- | --- |
| 按 GPL 分发 | 以当前链接关系及作者声明，按 GPL v3 组合程序考虑。向二进制接收者提供对应源码，包含项目相关源码、已集成 GPL 组件的修改和必要的构建脚本。核对 GPL v3 §§5–6、10、12，尤其是适用的安装信息和禁止附加限制条款，以及 App Store 或 TestFlight 的实际许可、签名和分发方式。 |
| 取得作者的 LGPL 付费版 | 以书面条款及实际交付构建确认覆盖 KSPlayer、FFmpegKit 和随附组件。付费 FAQ 或仓库内附带的另一份许可正文不足以证明当前二进制已换授权。按实际 LGPL 版本核对库源码、修改、通知和重链接义务。 |
| 替换依赖 | 用授权满足目标分发方式的组件替换，并重新核查实际链接图、传递依赖和功能回归。 |

当前致谢页、包内许可和审计证据可以辅助分发核对。GPL 组合程序的对应源码和实际发布渠道条件仍取决于用户选择。 [GPL v3 正文](https://www.gnu.org/licenses/gpl-3.0.html) · [FSF 链接 FAQ](https://www.gnu.org/licenses/gpl-faq.html) · [Apple 标准 EULA](https://www.apple.com/legal/internet-services/itunes/dev/stdeula/)

### MobileVLCKit 的 `fstatfs`

对 iOS arm64 的 `MobileVLCKit.framework` 反汇编确认，`_FileOpen` 和 `_FileControl` 调用 `_fstatfs`。同一 LibVLC 修订的文件访问实现读取 `MNT_LOCAL` 标志来选择预读及缓冲策略。该调用属于 SDK 内部文件系统判断。主 App 自身磁盘容量用途没有从这条调用推导。SDK 的 required-reason 归属继续单独记录。 [VLC 固定修订文件访问实现](https://github.com/videolan/vlc/blob/79128878ddb2c280bbb6c89c76a46b31a80ade1c/modules/access/file.c) · [Apple Required Reason API 说明](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api)

## SwiftPM、CocoaPods 和本地包

SwiftPM 固定修订可由锁文件逐项核对。表中许可正文或文件头路径相对于该 checkout。

| 名称 | 版本 | 许可 | 来源与证据 |
| --- | --- | --- | --- |
| FFmpegKit | 6.1.4 | GPL v3 | `kingslay/FFmpegKit` · `LICENSE`、`README.md` |
| Get | 2.2.1 | MIT | `kean/Get` · `LICENSE` |
| Jellyfin SDK（JellyfinAPI） | 2.1.0 | MPL-2.0 | `jellyfin/jellyfin-sdk-swift` · 锁定修订的 `Sources/PassthroughAPIClientDelegate.swift` 等文件头。该修订无根级 LICENSE，包内附 Mozilla 正文。 |
| swift-asn1 | 1.7.3 | Apache-2.0 | `apple/swift-asn1` · `LICENSE.txt`、`NOTICE.txt`。已解析，iOS 构建图无对应 target。 |
| swift-atomics | 1.3.1 | Apache-2.0 + Swift Runtime Library Exception | `apple/swift-atomics` · `LICENSE.txt` |
| swift-collections | 1.7.1 | Apache-2.0 + Swift Runtime Library Exception | `apple/swift-collections` · `LICENSE.txt` |
| swift-crypto | 3.15.1 | Apache-2.0 | `apple/swift-crypto` · `LICENSE.txt`、`NOTICE.txt`。Apple 平台 Crypto target 走 CryptoKit，BoringSSL 子目标没有进入 iOS 构建图。 |
| swift-nio | 2.103.0 | Apache-2.0 | `apple/swift-nio` · `LICENSE.txt`、`NOTICE.txt`。CNIOLLHTTP 9.3.0 为另附 MIT 的子目标，iOS 构建图无该 target。 |
| swift-nio-ssh | 0.11.0 | Apache-2.0 | `apple/swift-nio-ssh` · `LICENSE.txt` |
| swift-nio-transport-services | 1.28.0 | Apache-2.0 | `apple/swift-nio-transport-services` · `LICENSE.txt` |
| swift-system | 1.8.1 | Apache-2.0 + Swift Runtime Library Exception | `apple/swift-system` · `LICENSE.txt`。已解析，iOS 构建图无对应 target。 |
| KSPlayer | 仓库快照 `2f83dfb2` | GPL v3 | [本地包](../../ios/Nastart/Packages/KSPlayer/Package.swift) |
| DisplayCriteria | 仓库快照 `2f83dfb2` | 随 KSPlayer GPL v3 处理 | 同一本地包的 `Sources/DisplayCriteria` |
| LibSMB2（libsmb2） | 4.0.0 | LGPL-2.1-or-later | `ios/Nastart/Packages/LibSMB2` · `COPYING`、`LICENCE-LGPL-2.1.txt` 和 vendored 版本头。构建使用 `lib` 与 `include`。 |
| UDFRead（libudfread） | 1.2.0 | LGPL-2.1-or-later | `ios/Nastart/Packages/UDFRead` · `README.md`、`COPYING` 和 `udfread.c` 文件头。NastartUDF 包装层由本项目维护。 |
| NetworkMedia | 仓库快照 `2f83dfb2` | Nastart 自有源码 | [本地包](../../ios/Nastart/Packages/NetworkMedia/Package.swift) · 其 LibSMB2 依赖已列。 |
| MobileVLCKit | 3.7.3 | LGPL v2.1 | `ios/Nastart/Pods/MobileVLCKit/COPYING.txt` 与 CocoaPods 生成的主 target 致谢 plist。 |

Apple TV 的 SwiftPM 锁文件只固定同一 FFmpegKit 修订，另经本地包使用 KSPlayer、DisplayCriteria、NetworkMedia 和 LibSMB2。下方原生组件盘点与致谢页面验证使用 iOS 产物。

## FFmpegKit 原生组件

iOS 中的原生代码主要静态进入 KSPlayer framework，Release 包同时含 SwiftPM 复制的同名框架壳。以下版本依据锁定的二进制头文件、可读版本字符串或锁定配方。独立运行工具、macOS 专用 libbluray、libmpv 产品和仅用于构建测试的工具未计为 iOS App 组件。Shaderc 和 MoltenVK 的嵌套源码修订在预编译件未附清单的地方标为待核实。 [FFmpegKit 锁定清单](https://github.com/kingslay/FFmpegKit/blob/c32be9bfb628042737ad3ef622e930c5c7b15954/Package.swift) · [锁定构建配方](https://github.com/kingslay/FFmpegKit/tree/c32be9bfb628042737ad3ef622e930c5c7b15954/Plugins/BuildFFmpeg) · [Shaderc v2024.0 DEPS](https://github.com/google/shaderc/blob/v2024.0/DEPS)

| 组件 | 版本 | 许可 | 来源与证据 |
| --- | --- | --- | --- |
| FFmpeg | 6.1.1 | GPL v3 | `Sources/Libavutil.xcframework` · `ffversion.h`、构建开关与 Samba 链接 |
| libavcodec | 60.31.102 | GPL v3 | `Sources/Libavcodec.xcframework` · iOS 头文件 |
| libavdevice | 60.3.100 | GPL v3 | `Sources/Libavdevice.xcframework` · iOS 头文件 |
| libavfilter | 9.12.100 | GPL v3 | `Sources/Libavfilter.xcframework` · iOS 头文件 |
| libavformat | 60.16.100 | GPL v3 | `Sources/Libavformat.xcframework` · iOS 头文件 |
| libavutil | 58.29.100 | GPL v3 | `Sources/Libavutil.xcframework` · iOS 头文件 |
| libswresample | 4.12.100 | GPL v3 | `Sources/Libswresample.xcframework` · iOS 头文件 |
| libswscale | 7.5.100 | GPL v3 | `Sources/Libswscale.xcframework` · iOS 头文件 |
| Little CMS | 2.16 | MIT | `Sources/lcms2.xcframework` · `LCMS_VERSION` |
| dav1d | 1.1.0 | BSD-2-Clause | `Sources/libdav1d.xcframework` · BuildFFmpeg 固定版本 |
| libplacebo | 6.338.2 | LGPL-2.1-or-later | `Sources/libplacebo.xcframework` · 头文件 6.338、构建版本 v6.338.2 |
| SRT | 1.5.3 | MPL-2.0 | `Sources/libsrt.xcframework` · `SRT_VERSION_STRING` |
| FreeType | 2.13.2 | FTL OR GPL-2.0 | `Sources/libfreetype.xcframework` · FreeType 头文件 |
| FriBidi | 1.0.12 | LGPL-2.1-or-later | `Sources/libfribidi.xcframework` · `FRIBIDI_VERSION` |
| HarfBuzz | 5.3.1 | Old MIT | `Sources/libharfbuzz.xcframework` · `HB_VERSION_STRING` |
| libass | 0.17.1 | ISC | `Sources/libass.xcframework` · `LIBASS_VERSION` |
| Fontconfig | 2.14.2 | MIT-style and per-file notices | `Sources/libfontconfig.xcframework` · fontconfig.h、上游 COPYING |
| GMP | 6.2.1 | LGPL-3.0-or-later OR GPL-2.0-or-later | `Sources/gmp.xcframework` · KSPlayer 二进制构建路径 |
| Nettle | 3.9.1 | LGPL-3.0-or-later OR GPL-2.0-or-later | `Sources/nettle.xcframework` · BuildFFmpeg 固定版本 |
| Hogweed | 3.9.1 | LGPL-3.0-or-later OR GPL-2.0-or-later | `Sources/hogweed.xcframework` · Nettle 公钥组件 |
| GnuTLS | 3.8.3 | LGPL-2.1-or-later | `Sources/gnutls.xcframework` · KSPlayer 二进制版本字符串 |
| libtasn1 | 待核实 | LGPL-2.1-or-later | GnuTLS ASN.1 实现 · 二进制包含 libtasn1 相关符号与文本，版本待核实 |
| Samba libsmbclient | 4.15.13 | GPL-3.0-or-later | `Sources/libsmbclient.xcframework` · Samba 版本头与 libsmbclient.h 文件头 |
| talloc | 2.3.3 | LGPL-3.0-or-later | Samba 4.15.13 `lib/talloc` · talloc.h、wscript 和 _talloc_free 符号 |
| tdb | 1.4.4 | LGPL-3.0-or-later | Samba 4.15.13 `lib/tdb` · tdb.h、wscript 和 tdb_open 符号 |
| tevent | 0.11.0 | LGPL-3.0-or-later | Samba 4.15.13 `lib/tevent` · tevent.h、wscript 和 tevent_context_init 符号 |
| ldb | 2.4.4 | LGPL-3.0-or-later | Samba 4.15.13 `lib/ldb` · ldb.h、wscript 和 ldb_init 符号 |
| Heimdal | Samba 4.15.13 | BSD-3-Clause and per-file notices | Samba `source4/heimdal` · krb5_init_context、hx509 等符号和版本字符串 |
| popt | Samba 4.15.13 | MIT | Samba `third_party/popt` · COPYING 与 poptGetContext 符号 |
| ZVBI | 0.2.42 | GPL/LGPL and per-file notices | `Sources/libzvbi.xcframework` · KSPlayer 二进制构建路径、上游 COPYING |
| MoltenVK | 1.2.8 | Apache-2.0 | `Sources/MoltenVK.xcframework` · 静态库与 BuildFFmpeg 固定 tag |
| SPIRV-Cross | 待核实 | Apache-2.0 | MoltenVK 的着色器转换依赖 · 精确内嵌修订待核实 |
| shaderc | 2024.0 | Apache-2.0 | `Sources/libshaderc_combined.xcframework` · 锁定构建配方 |
| glslang | 14.0.0 | BSD-3-Clause / per-file notices | shaderc_combined · KSPlayer 二进制 GLSL 编译器版本字符串与 glslang LICENSE |
| SPIRV-Tools | 待核实 | Apache-2.0 | shaderc_combined · shaderc v2024.0 DEPS 为 `04896c46`，实际内嵌修订待核实 |
| SPIRV-Headers | 待核实 | MIT / per-file notices | shaderc 构建输入 · v2024.0 DEPS 为 `8b246ff7`，实际内嵌修订待核实 |

Samba 表内四个子库的版本取自固定发布的 `wscript`，许可由对应文件头确认。Heimdal 和 popt 按该 Samba 源码快照记录。 [Samba 4.15.13 源码](https://github.com/samba-team/samba/tree/samba-4.15.13) · [talloc 许可文件头](https://github.com/samba-team/samba/blob/samba-4.15.13/lib/talloc/talloc.h) · [Heimdal 文件头](https://github.com/samba-team/samba/blob/samba-4.15.13/source4/heimdal/lib/krb5/context.c) · [popt COPYING](https://github.com/samba-team/samba/blob/samba-4.15.13/third_party/popt/COPYING)

## MobileVLCKit 静态内嵌组件

以下边界以官方 Pod 规格的 LibVLC 修订、arm64 产物中的已定义符号和版本字符串、供应商构建配方及上游许可为据。表列版本优先用实际二进制报告，未报告时列对应修订的 contrib 配方版本。SDK 未提供完整的对象级 SBOM，未知版本和个别文件的细分许可仍要向供方核对。LibVLC 自带的插件名称本身不当作独立第三方库。 [固定 contrib 目录](https://github.com/videolan/vlc/tree/79128878ddb2c280bbb6c89c76a46b31a80ade1c/contrib/src) · [VideoLAN iOS 组件致谢](https://github.com/videolan/vlc-ios/blob/master/Sources/About/iOS/About%20Contents.html)

| 组件 | 版本 | 许可 | 来源与证据 |
| --- | --- | --- | --- |
| LibVLC | 3.0.23 | LGPL-2.1-or-later | SDK 版本字符串及 79128878 源码 |
| FFmpeg (libavcodec, libavformat, libavutil, libswscale) | 4.4.5 | LGPL-2.1-or-later | 版本和许可由内嵌二进制报告 |
| libarchive | 3.8.0 | BSD-style per-file licenses | libarchive 版本字符串和 archive 导出符号 |
| libaom | 3.5.0 | BSD-2-Clause + AOM patent license | libaom 模块和 contrib/aom |
| dav1d | 1.5.1 | BSD-2-Clause | dav1d 模块和 contrib/dav1d |
| libdvbpsi | 1.3.3 | LGPL-2.1-or-later | dvbpsi_new 与 contrib/dvbpsi |
| libdsm | 0.4.3 | LGPL-2.1-or-later and MIT notices | access_dsm_libdsm 及 contrib/libdsm |
| libebml | 1.4.3 | LGPL-2.1-or-later | EBML 符号与 contrib/ebml |
| libFLAC | 1.3.4 | BSD-3-Clause | FLAC codec 和 contrib/flac |
| FreeType | 2.13.1 | FTL OR GPL-2.0 | FT_Library_Version 与 contrib/freetype2 |
| FriBidi | 1.0.12 | LGPL-2.1-or-later | fribidi 版本符号与 contrib/fribidi |
| libgcrypt | 1.10.1 | LGPL-2.1-or-later | gcry_check_version 与 contrib/gcrypt |
| libgpg-error | 1.27 | LGPL-2.1-or-later | gpg_error_check_version 与 contrib/gpg-error |
| libgsm | 1.0.13 | GSM / TU Berlin permissive license | gsm_create 与 contrib/gsm |
| HarfBuzz | 11.5.0 | Old MIT | 11.5.0 二进制字符串与 contrib/harfbuzz |
| libass | 0.17.3 | ISC | ass_library_version 与 contrib/ass |
| libmatroska | 1.7.0 | LGPL-2.1-or-later | libmkv 模块和 matroska 代码符号 |
| LIVE555 | 2016.10.21 | LGPL-2.1-or-later | LIVE555 版本字符串及 access_liblive555 |
| libmodplug | 0.8.9.0 | Public domain notice | ModPlug_Load 与 contrib/modplug |
| libmpg123 | 1.30.1 | LGPL-2.1-or-later | mpg123_init 与 contrib/mpg123 |
| libnfs | 5.0.1 | LGPL-2.1-or-later and BSD-2-Clause | nfs_init_context 与 contrib/nfs |
| libogg | 1.3.6 | BSD-3-Clause | ogg_sync_init 与 contrib/ogg |
| libopus | 1.3 | BSD-3-Clause | Opus codec 和 contrib/opus |
| libpng | 1.6.50 | libpng-2.0 | png_get_libpng_ver 与 contrib/png |
| Protocol Buffers Lite | 3.1.0 | BSD-3-Clause | Chromecast 模块中的 protobuf::MessageLite 与 contrib/protobuf |
| libsmb2 | 4.0.0 | LGPL-2.1-or-later | smb2_init_context 与 contrib/smb2，区别于 Nastart 独立框架 |
| libsoxr | 0.1.3 | LGPL-2.1-or-later | soxr_version 与 contrib/soxr |
| Speex | 1.2.1 | BSD-3-Clause | speex_lib_ctl 与 contrib/speex |
| libssh2 | 1.10.0 | BSD-3-Clause | SSH-2.0-libssh2_1.10.0 与 SFTP 模块 |
| TagLib | 1.13.1 | LGPL-2.1 OR MPL-1.1 | TagLib 符号、meta_engine_libtaglib 和 contrib/taglib |
| libtheora | 1.1.1 | BSD-3-Clause | th_version_string 和 contrib/theora |
| TwoLAME | 0.4.0 | LGPL-2.1-or-later | twolame_get_version 与 contrib/twolame |
| pupnp | 1.14.13 | BSD-3-Clause | UpnpInit2 与 contrib/upnp |
| libvorbis | 1.3.6 | BSD-3-Clause | Xiph.Org libVorbis 1.3.6 二进制字符串 |
| libvpx | 1.15.2 | BSD-3-Clause + PATENTS | VP8/VP9 1.15.2 二进制字符串 |
| libxml2 | 2.9.14 | MIT | xmlReadMemory 定义与 contrib/libxml2 |
| ZVBI | 0.2.35 | GPL/LGPL and per-file notices | vbi_version 与 contrib/zvbi |

MobileVLCKit 内嵌的 ZVBI 0.2.35 仍待核对该版本随附的逐文件许可文本，App 内标明正文暂不可用。

[App 内置条目](../../ios/Nastart/Nastart/ThirdPartyAcknowledgements/Dependencies.json) · [App 内许可证查看器](../../ios/Nastart/Nastart/Features/Mine/ThirdPartyAcknowledgementsView.swift)
