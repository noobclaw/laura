// Raw DEFLATE decoder (RFC 1951), written for the mini-game stage packs so the package needs no third-party
// decompression library. Input: Uint8Array of a raw deflate stream (Node's zlib.deflateRawSync). Output: Uint8Array.
// Small and plain rather than fast: the packs are about 200 KB each and are decoded once per ten stages.

const LENGTH_BASE = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258];
const LENGTH_EXTRA = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0];
const DIST_BASE = [1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577];
const DIST_EXTRA = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13];
const CODE_ORDER = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15];

// Canonical Huffman table: counts per code length and symbols sorted by code.
function table(lengths) {
  const counts = new Uint16Array(16), offsets = new Uint16Array(16), symbols = new Uint16Array(lengths.length);
  for (const length of lengths) counts[length]++;
  counts[0] = 0;
  for (let i = 1; i < 16; i++) offsets[i] = offsets[i - 1] + counts[i - 1];
  lengths.forEach((length, symbol) => { if (length) symbols[offsets[length]++] = symbol; });
  return { counts, symbols };
}

const FIXED = (() => {
  const lit = new Array(288).fill(8, 0, 144).fill(9, 144, 256).fill(7, 256, 280).fill(8, 280, 288);
  return { lit: table(lit), dist: table(new Array(30).fill(5)) };
})();

export function inflateRaw(input) {
  let pos = 0, bit = 0, out = new Uint8Array(Math.max(1024, input.length * 4)), size = 0;
  const need = n => {
    if (size + n <= out.length) return;
    const grown = new Uint8Array(Math.max(out.length * 2, size + n));
    grown.set(out.subarray(0, size));
    out = grown;
  };
  const bits = n => {
    let value = 0;
    for (let i = 0; i < n; i++) {
      if (pos >= input.length) throw new Error('Unexpected end of deflate data');
      value |= ((input[pos] >> bit) & 1) << i;
      if (++bit === 8) { bit = 0; pos++; }
    }
    return value;
  };
  const decode = ({ counts, symbols }) => {
    let code = 0, first = 0, index = 0;
    for (let length = 1; length < 16; length++) {
      code |= bits(1);
      const count = counts[length];
      if (code - first < count) return symbols[index + code - first];
      index += count;
      first = (first + count) << 1;
      code <<= 1;
    }
    throw new Error('Bad Huffman code');
  };
  let last = 0;
  while (!last) {
    last = bits(1);
    const type = bits(2);
    if (type === 0) {
      if (bit) { bit = 0; pos++; }
      const length = input[pos] | input[pos + 1] << 8;
      pos += 4;
      need(length);
      out.set(input.subarray(pos, pos + length), size);
      pos += length;
      size += length;
      continue;
    }
    let lit, dist;
    if (type === 1) ({ lit, dist } = FIXED);
    else if (type === 2) {
      const hlit = bits(5) + 257, hdist = bits(5) + 1, hclen = bits(4) + 4;
      const codeLengths = new Array(19).fill(0);
      for (let i = 0; i < hclen; i++) codeLengths[CODE_ORDER[i]] = bits(3);
      const codes = table(codeLengths), lengths = [];
      while (lengths.length < hlit + hdist) {
        const symbol = decode(codes);
        if (symbol < 16) lengths.push(symbol);
        else if (symbol === 16) { const prev = lengths[lengths.length - 1]; for (let i = bits(2) + 3; i > 0; i--) lengths.push(prev); }
        else if (symbol === 17) for (let i = bits(3) + 3; i > 0; i--) lengths.push(0);
        else for (let i = bits(7) + 11; i > 0; i--) lengths.push(0);
      }
      lit = table(lengths.slice(0, hlit));
      dist = table(lengths.slice(hlit));
    } else throw new Error('Bad deflate block type');
    for (;;) {
      const symbol = decode(lit);
      if (symbol < 256) { need(1); out[size++] = symbol; continue; }
      if (symbol === 256) break;
      const l = symbol - 257, length = LENGTH_BASE[l] + bits(LENGTH_EXTRA[l]);
      const d = decode(dist), distance = DIST_BASE[d] + bits(DIST_EXTRA[d]);
      if (distance > size) throw new Error('Bad deflate distance');
      need(length);
      for (let i = 0; i < length; i++, size++) out[size] = out[size - distance];
    }
  }
  return out.subarray(0, size);
}

// UTF-8 bytes → string (no TextDecoder in mini-game runtimes).
export function utf8(bytes) {
  let text = '';
  const chunk = [];
  for (let i = 0; i < bytes.length;) {
    const b = bytes[i++];
    let code;
    if (b < 0x80) code = b;
    else if (b < 0xe0) code = (b & 0x1f) << 6 | bytes[i++] & 0x3f;
    else if (b < 0xf0) code = (b & 0x0f) << 12 | (bytes[i++] & 0x3f) << 6 | bytes[i++] & 0x3f;
    else {
      code = ((b & 0x07) << 18 | (bytes[i++] & 0x3f) << 12 | (bytes[i++] & 0x3f) << 6 | bytes[i++] & 0x3f) - 0x10000;
      chunk.push(0xd800 + (code >> 10));
      code = 0xdc00 + (code & 0x3ff);
    }
    chunk.push(code);
    if (chunk.length > 8000) { text += String.fromCharCode(...chunk); chunk.length = 0; }
  }
  return text + String.fromCharCode(...chunk);
}
