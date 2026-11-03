import 'dart:async';

import 'package:flutter/material.dart';
import '../../../app/app_theme.dart';
import '../../../app/design_widgets.dart';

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
  });
  final ItemService itemService;
  final String authorId;
  final ItemType initialType;
  final String? itemId;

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

  @override
  void initState() {
    super.initState();
    if (widget.itemId != null) _load();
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

  Future<void> _pickDate() async {
    final now = DateTime.now().toUtc().add(const Duration(hours: 9));
    final today = DateTime(now.year, now.month, now.day);
    final selected = await showDatePicker(
      context: context,
      cancelText: '취소',
      confirmText: '확인',
      helpText: '날짜 선택',
      initialDate: _date ?? today,
      firstDate: DateTime(2000),
      lastDate: today,
    );
    if (selected != null && mounted) setState(() => _date = selected);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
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
      messenger.clearSnackBars();
      messenger.showSnackBar(
        SnackBar(content: Text(_controller.action.error!.message)),
      );
      return;
    }
    if (saved) {
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop(true);
      messenger.clearSnackBars();
      messenger.showSnackBar(
        SnackBar(
          content: Text(widget.itemId == null ? '게시글을 등록했어요.' : '변경사항을 저장했어요.'),
        ),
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
      final busy = _controller.action.isBusy;
      return PopScope(
        canPop: !busy,
        child: Scaffold(
          appBar: AppBar(
            title: Text(widget.itemId == null ? '물품 등록' : '물품 수정'),
            leading: const DesignBackButton(),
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
                              SegmentedButton<ItemType>(
                                segments: [
                                  for (final type in ItemType.values)
                                    ButtonSegment(
                                      value: type,
                                      label: Text(type.label),
                                    ),
                                ],
                                selected: {_type},
                                onSelectionChanged: busy
                                    ? null
                                    : (selection) => setState(
                                        () => _type = selection.single,
                                      ),
                                style: ButtonStyle(
                                  backgroundColor:
                                      WidgetStateProperty.resolveWith(
                                        (states) =>
                                            states.contains(
                                              WidgetState.selected,
                                            )
                                            ? AppTheme.brandSoft
                                            : AppTheme.surface,
                                      ),
                                  foregroundColor: const WidgetStatePropertyAll(
                                    AppTheme.ink,
                                  ),
                                  side: WidgetStateProperty.resolveWith(
                                    (states) => BorderSide(
                                      color:
                                          states.contains(WidgetState.selected)
                                          ? AppTheme.brandColor
                                          : AppTheme.surface,
                                    ),
                                  ),
                                  shape: WidgetStatePropertyAll(
                                    RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  minimumSize: const WidgetStatePropertyAll(
                                    Size(0, 44),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              _textField(_title, '물품명', 50),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: FieldLabel(
                                      '카테고리',
                                      child:
                                          DropdownButtonFormField<ItemCategory>(
                                            initialValue: _category,
                                            isExpanded: true,
                                            icon: const DesignIcon(
                                              'chevron_down',
                                              size: 18,
                                            ),
                                            decoration: const InputDecoration(
                                              hintText: '선택',
                                            ),
                                            items: [
                                              for (final value
                                                  in ItemCategory.values)
                                                DropdownMenuItem(
                                                  value: value,
                                                  child: Text(value.label),
                                                ),
                                            ],
                                            onChanged: busy
                                                ? null
                                                : (value) => setState(
                                                    () => _category = value,
                                                  ),
                                            validator: (value) => value == null
                                                ? '카테고리를 선택해 주세요.'
                                                : null,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: FieldLabel(
                                      '${_type.label} 날짜',
                                      child: FormField<DateTime>(
                                        validator: (_) => _date == null
                                            ? '날짜를 선택해 주세요.'
                                            : null,
                                        builder: (state) => Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            OutlinedButton(
                                              style: OutlinedButton.styleFrom(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 12,
                                                    ),
                                                textStyle: const TextStyle(
                                                  fontFamily: 'NotoSansKR',
                                                  fontSize: 13,
                                                ),
                                              ),
                                              onPressed: busy
                                                  ? null
                                                  : () async {
                                                      await _pickDate();
                                                      if (mounted) {
                                                        state.didChange(_date);
                                                      }
                                                    },
                                              child: Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      _date == null
                                                          ? '날짜 선택'
                                                          : '${_date!.year}.${_date!.month}.${_date!.day}',
                                                    ),
                                                  ),
                                                  const DesignIcon(
                                                    'calendar',
                                                    size: 16,
                                                  ),
                                                ],
                                              ),
                                            ),
                                            if (state.hasError)
                                              Text(
                                                state.errorText!,
                                                style: TextStyle(
                                                  color: Theme.of(
                                                    context,
                                                  ).colorScheme.error,
                                                  fontSize: 12,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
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
