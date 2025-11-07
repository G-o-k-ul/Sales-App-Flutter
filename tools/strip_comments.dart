import 'dart:io';

/// Simple Dart comment stripper.
/// - Removes // and /// single-line comments (keeps the trailing newline)
/// - Removes /* ... */ block comments, preserving newline count
/// - Preserves string literals (single, double, raw, triple) so comments inside strings remain

String stripComments(String src) {
  final buffer = StringBuffer();
  final s = src;
  final len = s.length;
  int i = 0;

  bool inSingleLineComment = false;
  bool inBlockComment = false;
  bool inString = false;
  String? stringQuote;
  bool stringTriple = false;
  bool stringRaw = false;

  while (i < len) {
    if (inSingleLineComment) {
      // consume until end of line
      if (s[i] == '\n') {
        inSingleLineComment = false;
        buffer.write('\n');
      }
      i++;
      continue;
    }

    if (inBlockComment) {
      // find end of */
      int end = s.indexOf('*/', i);
      if (end == -1) {
        // rest of file is comment; preserve newlines
        final remaining = s.substring(i);
        final newlines = '\n' * '\n'.allMatches(remaining).length;
        buffer.write(newlines);
        break;
      } else {
        final commentText = s.substring(i, end);
        final newlinesCount = '\n'.allMatches(commentText).length;
        for (int k = 0; k < newlinesCount; k++) buffer.write('\n');
        i = end + 2;
        inBlockComment = false;
        continue;
      }
    }

    if (inString) {
      // copy string content, handling escapes for non-raw strings
      if (stringTriple) {
        // look for triple-quote end
        if (i + 2 < len && s[i] == stringQuote && s[i + 1] == stringQuote && s[i + 2] == stringQuote) {
          buffer.write(stringQuote! * 3);
          i += 3;
          inString = false;
          stringQuote = null;
          stringTriple = false;
          stringRaw = false;
          continue;
        } else {
          buffer.write(s[i]);
          i++;
          continue;
        }
      } else {
        // single-quote string
        if (s[i] == stringQuote) {
          if (!stringRaw && i > 0 && s[i - 1] == '\\') {
            // escaped quote
            buffer.write(s[i]);
            i++;
            continue;
          } else {
            buffer.write(s[i]);
            i++;
            inString = false;
            stringQuote = null;
            stringRaw = false;
            continue;
          }
        } else {
          buffer.write(s[i]);
          i++;
          continue;
        }
      }
    }

    // Not in comment or string
    final ch = s[i];
    if (ch == '/') {
      if (i + 1 < len) {
        final ch2 = s[i + 1];
        if (ch2 == '/') {
          // single-line comment
          inSingleLineComment = true;
          i += 2;
          continue;
        } else if (ch2 == '*') {
          // block comment
          inBlockComment = true;
          i += 2;
          continue;
        } else {
          buffer.write(ch);
          i++;
          continue;
        }
      } else {
        buffer.write(ch);
        i++;
        continue;
      }
    }

    if (ch == '"' || ch == "'") {
      // detect raw prefix r or R immediately before quote
      bool raw = false;
      if (i - 1 >= 0) {
        final prev = s[i - 1];
        if (prev == 'r' || prev == 'R') raw = true;
      }

      // detect triple
      if (i + 2 < len && s[i + 1] == ch && s[i + 2] == ch) {
        stringTriple = true;
        inString = true;
        stringQuote = ch;
        stringRaw = raw;
        buffer.write(ch * 3);
        i += 3;
        continue;
      } else {
        stringTriple = false;
        inString = true;
        stringQuote = ch;
        stringRaw = raw;
        buffer.write(ch);
        i++;
        continue;
      }
    }

    // default: copy char
    buffer.write(ch);
    i++;
  }

  return buffer.toString();
}

void main(List<String> args) async {
  final libDir = Directory('lib');
  if (!libDir.existsSync()) {
    print('lib/ directory not found. Run this script from project root.');
    exit(1);
  }

  final dartFiles = <File>[];
  await for (var entity in libDir.list(recursive: true, followLinks: false)) {
    if (entity is File && entity.path.endsWith('.dart')) {
      dartFiles.add(entity);
    }
  }

  print('Found ${dartFiles.length} .dart files under lib/');

  for (final file in dartFiles) {
    try {
      final original = await file.readAsString();
      final stripped = stripComments(original);
      if (stripped != original) {
        await file.writeAsString(stripped);
        print('Stripped comments: ${file.path}');
      } else {
        print('No comments removed: ${file.path}');
      }
    } catch (e) {
      print('Error processing ${file.path}: $e');
    }
  }

  print('Done.');
}
