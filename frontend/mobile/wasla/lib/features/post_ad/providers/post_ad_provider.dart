import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// مسودة الإعلان أثناء خطوات النشر.
///
/// قبل كده كانت المسودة معرّفة جوه شاشة اختيار القسم، ومحدش كان بيقراها،
/// و5 من 6 خطوات كانت شاشات فاضية، فمفيش إعلان كان بيوصل للداتابيز أصلاً.
class PostAdDraft {
  final int? categoryId;
  final String? categoryNameAr;
  final String adType;
  final String title;
  final String description;
  final double? price;
  final String priceType;
  final int? cityId;
  final String? cityNameAr;
  final int? districtId;
  final String? districtNameAr;
  final List<XFile> photos;

  /// field_id -> صف جاهز للإدخال في ad_fields (value_text / value_number / value_boolean)
  final Map<int, Map<String, dynamic>> fieldValues;

  const PostAdDraft({
    this.categoryId,
    this.categoryNameAr,
    this.adType = 'offering',
    this.title = '',
    this.description = '',
    this.price,
    this.priceType = 'fixed',
    this.cityId,
    this.cityNameAr,
    this.districtId,
    this.districtNameAr,
    this.photos = const [],
    this.fieldValues = const {},
  });

  bool get hasCategory => categoryId != null;
  bool get hasDetails => title.trim().isNotEmpty && description.trim().isNotEmpty;
  bool get hasLocation => cityId != null;
  bool get isReadyToPublish => hasCategory && hasDetails && hasLocation;

  PostAdDraft copyWith({
    int? categoryId,
    String? categoryNameAr,
    String? adType,
    String? title,
    String? description,
    Object? price = _unset,
    String? priceType,
    int? cityId,
    String? cityNameAr,
    Object? districtId = _unset,
    String? districtNameAr,
    List<XFile>? photos,
    Map<int, Map<String, dynamic>>? fieldValues,
  }) {
    return PostAdDraft(
      categoryId: categoryId ?? this.categoryId,
      categoryNameAr: categoryNameAr ?? this.categoryNameAr,
      adType: adType ?? this.adType,
      title: title ?? this.title,
      description: description ?? this.description,
      price: identical(price, _unset) ? this.price : (price as num?)?.toDouble(),
      priceType: priceType ?? this.priceType,
      cityId: cityId ?? this.cityId,
      cityNameAr: cityNameAr ?? this.cityNameAr,
      districtId: identical(districtId, _unset) ? this.districtId : districtId as int?,
      districtNameAr: districtNameAr ?? this.districtNameAr,
      photos: photos ?? this.photos,
      fieldValues: fieldValues ?? this.fieldValues,
    );
  }
}

const Object _unset = Object();

class PostAdNotifier extends StateNotifier<PostAdDraft> {
  PostAdNotifier() : super(const PostAdDraft());

  void start({required int categoryId, String? categoryNameAr}) {
    state = PostAdDraft(categoryId: categoryId, categoryNameAr: categoryNameAr);
  }

  void setDetails({
    required String title,
    required String description,
    required String adType,
    required Map<int, Map<String, dynamic>> fieldValues,
  }) {
    state = state.copyWith(
      title: title,
      description: description,
      adType: adType,
      fieldValues: fieldValues,
    );
  }

  void setPhotos(List<XFile> photos) {
    state = state.copyWith(photos: photos);
  }

  void setLocation({
    required int cityId,
    String? cityNameAr,
    int? districtId,
    String? districtNameAr,
  }) {
    state = state.copyWith(
      cityId: cityId,
      cityNameAr: cityNameAr,
      districtId: districtId,
      districtNameAr: districtNameAr,
    );
  }

  void setPrice({double? price, required String priceType}) {
    state = state.copyWith(price: price, priceType: priceType);
  }

  void reset() => state = const PostAdDraft();
}

final postAdDraftProvider =
    StateNotifierProvider<PostAdNotifier, PostAdDraft>((ref) => PostAdNotifier());

/// آخر إعلان اتpublished — شاشة النجاح بتقراه.
final lastPublishedAdProvider = StateProvider<String?>((ref) => null);

class PublishOutcome {
  const PublishOutcome({
    required this.adId,
    required this.uploadedPhotos,
    required this.failedPhotos,
  });
  final String adId;
  final int uploadedPhotos;
  final int failedPhotos;
}

/// إنشاء الإعلان فعلياً: صف في ads، بعدين الصور في التخزين و ad_media،
/// بعدين الحقول الديناميكية في ad_fields.
///
/// الترتيب مهم: سياسات RLS بتسمح بإضافة media و fields بس لصاحب الإعلان،
/// فلازم الإعلان يتعمل الأول.
Future<PublishOutcome> publishAd({
  required SupabaseClient client,
  required PostAdDraft draft,
}) async {
  final user = client.auth.currentUser;
  if (user == null) {
    throw StateError('لازم تسجل دخول قبل النشر');
  }
  if (draft.categoryId == null || draft.cityId == null) {
    throw StateError('بيانات الإعلان ناقصة');
  }
  if (draft.title.trim().isEmpty || draft.description.trim().isEmpty) {
    throw StateError('العنوان والتفاصيل مطلوبين');
  }

  final inserted = await client.from('ads').insert({
    'user_id': user.id,
    'category_id': draft.categoryId,
    'title': draft.title.trim(),
    'description': draft.description.trim(),
    'ad_type': draft.adType,
    'price': draft.price,
    'price_type': draft.priceType,
    'city_id': draft.cityId,
    'district_id': draft.districtId,
    // status مش بنبعته: الداتابيز بتحطه pending، والمودريتور هو اللي ينشره.
  }).select('id').single();

  final adId = inserted['id'] as String;

  var uploaded = 0;
  var failed = 0;

  for (var i = 0; i < draft.photos.length; i++) {
    final photo = draft.photos[i];
    try {
      final bytes = await photo.readAsBytes();
      final ext = _extensionOf(photo.name);
      final path = '${user.id}/$adId/${DateTime.now().millisecondsSinceEpoch}_$i$ext';

      await client.storage.from('ads').uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(contentType: photo.mimeType ?? 'image/jpeg', upsert: true),
          );

      final url = client.storage.from('ads').getPublicUrl(path);
      await client.from('ad_media').insert({
        'ad_id': adId,
        'url': url,
        'is_primary': i == 0,
        'sort_order': i,
      });
      uploaded++;
    } catch (_) {
      failed++;
    }
  }

  if (draft.fieldValues.isNotEmpty) {
    final rows = draft.fieldValues.entries
        .where((e) => e.value.isNotEmpty)
        .map((e) => <String, dynamic>{'ad_id': adId, 'field_id': e.key, ...e.value})
        .toList();
    if (rows.isNotEmpty) {
      try {
        await client.from('ad_fields').insert(rows);
      } catch (_) {
        // الحقول الإضافية مش حرجة: الإعلان نفسه اتنشر.
      }
    }
  }

  return PublishOutcome(adId: adId, uploadedPhotos: uploaded, failedPhotos: failed);
}

String _extensionOf(String name) {
  final dot = name.lastIndexOf('.');
  if (dot == -1 || dot == name.length - 1) return '.jpg';
  final ext = name.substring(dot).toLowerCase();
  return ext.length > 5 ? '.jpg' : ext;
}
