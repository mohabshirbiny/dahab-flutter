/// The pixel size of a JPEG, PNG or WebP read from its header only, so a large
/// photo is not decoded just to measure it. Null when the format is not one of
/// these or the header cannot be read: the backend measures every upload anyway.
({int width, int height})? imageSizeOf(List<int> b) {
  int be16(int i) => (b[i] << 8) | b[i + 1];
  int be32(int i) => (b[i] << 24) | (b[i + 1] << 16) | (b[i + 2] << 8) | b[i + 3];
  int le16(int i) => b[i] | (b[i + 1] << 8);
  int le24(int i) => b[i] | (b[i + 1] << 8) | (b[i + 2] << 16);
  bool ascii(int at, String s) => b.length >= at + s.length && String.fromCharCodes(b.sublist(at, at + s.length)) == s;

  try {
    // PNG: the IHDR chunk comes first.
    if (b.length >= 24 && b[0] == 0x89 && ascii(1, 'PNG')) return (width: be32(16), height: be32(20));

    // JPEG: walk the segments to the first start-of-frame.
    if (b.length >= 4 && b[0] == 0xFF && b[1] == 0xD8) {
      var i = 2;
      while (i + 9 < b.length) {
        if (b[i] != 0xFF) return null;
        final marker = b[i + 1];
        if (marker == 0xFF) {
          i++;
          continue;
        }
        final isFrame = marker >= 0xC0 && marker <= 0xCF && marker != 0xC4 && marker != 0xC8 && marker != 0xCC;
        if (isFrame) return (width: be16(i + 7), height: be16(i + 5));
        i += 2 + be16(i + 2);
      }
      return null;
    }

    // WebP: lossy, lossless or extended.
    if (ascii(0, 'RIFF') && ascii(8, 'WEBP') && b.length >= 30) {
      if (ascii(12, 'VP8 ')) return (width: le16(26) & 0x3FFF, height: le16(28) & 0x3FFF);
      if (ascii(12, 'VP8L')) {
        final b1 = b[22], b2 = b[23], b3 = b[24];
        return (width: 1 + (((b1 & 0x3F) << 8) | b[21]), height: 1 + (((b3 & 0x0F) << 10) | (b2 << 2) | ((b1 & 0xC0) >> 6)));
      }
      if (ascii(12, 'VP8X')) return (width: 1 + le24(24), height: 1 + le24(27));
    }
  } on RangeError {
    return null;
  }
  return null;
}
