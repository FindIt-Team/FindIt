import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:findit/app/app_theme.dart';
import 'package:findit/features/items/item.dart';
import 'package:findit/features/items/widgets/item_date_field.dart';

void main() {
  testWidgets('리뷰: 미래 날짜가 들어와도 달력 초기값만 보정하고 취소 시 입력을 바꾸지 않는다', (tester) async {
    final value = DateTime.now().add(const Duration(days: 370));
    DateTime? changed;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Form(
            child: ItemDateField(
              value: value,
              type: ItemType.lost,
              onChanged: (date) => changed = date,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('item-date-picker')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final calendar = tester.widget<CalendarDatePicker>(
      find.byType(CalendarDatePicker),
    );
    expect(calendar.initialDate, calendar.lastDate);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(changed, isNull);
  });
  testWidgets('리뷰: 기존 날짜가 2000년 이전이어도 달력을 열고 취소할 수 있다', (tester) async {
    final value = DateTime(1999, 12, 31);
    DateTime? changed;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Form(
            child: ItemDateField(
              value: value,
              type: ItemType.lost,
              onChanged: (date) => changed = date,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('item-date-picker')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester
          .widget<CalendarDatePicker>(find.byType(CalendarDatePicker))
          .initialDate,
      value,
    );
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(changed, isNull);
  });
  testWidgets('달력은 한국어로 표시되고 취소는 기존 날짜를 보존하며 확인만 선택 날짜를 적용한다', (tester) async {
    DateTime value = DateTime(2024, 2, 28);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Form(
              child: ItemDateField(
                value: value,
                type: ItemType.lost,
                onChanged: (date) => setState(() => value = date),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('item-date-picker')));
    await tester.pumpAndSettle();
    expect(find.text('분실 날짜 선택'), findsOneWidget);
    expect(find.text('월'), findsOneWidget);
    await tester.tap(find.text('29'));
    await tester.pumpAndSettle();
    expect(value, DateTime(2024, 2, 28));
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(find.text('2024.02.28'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('item-date-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('29'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    expect(value, DateTime(2024, 2, 29));
    expect(find.text('2024.02.29'), findsOneWidget);
    expect(find.byType(CalendarDatePicker), findsNothing);
  });
}
