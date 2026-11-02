import '../../core/text_validators.dart';
import 'item_draft.dart';

class ItemValidators {
  ItemValidators._();

  static String? draft(ItemDraft draft, {DateTime? now}) {
    final checks = [
      TextValidators.requiredText(draft.title, label: '물품명', maxLength: 50),
      TextValidators.requiredText(draft.location, label: '장소', maxLength: 80),
      TextValidators.requiredText(
        draft.description,
        label: '특징 설명',
        maxLength: 500,
      ),
      TextValidators.requiredText(
        draft.handoffInfo,
        label: '연락·인계 안내',
        maxLength: 300,
      ),
    ];
    for (final error in checks) {
      if (error != null) return error;
    }
    // 날짜 경계는 기기 시간대와 관계없이 한국 시간으로 판단한다.
    final current = (now ?? DateTime.now()).toUtc().add(
      const Duration(hours: 9),
    );
    final occurred = draft.occurredAt.toUtc().add(const Duration(hours: 9));
    final today = DateTime.utc(current.year, current.month, current.day);
    final day = DateTime.utc(occurred.year, occurred.month, occurred.day);
    return day.isAfter(today) ? '미래 날짜는 선택할 수 없어요.' : null;
  }
}
