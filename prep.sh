#!/bin/sh

# Usage: ./prep.sh [arch] [version]
#
# version is a release tag such as "v0.1". Leave it out for a development build.

set -e

ARCH="${1:-x86_64}"
VERSION="${2:-develop}"

if [ "$VERSION" = "develop" ]; then
	LABEL="(develop)"
	VOLUME="FyshOS `date "+%Y%m%d-%H:%M"`"
else
	LABEL="$VERSION"
	VOLUME="FyshOS $VERSION"
fi

ISOLINUX_SPLASH=./config/includes.binary/isolinux/splash.png
GRUB_SPLASH=./config/includes.binary/boot/grub/splash.png

# BIOS boot (isolinux): version, architecture and build date beside the logo
DATE="`date "+%Y-%m-%d %H:%M:%S %Z"`"
convert ./img/splash.png -font open-sans-bold -fill white -weight bold \
	-pointsize 22 -draw "text 286,47 \"$LABEL $ARCH\"" \
	-pointsize 15 -draw "text 191,107 \"Built: ${DATE}\"" \
	$ISOLINUX_SPLASH

# UEFI boot (grub): the theme draws its own title across the top of the screen,
# so the same block of text is moved down to sit clear of it.
convert $ISOLINUX_SPLASH -crop 449x100+191+15 +repage splash-text.png
convert $ISOLINUX_SPLASH -fill black -draw "rectangle 191,15 639,114" \
	splash-text.png -geometry +191+65 -composite $GRUB_SPLASH
rm splash-text.png

# Installer banner: the version sits after the name, with the pair centred
GRAPHICS=./config/includes.installer/usr/share/graphics
WIDTH=`convert -font open-sans-bold -pointsize 22 label:"$LABEL" -format "%w" info:`
LEFT=$(( 400 - (95 + WIDTH) / 2 ))
for VARIANT in "" "_dark"; do
	BASE=./img/installer$VARIANT.png
	BACKGROUND=`convert $BASE -format "%[pixel:p{200,37}]" info:`
	convert $BASE -crop 85x75+274+0 +repage installer-name.png
	convert $BASE -fill "$BACKGROUND" -draw "rectangle 274,0 358,74" \
		installer-name.png -geometry +$LEFT+0 -composite \
		-font open-sans-bold -pointsize 22 -fill white -weight bold \
		-draw "text $(( LEFT + 95 )),47 \"$LABEL\"" \
		$GRAPHICS/logo_installer$VARIANT.png
	cp $GRAPHICS/logo_installer$VARIANT.png $GRAPHICS/logo_debian$VARIANT.png
done
rm installer-name.png

# Report the version on the running system (fastfetch, hostnamectl etc).
# The 0509-divert-base-files hook puts this file in place as /usr/lib/os-release.
OS_RELEASE=./config/includes.chroot/usr/lib/os-release.fyshos
sed -i '/^VERSION=/d; /^VERSION_ID=/d' $OS_RELEASE
if [ "$VERSION" = "develop" ]; then
	sed -i 's/^PRETTY_NAME=.*/PRETTY_NAME="FyshOS (develop)"/' $OS_RELEASE
	echo 'VERSION="develop"' >> $OS_RELEASE
else
	sed -i "s/^PRETTY_NAME=.*/PRETTY_NAME=\"FyshOS $VERSION\"/" $OS_RELEASE
	echo "VERSION=\"$VERSION\"" >> $OS_RELEASE
	echo "VERSION_ID=\"${VERSION#v}\"" >> $OS_RELEASE
fi

# Keep the ISO volume label in step with the build (max 32 chars)
lb config --iso-volume "$VOLUME"
