#!/bin/bash
set -e
SDK=$(xcrun --sdk iphoneos --show-sdk-path)
clang++ -arch arm64 -isysroot "$SDK" -miphoneos-version-min=12.0 \
  -dynamiclib -fobjc-arc -O2 \
  -framework UIKit -framework Foundation \
  -install_name "@executable_path/Frameworks/ModMenu.dylib" \
  ModMenu.mm -o ModMenu.dylib
echo "Built ModMenu.dylib ($(wc -c < ModMenu.dylib) bytes)"
