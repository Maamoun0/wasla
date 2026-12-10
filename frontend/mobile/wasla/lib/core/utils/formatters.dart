import 'package:intl/intl.dart';
import 'package:timeago/timeago.dart' as timeago;

/// تنسيقات مشتركة للأرقام والتواريخ.
///
/// السبب في وجودها: الأسعار كانت تُطبع بـ toStringAsFixed(0) في مكان،
/// وبـ (price as num) في مكان آخر، وprice في الداتابيز DECIMAL(12,2) قد
/// يرجع من PostgREST كنص. أي اختلاف كان يرمي exception على شاشة المستخدم.

final NumberFormat _decimal = NumberFormat.decimalPattern('en');

/// 4500 -> "4,500 ج.م"
String formatPrice(dynamic price, {String currency = 'ج.م'}) {
  final n = _toNum(price);
  if (n == null) return '';
  return '${_decimal.format(n)} $currency';
}

/// 4500 -> "4,500" بدون عملة
String formatNumber(dynamic value) {
  final n = _toNum(value);
  return n == null ? '' : _decimal.format(n);
}

/// 1200 -> "1.2 ألف" ، 25000 -> "25 ألف"
String formatCompact(dynamic value) {
  final n = _toNum(value);
  if (n == null) return '0';
  if (n < 1000) return _decimal.format(n);
  if (n < 1000000) {
    final k = n / 1000;
    final s = k >= 10 ? k.toStringAsFixed(0) : k.toStringAsFixed(1);
    return '${s.replaceAll('.0', '')} ألف';
  }
  final m = n / 1000000;
  return '${m.toStringAsFixed(1).replaceAll('.0', '')} مليون';
}

/// "منذ ساعتين" مع بديل آمن لو لغة timeago غير مسجلة.
String formatRelative(DateTime date) {
  try {
    return timeago.format(date, locale: 'ar');
  } catch (_) {
    return formatMonthYear(date);
  }
}

const List<String> _arabicMonths = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

/// "أغسطس 2026"
String formatMonthYear(DateTime date) {
  final local = date.toLocal();
  return '${_arabicMonths[local.month - 1]} ${local.year}';
}

/// ينظّف نص البحث قبل ما يتحوّل لفلتر PostgREST.
///
/// الأور() في PostgREST بتقرأ النص كصيغة، فالفاصلة والأقواس والـ% في كلام
/// المستخدم تكسر الطلب. هنا نشيلهم ونقصّر الطول.
String sanitizeSearchQuery(String raw) {
  var q = raw.trim();
  q = q.replaceAll(RegExp(r'[,()"%\\*]'), ' ');
  q = q.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (q.length > 60) q = q.substring(0, 60);
  return q;
}

num? _toNum(dynamic value) {
  if (value == null) return null;
  if (value is num) return value;
  return num.tryParse(value.toString());
}
