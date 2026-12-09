/// Conservative parsing of OCR text. Missing/ambiguous values stay editable.
class ReceiptParser {
  static final _currency = RegExp(r'₹|\bRs\.?|\bINR\b', caseSensitive: false);
  static final _amount = RegExp(
    r'^(?:\d+|\d{1,3}(?:,\d{3})+|\d{1,2}(?:,\d{2})*,\d{3})(?:\.\d{1,2})?$',
  );
  static final _excludedAmount = RegExp(
    r'\b(sub\s*total|tax|cgst|sgst|igst|vat|discount|savings|change|cash|tendered|paid|balance|round\s*off|items?|qty|quantity)\b',
    caseSensitive: false,
  );
  static final _totalLabel = RegExp(
    r'\b(grand\s+total|net\s+(?:total|amount|payable)|total\s+(?:amount\s+)?(?:payable|due)|amount\s+(?:payable|due)|bill\s+total|total\s+amount|total|amount)\b',
    caseSensitive: false,
  );

  static double? _parseAmount(String value) {
    final cleaned = value
        .replaceAll(_currency, '')
        .trim()
        .replaceFirst(RegExp(r'^[:=\-\s]+'), '')
        .replaceFirst(RegExp(r'\s*/-\s*$'), '')
        .trim();
    if (!_amount.hasMatch(cleaned)) return null;
    final amount = double.tryParse(cleaned.replaceAll(',', ''));
    return amount != null && amount.isFinite && amount > 0 ? amount : null;
  }

  static double? amount(String text) {
    final lines = text
        .split(RegExp(r'[\r\n]+'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    final candidates = <int, Set<double>>{};
    final fallback = <double>{};
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      // These figures describe components or payment, not the receipt total.
      if (_excludedAmount.hasMatch(line)) {
        if (i + 1 < lines.length && _parseAmount(lines[i + 1]) != null) i++;
        continue;
      }
      final label = _totalLabel.firstMatch(line);
      if (label != null) {
        final suffix = line.substring(label.end);
        var value = _parseAmount(suffix);
        // OCR sometimes places the total's value on the following line.
        if (value == null &&
            suffix
                .replaceAll(_currency, '')
                .replaceAll(RegExp(r'[:=\-\s]'), '')
                .isEmpty &&
            i + 1 < lines.length) {
          value = _parseAmount(lines[i + 1]);
        }
        if (value != null) {
          final name = label.group(0)!.toLowerCase();
          final rank = RegExp(r'grand|net|payable|due').hasMatch(name)
              ? 3
              : name == 'amount'
              ? 1
              : 2;
          candidates.putIfAbsent(rank, () => <double>{}).add(value);
        }
      } else {
        final currency = _currency.firstMatch(line);
        if (currency != null) {
          final value = _parseAmount(line.substring(currency.start));
          if (value != null) fallback.add(value);
        }
      }
    }
    if (candidates.isNotEmpty) {
      final rank = candidates.keys.reduce((a, b) => a > b ? a : b);
      final values = candidates[rank]!;
      return values.length == 1 ? values.single : null;
    }
    // Never guess the largest item price when no total label is readable.
    return fallback.length == 1 ? fallback.single : null;
  }

  static DateTime? _validDate(int year, int month, int day) {
    if (year < 100) year += 2000;
    if (year < 1900 || month < 1 || month > 12 || day < 1 || day > 31) {
      return null;
    }
    final date = DateTime(year, month, day);
    return date.year == year && date.month == month && date.day == day
        ? date
        : null;
  }

  static final _numericDate = RegExp(
    r'(?<![\w/.-])(?:(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})|(\d{1,2})[-/.](\d{1,2})[-/.](\d{4}|\d{2}))(?![\w/.-])',
  );
  static const _months = [
    'jan',
    'feb',
    'mar',
    'apr',
    'may',
    'jun',
    'jul',
    'aug',
    'sep',
    'oct',
    'nov',
    'dec',
  ];
  static final _namedDate = RegExp(
    r'\b(?:(\d{1,2})[\s-]+([A-Za-z]+)[\s,-]+(\d{4}|\d{2})|([A-Za-z]+)[\s-]+(\d{1,2}),?\s+(\d{4}|\d{2}))\b',
  );

  static DateTime? _dateInLine(String line) {
    for (final match in _numericDate.allMatches(line)) {
      final iso = match.group(1) != null;
      final date = _validDate(
        int.parse(match.group(iso ? 1 : 6)!),
        int.parse(match.group(iso ? 2 : 5)!),
        int.parse(match.group(iso ? 3 : 4)!),
      );
      if (date != null) return date;
    }
    for (final match in _namedDate.allMatches(line)) {
      final dayFirst = match.group(1) != null;
      final name = match.group(dayFirst ? 2 : 4)!.toLowerCase();
      const fullMonths = [
        'january',
        'february',
        'march',
        'april',
        'may',
        'june',
        'july',
        'august',
        'september',
        'october',
        'november',
        'december',
      ];
      final month = _months.indexOf(name);
      final fullMonth = fullMonths.indexOf(name);
      if (month < 0 && fullMonth < 0) continue;
      final date = _validDate(
        int.parse(match.group(dayFirst ? 3 : 6)!),
        (month >= 0 ? month : fullMonth) + 1,
        int.parse(match.group(dayFirst ? 1 : 5)!),
      );
      if (date != null) return date;
    }
    return null;
  }

  /// Numeric dates use day/month/year, except explicit year-first dates.
  static DateTime? date(String text) {
    final lines = text.split(RegExp(r'[\r\n]+'));
    final excluded = RegExp(
      r'\b(due|exp(?:iry|iration)?|expires|best\s+before|mfg|manufactur\w*)\b',
      caseSensitive: false,
    );
    final label = RegExp(r'\b(date|dated)\b', caseSensitive: false);
    final preferred = <String>[];
    final other = <String>[];
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (excluded.hasMatch(line)) {
        if (_dateInLine(line) == null &&
            i + 1 < lines.length &&
            _dateInLine(lines[i + 1]) != null &&
            !label.hasMatch(lines[i + 1])) {
          i++;
        }
        continue;
      }
      if (label.hasMatch(line)) {
        preferred.add(line);
        if (RegExp(
              r'\b(?:date|dated)\s*[:=-]?\s*$',
              caseSensitive: false,
            ).hasMatch(line) &&
            i + 1 < lines.length &&
            !excluded.hasMatch(lines[i + 1])) {
          preferred.add(lines[i + 1]);
        }
      } else {
        other.add(line);
      }
    }
    for (final line in [...preferred, ...other]) {
      final result = _dateInLine(line);
      if (result != null) return result;
    }
    return null;
  }
}
