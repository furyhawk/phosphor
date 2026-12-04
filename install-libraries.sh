#!/usr/bin/env bash
# Download and install required Arduino libraries for Phosphor
# 
# Usage: ./install-libraries.sh
#
# This script downloads required libraries from GitHub and installs them
# to the Arduino libraries directory with proper Arduino library structure.

set -euo pipefail

LIBS_DIR="${HOME}/Library/Arduino15/libraries"
TEMP_DIR="$TMPDIR/phosphor-libs-$(date +%s)"
mkdir -p "$TEMP_DIR"
trap 'rm -rf "$TEMP_DIR"' EXIT

cd "$TEMP_DIR"

echo "Installing Arduino libraries to $LIBS_DIR"
mkdir -p "$LIBS_DIR"

# Function to download and install a GitHub release
install_github_library() {
  local name="$1"
  local version="$2"
  local github_repo="$3"
  local lib_name="$4"
  local tag_prefix="${5:-}"  # Optional tag prefix (e.g., "v")
  
  echo ""
  echo "========================================"
  echo "Installing $name@$version..."
  echo "========================================"
  
  local tag="${tag_prefix}${version}"
  local zip_file="${name}-${version}.zip"
  local url="https://github.com/${github_repo}/archive/refs/tags/${tag}.zip"
  
  echo "Downloading from: $url"
  if ! curl -fsSL -L --max-time 300 -o "$zip_file" "$url"; then
    echo "❌ Error: Failed to download $name from $url"
    echo "   Please check your internet connection and try again."
    return 1
  fi
  
  if [[ ! -f "$zip_file" ]]; then
    echo "❌ Error: Download failed - file not created"
    return 1
  fi
  
  echo "✓ Downloaded $(du -h "$zip_file" | cut -f1)"
  
  # Extract - handle interactive prompts by piping "o" (overwrite) responses
  echo "Extracting..."
  echo "o" | unzip -qL "$zip_file" -d . 2>/dev/null || true
  
  # Find the extracted directory
  local source_dir
  for dir in *"${version}"*/; do
    if [[ -d "$dir" ]]; then
      source_dir="${dir%/}"
      break
    fi
  done
  
  if [[ -z "$source_dir" ]] || [[ ! -d "$source_dir" ]]; then
    echo "❌ Error: Could not find extracted directory for $name"
    echo "   Contents of extraction:"
    ls -d */ 2>/dev/null || echo "   (no directories found)"
    return 1
  fi
  
  echo "✓ Extracted to $source_dir"
  
  # Install to libraries directory
  local target_dir="$LIBS_DIR/$lib_name"
  if [[ -d "$target_dir" ]]; then
    echo "  Removing existing installation at $target_dir"
    rm -rf "$target_dir"
  fi
  
  mkdir -p "$target_dir"
  # Use rsync or find+cp with error tolerance for broken symlinks
  if command -v rsync &>/dev/null; then
    rsync -a --ignore-errors "$source_dir"/ "$target_dir/" || true
  else
    find "$source_dir" -mindepth 1 -maxdepth 1 ! -type l -exec cp -r {} "$target_dir/" \;
    find "$source_dir" -mindepth 1 -maxdepth 1 -type l -exec cp -d {} "$target_dir/" \; 2>/dev/null || true
  fi
  
  echo "✓ Installed to $target_dir"
  
  # Verify installation
  if [[ -f "$target_dir/library.properties" ]] || [[ -d "$target_dir/src" ]] || [[ -f "$target_dir/cppsrc/U8g2lib.h" ]]; then
    echo "✓ Verified library structure"
  else
    echo "⚠ Warning: Library structure may not be standard"
  fi
}

# Install U8g2 from the official repository
install_github_library "U8g2" "2.36.18" \
  "olikraus/U8g2" \
  "U8g2"

# Create library.properties for U8g2 if it doesn't exist (for arduino-cli compatibility)
if [[ ! -f "$LIBS_DIR/U8g2/library.properties" ]]; then
  echo "Creating library.properties for U8g2..."
  cat > "$LIBS_DIR/U8g2/library.properties" << 'EOF'
name=U8g2
version=2.36.18
author=Oliver Kraus (olikraus@gmail.com)
maintainer=Oliver Kraus (olikraus@gmail.com)
sentence=Universal 8bit Graphics Library for small OLED and LCD displays
paragraph=U8g2 is a monochrome graphics library for small displays. The library supports small OLED and LCD displays and is Arduino compatible.
category=Display
url=https://github.com/olikraus/U8g2
architectures=esp32,esp8266,avr,arm,mbed,rp2040
includes=U8g2lib.h
EOF
fi

# Install WiFiManager (uses 'v' prefix in tag)
install_github_library "WiFiManager" "2.0.17" \
  "tzapu/WiFiManager" \
  "WiFiManager" \
  "v"

# Install SensorLib (also uses 'v' prefix)
install_github_library "SensorLib" "0.3.1" \
  "lewisxhe/SensorLib" \
  "SensorLib" \
  "v"

echo ""
echo "========================================"
echo "✓ Installation Complete!"
echo "========================================"
echo ""
echo "Installed libraries:"
for lib in U8g2 WiFiManager SensorLib; do
  if [[ -d "$LIBS_DIR/$lib" ]]; then
    echo "  ✓ $lib"
  else
    echo "  ✗ $lib (not found)"
  fi
done
echo ""
echo "You can now run: ./build.sh /dev/cu.usbmodemXXX"
echo ""
