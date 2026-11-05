import 'item.dart';

/// 작성자가 입력할 값만 포함한다. 작성자·상태·생성 시각은 포함하지 않는다.
class ItemDraft {
  const ItemDraft({
    required this.type,
    required this.category,
    required this.title,
    required this.description,
    required this.location,
    required this.occurredAt,
    required this.handoffInfo,
    this.imagePath,
  });

  final ItemType type;
  final ItemCategory category;
  final String title;
  final String description;
  final String location;
  final DateTime occurredAt;
  final String handoffInfo;
  final String? imagePath;

  ItemDraft withImagePath(String? path) => ItemDraft(
    type: type,
    category: category,
    title: title,
    description: description,
    location: location,
    occurredAt: occurredAt,
    handoffInfo: handoffInfo,
    imagePath: path,
  );
}
