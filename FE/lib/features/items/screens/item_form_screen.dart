import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../item_photo.dart';
import '../widgets/item_photo_field.dart';
import '../../../app/design_widgets.dart';
import '../widgets/category_picker.dart';
import '../widgets/item_type_selector.dart';
import '../widgets/item_date_field.dart';

import '../../../core/text_validators.dart';
import '../../../core/app_exception.dart';
import '../controllers/item_form_controller.dart';
import '../item.dart';
import '../item_draft.dart';
import '../item_service.dart';

class ItemFormScreen extends StatefulWidget {
  const ItemFormScreen({
    super.key,
    required this.itemService,
    required this.authorId,
    this.initialType = ItemType.lost,
    this.itemId,
    this.photoPicker,
  });
  final ItemService itemService;
  final String authorId;
  final ItemType initialType;
  final String? itemId;
  final ItemPhotoPicker? photoPicker;

  @override
  State<ItemFormScreen> createState() => _ItemFormScreenState();
}

class _ItemFormScreenState extends State<ItemFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _location = TextEditingController();
  final _description = TextEditingController();
  final _handoff = TextEditingController();
  late final _controller = ItemFormController(widget.itemService);
  late ItemType _type = widget.initialType;
  ItemCategory? _category;
  DateTime? _date;
  Timer? _delayTimer;
  bool _delayed = false;
  late bool _loading = widget.itemId != null;
  AppException? _loadError;
  late final _photoPicker =
      widget.photoPicker ??
      ItemPhotoPicker(ownerId: widget.authorId, itemId: widget.itemId);
  SelectedItemPhoto? _photo;
  String? _imagePath;
  String? _photoError;
  bool _pickingPhoto = false;

  Future<void> _pickPhoto({bool recover = false}) async {
    if (_pickingPhoto || _controller.action.isBusy) return;
    setState(() {
      _pickingPhoto = true;
      if (!recover) _photoError = null;
    });
    try {
      final photo = recover
          ? await _photoPicker.recover()
          : await _photoPicker.pick();
      if (mounted && photo != null) {
        setState(() {
          _photo = photo;
          _imagePath = null;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _photoError = error is PlatformException
              ? '사진을 열지 못했어요. 기기 설정에서 사진 접근 권한을 확인해 주세요.'
              : AppException.from(error).message,
        );
      }
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.itemId != null) _load();
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      _pickPhoto(recover: true);
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final item = await widget.itemService.getItem(widget.itemId!);
      if (item == null || item.status == ItemStatus.completed) {
        throw const AppException(
          AppErrorCode.validation,
          '글이 없거나 이미 완료되어 수정할 수 없어요.',
        );
      }
      if (item.authorId != widget.authorId) {
        throw const AppException(AppErrorCode.validation, '본인 게시글만 수정할 수 있어요.');
      }
      if (!mounted) return;
      final day = item.occurredAt.toUtc().add(const Duration(hours: 9));
      setState(() {
        _imagePath = item.imagePath;
        _type = item.type;
        _category = item.category;
        _title.text = item.title;
        _location.text = item.location;
        _description.text = item.description;
        _handoff.text = item.handoffInfo;
        _date = DateTime(day.year, day.month, day.day);
        _loading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _loadError = AppException.from(error);
          _loading = false;
        });
      }
    }
  }

  Future<void> _save() async {
    if (_pickingPhoto || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _delayed = false);
    _delayTimer?.cancel();
    _delayTimer = Timer(const Duration(seconds: 10), () {
      if (mounted && _controller.action.isBusy) setState(() => _delayed = true);
    });
    final date = _date!;
    final saved = await _controller.save(
      authorId: widget.authorId,
      itemId: widget.itemId,
      photo: _photo,
      draft: ItemDraft(
        type: _type,
        category: _category!,
        title: _title.text,
        location: _location.text,
        description: _description.text,
        occurredAt: DateTime.utc(
          date.year,
          date.month,
          date.day,
        ).subtract(const Duration(hours: 9)),
        handoffInfo: _handoff.text,
        imagePath: _imagePath,
      ),
    );
    _delayTimer?.cancel();
    if (!mounted) return;
    if (!saved &&
        widget.itemId != null &&
        _controller.action.error?.code == AppErrorCode.conflict) {
      final messenger = ScaffoldMessenger.of(context);
      // false는 편집 중 상태 충돌, true는 저장 성공, null은 취소다.
      Navigator.of(context).pop(false);
      showAppNotice(messenger, _controller.action.error!.message);
      return;
    }
    if (saved) {
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop(true);
      showAppNotice(
        messenger,
        widget.itemId == null ? '게시글을 등록했어요.' : '변경사항을 저장했어요.',
      );
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    for (final field in [_title, _location, _description, _handoff]) {
      field.dispose();
    }
    _controller.dispose();
    super.dispose();
  }

  Widget _textField(
    TextEditingController controller,
    String label,
    int length, {
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: FieldLabel(
      label,
      child: TextFormField(
        key: ValueKey('item-$label'),
        controller: controller,
        enabled: !_controller.action.isBusy,
        decoration: InputDecoration(hintText: '$label 입력해주세요'),
        maxLines: lines,
        validator: (value) => TextValidators.requiredText(
          value ?? '',
          label: label,
          maxLength: length,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller.action,
    builder: (context, _) {
      final busy = _controller.action.isBusy || _pickingPhoto;
      return PopScope(
        canPop: !busy,
        child: Scaffold(
          appBar: AppBar(
            title: Text(widget.itemId == null ? '물품 등록' : '물품 수정'),
            centerTitle: true,
            leading: DesignBackButton(enabled: !busy),
          ),
          body: _loading
              ? const Center(child: CircularProgressIndicator())
              : _loadError != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_loadError!.message),
                      TextButton(onPressed: _load, child: const Text('다시 조회')),
                    ],
                  ),
                )
              : SafeArea(
                  top: false,
                  child: Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        Expanded(
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                            children: [
                              ItemTypeSelector(
                                value: _type,
                                onChanged: busy
                                    ? null
                                    : (type) => setState(() => _type = type),
                              ),
                              const SizedBox(height: 16),
                              ItemPhotoField(
                                service: widget.itemService,
                                photo: _photo,
                                path: _imagePath,
                                busy: busy,
                                error: _photoError,
                                onPick: () => _pickPhoto(),
                                onRemove: () => setState(() {
                                  _photo = null;
                                  _imagePath = null;
                                  _photoError = null;
                                }),
                              ),
                              const SizedBox(height: 16),
                              _textField(_title, '물품명', 50),
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final category = FieldLabel(
                                    '카테고리',
                                    child: ItemCategoryField(
                                      value: _category,
                                      onChanged: busy
                                          ? null
                                          : (category) => setState(
                                              () => _category = category,
                                            ),
                                    ),
                                  );
                                  final date = FieldLabel(
                                    '${_type.label} 날짜',
                                    child: ItemDateField(
                                      value: _date,
                                      type: _type,
                                      onChanged: busy
                                          ? null
                                          : (date) =>
                                                setState(() => _date = date),
                                    ),
                                  );
                                  if (constraints.maxWidth < 320) {
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        category,
                                        const SizedBox(height: 16),
                                        date,
                                      ],
                                    );
                                  }
                                  return Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(child: category),
                                      const SizedBox(width: 12),
                                      Expanded(child: date),
                                    ],
                                  );
                                },
                              ),
                              const SizedBox(height: 16),
                              _textField(_location, '장소', 80),
                              _textField(_description, '특징 설명', 500, lines: 3),
                              _textField(
                                _handoff,
                                _type == ItemType.lost ? '연락받는 방법' : '보관·인계 방법',
                                300,
                                lines: 2,
                              ),
                              Text(
                                '승인된 연락·보관 절차를 안내해 주세요. 전화번호나 학생증 번호 공개는 필요하지 않아요.',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              if (_controller.action.error != null)
                                Text(
                                  _controller.action.error!.message,
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                ),
                              if (_delayed && busy)
                                const Text(
                                  '저장 확인이 지연되고 있어요. 새 글을 만들지 않고 결과를 기다리고 있어요.',
                                ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
                          child: SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: busy ? null : _save,
                              child: Text(
                                busy
                                    ? '저장 중…'
                                    : widget.itemId == null
                                    ? '등록하기'
                                    : '변경사항 저장',
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      );
    },
  );
}
