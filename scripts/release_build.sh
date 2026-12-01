#!/usr/bin/env bash
set -euo pipefail

# Version source: MARKETING_VERSION and CURRENT_PROJECT_VERSION in the iOS app target.
# Start at 0.1.0/1. Bump the marketing version for a new public version. Increase the
# integer build number for each new Release candidate. An identical retry keeps its
# build number. Keep Debug and Release values in sync and commit the version change.

if [[ $# -gt 0 ]]; then
    printf 'Usage: %s\n' "$0" >&2
    if [[ $# -eq 1 && "$1" == --help ]]; then
        exit 0
    fi
    exit 2
fi

umask 077
root_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
xcode_version="$(/usr/bin/xcodebuild -version)"
output_dir="${NASTART_RELEASE_OUTPUT_DIR:-$HOME/Library/Logs/Nastart-Release}"
mkdir -p "$output_dir"
output_dir="$(cd "$output_dir" && pwd -P)"
archive_path="$output_dir/Nastart.xcarchive"
export_path="$output_dir/export"
archive_log="$output_dir/archive.log"
export_log="$output_dir/export.log"
verification_log="$output_dir/verification.log"
lock_dir="$output_dir/.release-build.lock"
verification_dir=""

if ! mkdir "$lock_dir"; then
    printf 'Release output is locked: %s\n' "$lock_dir" >&2
    exit 1
fi
cleanup() {
    if [[ -n "$verification_dir" ]]; then
        rm -rf -- "$verification_dir"
    fi
    rmdir "$lock_dir"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

export_options="$root_dir/ios/Nastart/exportOptions.plist"
/usr/bin/plutil -lint "$export_options"
package_flags=(-disableAutomaticPackageResolution -onlyUsePackageVersionsFromResolvedFile -skipPackageUpdates)
if [[ -n "${NASTART_SOURCE_PACKAGES_DIR:-}" ]]; then
    packages_dir="$(cd "$NASTART_SOURCE_PACKAGES_DIR" && pwd -P)"
    package_flags+=(-clonedSourcePackagesDirPath "$packages_dir")
fi
if [[ -n "${NASTART_RELEASE_DERIVED_DATA_DIR:-}" ]]; then
    mkdir -p "$NASTART_RELEASE_DERIVED_DATA_DIR"
    derived_data_dir="$(cd "$NASTART_RELEASE_DERIVED_DATA_DIR" && pwd -P)"
    package_flags+=(-derivedDataPath "$derived_data_dir")
fi

# The selected Xcode uses its local CocoaPods and pinned SwiftPM inputs. The two
# xcodebuild invocations use existing signing assets with no provisioning updates.
rm -rf -- "$archive_path" "$export_path"
printf '%s\n' "$xcode_version" > "$archive_log"
: > "$export_log"
: > "$verification_log"
printf 'Release output: %s\n' "$output_dir"
if ! "$root_dir/scripts/xcodebuild_nastart.sh" archive \
    -scheme Nastart -configuration Release -destination 'generic/platform=iOS' \
    -archivePath "$archive_path" "${package_flags[@]}" 2>&1 | tee -a "$archive_log"; then
    printf 'Release archive failed. See %s\n' "$archive_log" >&2
    exit 1
fi

if ! /usr/bin/xcodebuild -exportArchive -archivePath "$archive_path" \
    -exportOptionsPlist "$export_options" -exportPath "$export_path" 2>&1 | tee "$export_log"; then
    printf 'Development export failed. See %s\n' "$export_log" >&2
    exit 1
fi

verification_dir="$(mktemp -d "$output_dir/.verify.XXXXXX")"
ipa_path="$export_path/Nastart.ipa"
archive_app="$archive_path/Products/Applications/Nastart.app"
exported_app="$verification_dir/Payload/Nastart.app"
verify_release() {
    /usr/bin/ditto -x -k "$ipa_path" "$verification_dir" || return
    local key archive_value exported_value
    for key in CFBundleIdentifier CFBundleShortVersionString CFBundleVersion; do
        archive_value="$(/usr/bin/plutil -extract "$key" raw "$archive_app/Info.plist")" || return
        exported_value="$(/usr/bin/plutil -extract "$key" raw "$exported_app/Info.plist")" || return
        if [[ "$archive_value" != "$exported_value" ]]; then
            printf '%s differs between archive and IPA: %s / %s\n' "$key" "$archive_value" "$exported_value" >&2
            return 1
        fi
        if [[ "$key" == CFBundleShortVersionString && ! "$exported_value" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] ||
           [[ "$key" == CFBundleVersion && ! "$exported_value" =~ ^[1-9][0-9]*$ ]]; then
            printf '%s violates the Release version format: %s\n' "$key" "$exported_value" >&2
            return 1
        fi
        printf '%s = %s\n' "$key" "$exported_value"
    done
    /usr/bin/codesign --verify --deep --strict --verbose=2 "$exported_app" || return
    if [[ ! -f "$exported_app/embedded.mobileprovision" ]]; then
        printf 'The development IPA is missing its provisioning profile.\n' >&2
        return 1
    fi

    # Development export can succeed while stripping the app's CloudKit entitlements.
    local archive_entitlements="$verification_dir/archive-entitlements.plist"
    local exported_entitlements="$verification_dir/exported-entitlements.plist"
    /usr/bin/codesign -d --entitlements :- "$archive_app" > "$archive_entitlements" || return
    /usr/bin/codesign -d --entitlements :- "$exported_app" > "$exported_entitlements" || return
    for key in com.apple.developer.icloud-container-identifiers \
               com.apple.developer.icloud-services \
               com.apple.developer.ubiquity-kvstore-identifier; do
        if ! archive_value="$(/usr/libexec/PlistBuddy -c "Print :$key" "$archive_entitlements")" ||
           ! exported_value="$(/usr/libexec/PlistBuddy -c "Print :$key" "$exported_entitlements")" ||
           [[ "$archive_value" != "$exported_value" ]]; then
            printf 'Missing or changed Release entitlement in signing: %s\n' "$key" >&2
            return 1
        fi
        printf '%s preserved\n' "$key"
    done

    printf 'IPA SHA-256\n'
    /usr/bin/shasum -a 256 "$ipa_path" || return
    printf 'Exported app executable SHA-256\n'
    (cd "$exported_app" && /usr/bin/shasum -a 256 Nastart)
}

if ! verify_release 2>&1 | tee "$verification_log"; then
    printf 'IPA verification failed. See %s\n' "$verification_log" >&2
    exit 1
fi
printf 'Verified development IPA: %s\n' "$ipa_path"
