import 'package:flutter_test/flutter_test.dart';
import 'package:wasla/core/utils/formatters.dart';
import 'package:wasla/features/post_ad/providers/post_ad_provider.dart';

void main() {
  group('formatPrice', () {
    test('formats numbers with thousands separator', () {
      expect(formatPrice(4500), '4,500 ج.م');
      expect(formatPrice(1234567), '1,234,567 ج.م');
    });
    test('accepts numeric strings (PostgREST decimals)', () {
      expect(formatPrice('4500.00'), '4,500 ج.م');
    });
    test('null and garbage give empty string, never throw', () {
      expect(formatPrice(null), '');
      expect(formatPrice('abc'), '');
    });
  });

  group('formatCompact', () {
    test('small, thousands, millions', () {
      expect(formatCompact(950), '950');
      expect(formatCompact(1200), '1.2 ألف');
      expect(formatCompact(25000), '25 ألف');
      expect(formatCompact(2500000), '2.5 مليون');
    });
  });

  group('sanitizeSearchQuery', () {
    test('removes characters that break PostgREST or()', () {
      expect(sanitizeSearchQuery('سباك, (المعادي)%'), 'سباك المعادي');
    });
    test('caps length', () {
      expect(sanitizeSearchQuery('أ' * 200).length, 60);
    });
  });

  group('formatMonthYear', () {
    test('arabic month', () {
      expect(formatMonthYear(DateTime(2026, 8, 5)), 'أغسطس 2026');
    });
  });

  group('PostAdDraft', () {
    test('not ready until category, details and city are set', () {
      var d = const PostAdDraft();
      expect(d.isReadyToPublish, false);
      d = d.copyWith(categoryId: 3, title: 'سباك', description: 'تفاصيل');
      expect(d.isReadyToPublish, false);
      d = d.copyWith(cityId: 1);
      expect(d.isReadyToPublish, true);
    });
    test('copyWith can clear price and district', () {
      final d = const PostAdDraft().copyWith(price: 10, districtId: 4);
      final cleared = d.copyWith(price: null, districtId: null);
      expect(cleared.price, isNull);
      expect(cleared.districtId, isNull);
    });
    test('notifier reset and start', () {
      final n = PostAdNotifier();
      n.start(categoryId: 7, categoryNameAr: 'سباكة');
      expect(n.state.categoryId, 7);
      n.reset();
      expect(n.state.hasCategory, false);
    });
  });
}
