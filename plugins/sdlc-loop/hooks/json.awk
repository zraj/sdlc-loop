# JSON reader for the sdlc-loop hooks. POSIX awk, run under LC_ALL=C.
#
# Adapted from hooks/json.awk of pstack (https://github.com/michael-denyer/pstack-claude),
# MIT License, Copyright (c) 2026 Lauren Tan, Copyright (c) 2026 Michael Denyer.
# Permission is hereby granted, free of charge, to any person obtaining a copy of
# this software and associated documentation files (the "Software"), to deal in
# the Software without restriction, including without limitation the rights to
# use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of
# the Software, and to permit persons to whom the Software is furnished to do so,
# subject to the following conditions: The above copyright notice and this
# permission notice shall be included in all copies or substantial portions of the
# Software. THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
#
# Changes from the original: \u escapes decode to UTF-8 (so an escaped Thai
# status line cannot slip past the gate), decoding stays fast on large files,
# and primitive values are kept.

# Joins P[1..n] in pairs, so that building a large string is not quadratic.
function join(P, n,    i, m) {
  if (n < 1) return ""
  while (n > 1) {
    m = 0
    for (i = 1; i <= n; i += 2) P[++m] = (i < n) ? P[i] P[i + 1] : P[i]
    n = m
  }
  return P[1]
}

# Escapes s as JSON string content. Other control characters are dropped.
function esc(s,    out, i, c) {
  out = ""
  for (i = 1; i <= length(s); i++) {
    c = substr(s, i, 1)
    if (c == "\\") out = out "\\\\"
    else if (c == "\"") out = out "\\\""
    else if (c == "\n") out = out "\\n"
    else if (c == "\t") out = out "\\t"
    else if (c == "\r") out = out "\\r"
    else if (c >= " ") out = out c
  }
  return out
}

# Decodes raw JSON string content.
function jdecode(s,    n, A, O, m, i, p, c, h, low, skip) {
  if (index(s, "\\") == 0) return s
  n = split(s, A, "\\\\")
  m = 0
  O[++m] = A[1]
  for (i = 2; i <= n; i++) {
    p = A[i]
    if (p == "") {
      # An escaped backslash: the next piece is plain text.
      O[++m] = "\\"
      if (i < n) O[++m] = A[++i]
      continue
    }
    c = substr(p, 1, 1)
    skip = 2
    if (c == "n") O[++m] = "\n"
    else if (c == "t") O[++m] = "\t"
    else if (c == "r") O[++m] = "\r"
    else if (c == "b") O[++m] = sprintf("%c", 8)
    else if (c == "f") O[++m] = sprintf("%c", 12)
    else if (c == "u") {
      h = jhex(substr(p, 2, 4))
      skip = 6
      if (h >= 55296 && h <= 56319 && length(p) == 5 && substr(A[i + 1], 1, 1) == "u") {
        low = jhex(substr(A[i + 1], 2, 4))
        if (low >= 56320 && low <= 57343) {
          h = 65536 + (h - 55296) * 1024 + (low - 56320)
          p = A[++i]
        }
      }
      O[++m] = utf8(h)
    } else O[++m] = c
    O[++m] = substr(p, skip)
  }
  return join(O, m)
}

function utf8(h) {
  if (h < 1 || (h >= 55296 && h <= 57343)) return "?"
  if (h < 128) return sprintf("%c", h)
  if (h < 2048) return sprintf("%c%c", 192 + int(h / 64), 128 + h % 64)
  if (h < 65536)
    return sprintf("%c%c%c", 224 + int(h / 4096), 128 + int(h / 64) % 64, 128 + h % 64)
  return sprintf("%c%c%c%c", 240 + int(h / 262144), 128 + int(h / 4096) % 64, \
    128 + int(h / 64) % 64, 128 + h % 64)
}

function jhex(h,    v, i) {
  if (length(h) != 4) return -1
  v = 0
  for (i = 1; i <= 4; i++) v = v * 16 + index("0123456789abcdef", tolower(substr(h, i, 1))) - 1
  return v
}

# Reads the whole of standard input into J.
function jread(    line, n, L) {
  n = 0
  while ((getline line) > 0) {
    if (n) L[++n] = "\n"
    L[++n] = line
  }
  J = join(L, n)
  jpos = 1
  jlen = length(J)
}

function jws() {
  while (jpos <= jlen && index(" \t\r\n", substr(J, jpos, 1)) > 0) jpos++
}

# Consumes the string at jpos and leaves its raw content in JRAW. It looks at
# one chunk up to the next quote at a time, which stays linear on large input.
function jstring(    i, n, k, chunk, P, m, raw) {
  if (substr(J, jpos, 1) != "\"") return 0
  if (!QN) {
    QN = split(J, QP, "[\"]")
    QI = 1
    QEND = length(QP[1]) + 1
  }
  # QEND is the position of the quote that closes piece QP[QI].
  while (QI < QN && QEND < jpos) QEND += length(QP[++QI]) + 1
  if (QEND != jpos) return 0
  m = 0
  for (i = QI + 1; i < QN; i++) {
    chunk = QP[i]
    P[++m] = chunk
    k = 0
    for (n = length(chunk); n > 0 && substr(chunk, n, 1) == "\\"; n--) k++
    if (k % 2 == 0) {
      raw = join(P, m)
      if (raw ~ /[\001-\037]/) return 0
      JRAW = raw
      jpos += length(raw) + 2
      return 1
    }
    P[++m] = "\""
  }
  return 0
}

function jprim() {
  if (!match(substr(J, jpos, 64), /^(-?(0|[1-9][0-9]*)(\.[0-9]+)?([eE][+-]?[0-9]+)?|true|false|null)/)) return 0
  JRAW = substr(J, jpos, RLENGTH)
  jpos += RLENGTH
  return 1
}

function jvalue(path,    c) {
  jws()
  c = substr(J, jpos, 1)
  if (c == "{") return jobject(path)
  if (c == "[") return jarray(path)
  if (c == "\"") {
    if (!jstring()) return 0
    JT[path] = "string"
    M[path] = JRAW
    return 1
  }
  if (!jprim()) return 0
  JT[path] = "primitive"
  M[path] = JRAW
  return 1
}

# JSON Pointer escapes preserve literal slashes, tildes, and dotted keys.
function jkey(key) {
  gsub(/~/, "~0", key)
  gsub(/\//, "~1", key)
  return key
}

# Stores node types in JT and raw values in M.
function jobject(prefix,    key, c, path) {
  JT[prefix] = "object"
  jpos++
  jws()
  if (substr(J, jpos, 1) == "}") { jpos++; return 1 }
  while (1) {
    jws()
    if (!jstring()) return 0
    key = jdecode(JRAW)
    path = prefix "/" jkey(key)
    if (path in JT) return 0
    jws()
    if (substr(J, jpos, 1) != ":") return 0
    jpos++
    if (!jvalue(path)) return 0
    jws()
    c = substr(J, jpos, 1)
    jpos++
    if (c == "}") return 1
    if (c != ",") return 0
  }
}

function jarray(path,    c, i) {
  JT[path] = "array"
  i = 0
  jpos++
  jws()
  if (substr(J, jpos, 1) == "]") { jpos++; return 1 }
  while (1) {
    if (!jvalue(path "/" i++)) return 0
    jws()
    c = substr(J, jpos, 1)
    jpos++
    if (c == "]") return 1
    if (c != ",") return 0
  }
}

# The hook consumes one complete object, never a valid prefix of bad input.
function jparse() {
  jread()
  jws()
  if (substr(J, jpos, 1) != "{" || !jobject("")) return 0
  jws()
  return jpos > jlen
}

function jget(path) {
  return JT[path] == "string" ? jdecode(M[path]) : ""
}
