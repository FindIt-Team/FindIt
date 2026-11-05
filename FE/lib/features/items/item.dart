enum ItemType {
  lost('LOST', '분실'),
  found('FOUND', '습득');

  const ItemType(this.code, this.label);
  final String code;
  final String label;
}

enum ItemCategory {
  electronics('ELECTRONICS', '전자기기'),
  wallet('WALLET', '지갑·카드'),
  clothing('CLOTHING', '의류'),
  lifestyle('LIFESTYLE', '생활용품'),
  other('OTHER', '기타');

  const ItemCategory(this.code, this.label);
  final String code;
  final String label;
}

enum ItemStatus {
  open('OPEN'),
  completed('COMPLETED');

  const ItemStatus(this.code);
  final String code;
}

/// Firestore Timestamp 등 SDK 타입을 포함하지 않는 불변 게시글.
class Item {
  const Item({
    required this.id,
    required this.authorId,
    required this.type,
    required this.category,
    required this.title,
    required this.description,
    required this.location,
    required this.occurredAt,
    required this.handoffInfo,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.imageUrl,
    this.imagePath,
    this.authorNickname = '',
  });

  final String id;
  final String authorId;
  final String authorNickname;
  final ItemType type;
  final ItemCategory category;
  final String title;
  final String description;
  final String location;
  final DateTime occurredAt;
  final String handoffInfo;
  final ItemStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? imageUrl;
  final String? imagePath;

  String get statusLabel => switch (status) {
    ItemStatus.completed => '반환 완료',
    ItemStatus.open => type == ItemType.lost ? '찾는 중' : '보관 중',
  };
}

class ItemPage {
  ItemPage({
    required List<Item> items,
    this.isFromCache = false,
    this.hasMore = false,
  }) : items = List.unmodifiable(items);
  final List<Item> items;
  final bool isFromCache;
  final bool hasMore;
}

class ItemListQuery {
  const ItemListQuery({
    this.onlyOpen = false,
    this.type,
    this.category,
    this.oldestFirst = false,
    this.limit,
  });

  final bool onlyOpen;
  final ItemType? type;
  final ItemCategory? category;
  final bool oldestFirst;
  final int? limit;
}
