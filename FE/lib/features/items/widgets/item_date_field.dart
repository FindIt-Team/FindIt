import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../../../app/app_theme.dart';
import '../item.dart';

class ItemDateField extends StatelessWidget {
  const ItemDateField({
    super.key,
    this.value,
    this.onChanged,
    required this.type,
  });
  final DateTime? value;
  final ValueChanged<DateTime>? onChanged;
  final ItemType type;

  @override
  Widget build(BuildContext context) => FormField<DateTime>(
    key: ValueKey(value),
    initialValue: value,
    enabled: onChanged != null,
    validator: (date) => date == null ? '날짜를 선택해 주세요.' : null,
    builder: (state) => Semantics(
      button: true,
      enabled: onChanged != null,
      child: InkWell(
        key: const ValueKey('item-date-picker'),
        borderRadius: BorderRadius.circular(12),
        onTap: onChanged == null
            ? null
            : () async {
                FocusScope.of(context).unfocus();
                final koreaNow = DateTime.now().toUtc().add(
                  const Duration(hours: 9),
                );
                final today = DateTime(
                  koreaNow.year,
                  koreaNow.month,
                  koreaNow.day,
                );
                final selected = await showModalBottomSheet<DateTime>(
                  context: context,
                  showDragHandle: true,
                  useSafeArea: true,
                  isScrollControlled: true,
                  backgroundColor: Colors.white,
                  constraints: BoxConstraints(
                    maxWidth: 480,
                    maxHeight: MediaQuery.sizeOf(context).height * .92,
                  ),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                  ),
                  builder: (context) => Localizations.override(
                    context: context,
                    locale: const Locale('ko'),
                    delegates: GlobalMaterialLocalizations.delegates,
                    child: _DateSheet(
                      initialDate: value ?? today,
                      today: today,
                      type: type,
                    ),
                  ),
                );
                if (!context.mounted || !state.mounted || selected == null) {
                  return;
                }
                state.didChange(selected);
                onChanged?.call(selected);
              },
        child: InputDecorator(
          decoration: InputDecoration(
            enabled: onChanged != null,
            errorText: state.errorText,
            suffixIcon: const Icon(
              Icons.calendar_today_outlined,
              size: 18,
              color: AppTheme.muted,
            ),
          ),
          child: Text(
            value == null ? '날짜 선택' : _dateLabel(value!),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: value == null ? AppTheme.hint : AppTheme.ink,
            ),
          ),
        ),
      ),
    ),
  );
}

String _dateLabel(DateTime date) =>
    '${date.year}.${date.month.toString().padLeft(2, '0')}.${date.day.toString().padLeft(2, '0')}';

class _DateSheet extends StatefulWidget {
  const _DateSheet({
    required this.initialDate,
    required this.today,
    required this.type,
  });
  final DateTime initialDate;
  final DateTime today;
  final ItemType type;
  @override
  State<_DateSheet> createState() => _DateSheetState();
}

class _DateSheetState extends State<_DateSheet> {
  late DateTime _selected = widget.initialDate.isAfter(widget.today)
      ? widget.today
      : DateUtils.dateOnly(widget.initialDate);
  @override
  Widget build(BuildContext context) => Theme(
    data: Theme.of(context).copyWith(
      datePickerTheme: DatePickerThemeData(
        backgroundColor: Colors.white,
        toggleButtonTextStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: AppTheme.ink,
        ),
        subHeaderForegroundColor: AppTheme.muted,
        weekdayStyle: const TextStyle(
          fontSize: 12,
          color: AppTheme.muted,
          fontWeight: FontWeight.w400,
        ),
        dayStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w400),
        dayForegroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? AppTheme.hint
              : AppTheme.ink,
        ),
        dayBackgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppTheme.brandSoft
              : Colors.transparent,
        ),
        dayShape: WidgetStateProperty.resolveWith(
          (states) => CircleBorder(
            side: states.contains(WidgetState.selected)
                ? const BorderSide(color: AppTheme.brandColor)
                : BorderSide.none,
          ),
        ),
        todayForegroundColor: const WidgetStatePropertyAll(AppTheme.ink),
        todayBackgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppTheme.brandSoft
              : Colors.transparent,
        ),
        todayBorder: const BorderSide(color: AppTheme.brandColor),
        yearStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w400),
        yearForegroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? AppTheme.hint
              : AppTheme.ink,
        ),
        yearBackgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppTheme.brandSoft
              : Colors.transparent,
        ),
        dividerColor: AppTheme.border,
      ),
    ),
    child: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          MediaQuery.sizeOf(context).width < 360 ? 16 : 24,
          0,
          MediaQuery.sizeOf(context).width < 360 ? 16 : 24,
          20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${widget.type.label} 날짜 선택',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              _dateLabel(_selected),
              style: const TextStyle(fontSize: 14, color: AppTheme.muted),
            ),
            CalendarDatePicker(
              key: const ValueKey('item-calendar'),
              initialDate: _selected,
              currentDate: widget.today,
              firstDate: DateTime(
                widget.initialDate.year < 2000 ? widget.initialDate.year : 2000,
              ),
              lastDate: widget.today,
              onDateChanged: (date) => setState(() => _selected = date),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('취소'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(_selected),
                    child: const Text('확인'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
