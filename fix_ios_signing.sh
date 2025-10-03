#!/bin/bash

# Fix iOS signing for simulator
echo "Fixing iOS signing configuration..."

# Remove development team and set manual signing
sed -i '' 's/DEVELOPMENT_TEAM = .*/DEVELOPMENT_TEAM = "";/g' ios/Runner.xcodeproj/project.pbxproj
sed -i '' 's/CODE_SIGN_STYLE = .*/CODE_SIGN_STYLE = Manual;/g' ios/Runner.xcodeproj/project.pbxproj

# Add simulator-specific signing settings
sed -i '' '/DEVELOPMENT_TEAM = "";/a\
				"CODE_SIGN_IDENTITY[sdk=iphonesimulator*]" = "";
' ios/Runner.xcodeproj/project.pbxproj

echo "iOS signing configuration updated!"
echo "Now try: flutter run -d \"iPhone 16 Pro\""
