# Phosphor Firmware Build Solution

## Executive Summary

The Phosphor firmware build error `Error installing U8g2: Library 'U8g2@2.36.18' not found` was successfully resolved by:

1. Manually installing required Arduino libraries (U8g2, WiFiManager, SensorLib) locally
2. Fixing SensorLib extraction issues caused by corrupted filenames
3. Creating wrapper files to include library C/C++ sources directly in the firmware compilation

The firmware now builds successfully with 2.1MB app size using 46% of the available 4.7MB flash partition.

## Technical Details

### Libraries Installed

**U8g2 v2.36.18** (96MB source)
- Graphics library for display rendering
- Structure: `libraries/U8g2/`
  - `src/` - Combined C/C++ source files and headers
  - `library.properties` - Arduino metadata
- Compilation: 44 core C files + 2 C++ files via `firmware/U8g2_Core.cpp`

**WiFiManager v2.0.17** (160KB source)
- WiFi configuration manager
- Structure: `libraries/WiFiManager/`
  - `src/wifimanager.cpp` + `src/wifimanager.h`
  - `library.properties` - Arduino metadata
- Compilation: Direct C++ inclusion via `firmware/WiFiManager_Core.cpp`

**SensorLib v0.3.1** (24MB source)
- Sensor library with I2C drivers
- Structure: `libraries/SensorLib/`
  - `src/` - 50+ header files and implementations
  - `library.properties` - Arduino metadata
- Status: Installed locally, headers available for compilation
- Note: v0.3.1 required `bsdtar` for extraction due to filename corruption

### Critical Issue: SensorLib Extraction

The original v0.3.1 release had a problematic datasheet PDF file with invalid UTF-8 encoding in its filename. This caused:
- Standard `unzip` to hang asking for user input
- Partial extraction leaving src/ directory empty

**Solution**: Used `bsdtar` (BSD tar) which handles corrupted entries more robustly:
```bash
bsdtar -xzf sensorlib.zip  # Successfully extracted corrupt zip
```

### Critical Issue: Arduino-CLI Library Discovery

Arduino-CLI's `--libraries` flag didn't auto-discover U8g2 and WiFiManager even with correct library structure. 

**Root Cause**: Arduino-CLI compiles libraries only when they're:
- Found through the Library Manager
- Explicitly imported via `#include <library.h>` from the sketch

**Solution**: Created wrapper files that include library sources directly:

**firmware/U8g2_Core.cpp**:
```cpp
extern "C" {
  #include "../libraries/U8g2/src/u8g2_arc.c"
  #include "../libraries/U8g2/src/u8g2_bitmap.c"
  // ... 42 more core C files ...
  #include "../libraries/U8g2/src/u8g2lib.cpp"
  #include "../libraries/U8g2/src/U8x8lib.cpp"
}
```

**firmware/WiFiManager_Core.cpp**:
```cpp
#include "../libraries/WiFiManager/src/wifimanager.cpp"
```

These files are automatically compiled as part of the sketch, bringing in all library dependencies.

### Compiler Challenges

**Initial Attempt**: Manual pre-compilation of U8g2 C files with `xtensa-esp-elf-gcc` failed due to:
- Endianness mismatch: "compiled for a big endian system and target is little endian"
- Display driver files (`u8x8_d_*.c`) had issues with cross-platform compilation flags

**Resolution**: Letting arduino-cli handle compilation automatically with correct CPU flags ensures proper binary format and endianness matching.

## Build Output Specifications

| Metric | Value |
|--------|-------|
| App Size | 2.1 MB (2,203,518 bytes) |
| App Partition | 4.7 MB (4,718,592 bytes) |
| Memory Used | 120 KB global / 207 KB available local |
| Flash Image | 16 MB complete flash write (bootloader+partitions+app+assets) |
| Asset Pack | 911 KB (76 items, 14% of 6.5MB partition) |

## Files Modified

1. **build.sh** - Updated library installation and compilation logic
2. **firmware/U8g2_Core.cpp** - NEW: U8g2 library wrapper
3. **firmware/WiFiManager_Core.cpp** - NEW: WiFiManager library wrapper
4. **libraries/U8g2/** - Restructured with src/ directory containing all sources
5. **libraries/WiFiManager/** - Restructured with src/ directory
6. **libraries/SensorLib/** - Extracted and structured for Arduino compatibility

## Verification

Successful build produces:
- `build/firmware.ino.bin` - Firmware application (can be uploaded via USB)
- `build/phosphor-full.bin` - Complete flash image (can be written at 0x0)
- `build/assets.bin` - Asset pack with scene data (write at 0x910000)

## Future Considerations

1. **SensorLib Version**: Currently using v0.3.1 as specified. Consider upgrading to v0.5.2 if newer features are needed.

2. **Library Updates**: If updating U8g2 or WiFiManager:
   - Re-extract and place in `libraries/` directory
   - Ensure proper `library.properties` file exists
   - Regenerate wrapper files if internal structure changes

3. **Display Drivers**: Currently compiling all U8g2 display drivers via wrapper. If code size becomes critical, can be optimized to include only used drivers.

4. **Network Environment**: This build requires no internet access, making it suitable for sandboxed/offline environments. All dependencies are vendored locally.
