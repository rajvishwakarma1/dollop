#!/bin/zsh -e
# Builds Dollop.dmg. It is not notarised by Apple, so the README tells people how to open it.
cd "$(dirname "$0")"
# Post-processing strips the debug paths, which would show the user name of whoever builds it.
xcodebuild -project Dollop.xcodeproj -scheme Dollop -configuration Release -derivedDataPath build -quiet DEPLOYMENT_POSTPROCESSING=YES
folder=$(mktemp -d)
ditto build/Build/Products/Release/Dollop.app $folder/Dollop.app
ln -s /Applications $folder/Applications
hdiutil create -volname Dollop -srcfolder $folder -format ULFO -ov Dollop.dmg
rm -r $folder
