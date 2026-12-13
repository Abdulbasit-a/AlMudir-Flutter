class WhatsAppParseResult {
  final String? workshopName;
  final double? amount;
  final String? paymentCode;
  final String? hwid;
  final List<String> missingFields;

  const WhatsAppParseResult({
    this.workshopName,
    this.amount,
    this.paymentCode,
    this.hwid,
    required this.missingFields,
  });

  bool get isComplete => missingFields.isEmpty;
}

class WhatsAppMessageParser {
  static final _exportPrefixRegex = RegExp(
    r'^\s*(?:\[?\d{1,4}[/\-]\d{1,2}[/\-]\d{2,4}[،,\s]+\d{1,2}:\d{2}(?::\d{2})?(?:\s*[APMapmصم]{1,2})?\]?\s*(?:-\s*)?(?:[^:\n]{1,60}:\s*)?)',
    multiLine: true,
  );
  static final _workshopRegex = RegExp(
    r'(?:أنا\s+ورشة|ورشة|اسم\s+الورشة\s*:?)\s*(.+?)(?=[،,\n]|$|دفعت|المبلغ|كود\s+الدفع|رقم\s+الجهاز)',
    caseSensitive: false,
  );
  static final _amountRegex = RegExp(
    r'(?:دفعت|المبلغ\s*:?)\s*([0-9][0-9,٬.\s]*[0-9]|[0-9]+)(?:\s*(?:جنيه|ج\.س|SDG))?',
    caseSensitive: false,
  );
  static final _paymentCodeRegex = RegExp(
    r'\b(MUDIR-[A-Z0-9]{4})\b',
    caseSensitive: false,
  );
  static final _hwidRegex = RegExp(
    r'(?:رقم\s+الجهاز\s*:?\s*|معرّف\s+الجهاز\s*:?\s*|HWID\s*:?\s*|\b)([0-9A-Fa-f]{4}[-\s]?[0-9A-Fa-f]{4}[-\s]?[0-9A-Fa-f]{4}[-\s]?[0-9A-Fa-f]{4})\b',
    caseSensitive: false,
  );

  static WhatsAppParseResult parse(String? rawText) {
    if (rawText == null || rawText.trim().isEmpty) {
      return const WhatsAppParseResult(
        missingFields: ['WorkshopName', 'Amount', 'PaymentCode', 'Hwid'],
      );
    }

    final normalized = normalizeDigits(rawText)
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n');
    final stripped = normalized.replaceAll(_exportPrefixRegex, '');
    final singleLine = stripped.replaceAll(RegExp(r'\s+'), ' ').trim();

    final workshop = _extractWorkshop(stripped, singleLine);
    final amount = _extractAmount(singleLine);
    final paymentCode = _paymentCodeRegex.firstMatch(singleLine)?.group(1)?.toUpperCase();
    final hwidMatch = _hwidRegex.firstMatch(singleLine)?.group(1);
    final hwid = hwidMatch != null ? normalizeHwid(hwidMatch) : null;

    final missing = <String>[];
    if (workshop == null || workshop.isEmpty) missing.add('WorkshopName');
    if (amount == null || amount <= 0) missing.add('Amount');
    if (paymentCode == null || paymentCode.isEmpty) missing.add('PaymentCode');
    if (hwid == null || hwid.isEmpty) missing.add('Hwid');

    return WhatsAppParseResult(
      workshopName: workshop,
      amount: amount,
      paymentCode: paymentCode,
      hwid: hwid,
      missingFields: missing,
    );
  }

  static String normalizeDigits(String input) {
    final sb = StringBuffer();
    for (final rune in input.runes) {
      if (rune >= 0x0660 && rune <= 0x0669) {
        sb.writeCharCode(0x30 + (rune - 0x0660));
      } else if (rune >= 0x06F0 && rune <= 0x06F9) {
        sb.writeCharCode(0x30 + (rune - 0x06F0));
      } else {
        sb.writeCharCode(rune);
      }
    }
    return sb.toString();
  }

  static bool isValidPaymentCode(String? code) {
    if (code == null || code.trim().isEmpty) return false;
    return RegExp(r'^MUDIR-[A-Z0-9]{4}$', caseSensitive: false).hasMatch(code.trim());
  }

  static String normalizePaymentCode(String code) => code.trim().toUpperCase();

  static String? normalizeHwid(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final hex = normalizeDigits(raw)
        .replaceAll(RegExp(r'[^0-9A-Fa-f]'), '')
        .toUpperCase();
    if (hex.length != 16) return null;
    return '${hex.substring(0, 4)}-${hex.substring(4, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}';
  }

  static String? _extractWorkshop(String multiline, String singleLine) {
    final m = _workshopRegex.firstMatch(multiline) ?? _workshopRegex.firstMatch(singleLine);
    if (m == null) return null;
    var name = m.group(1)!.replaceAll(RegExp(r'\s+'), ' ').trim();
    name = name.replaceAll(RegExp(r'^[،,:\-. ]+|[،,:\-. ]+$'), '');
    return name.isEmpty ? null : name;
  }

  static double? _extractAmount(String singleLine) {
    final m = _amountRegex.firstMatch(singleLine);
    if (m == null) return null;
    final rawNum = m
        .group(1)!
        .replaceAll(',', '')
        .replaceAll('\u066C', '')
        .replaceAll(' ', '');
    final val = double.tryParse(rawNum);
    return (val != null && val > 0) ? val : null;
  }
}
