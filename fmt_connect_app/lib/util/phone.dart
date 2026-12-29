String digitsOnly(String s) => s.replaceAll(RegExp(r'[^0-9]'), '');

bool hasLetter(String s) => RegExp(r'\p{L}', unicode: true).hasMatch(s);

/// One key for the many ways a number gets written:
/// "+91 98765 43210", "0091 9876543210", "098765 43210" and "9876543210"
/// all become "919876543210" — the form WhatsApp and the CRM store.
///
/// Only Indian mobile numbers get a country code added. Any other number
/// saved without one is left alone, because guessing its country could put
/// the wrong person's name on a chat.
String phoneKey(String raw) {
  final s = raw.trim();
  var d = digitsOnly(s);
  if (s.startsWith('+')) return d;
  if (d.startsWith('00')) return d.substring(2);
  if (d.length == 11 && d.startsWith('0')) d = d.substring(1);
  if (d.length == 10 && RegExp(r'^[6-9]').hasMatch(d)) return '91$d';
  return d;
}

/// Last 10 digits — matches a stored number with or without country code.
String phoneTail(String key) =>
    key.length <= 10 ? key : key.substring(key.length - 10);
