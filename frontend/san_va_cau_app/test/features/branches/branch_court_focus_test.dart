import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:san_va_cau_app/features/booking/data/booking_api.dart';
import 'package:san_va_cau_app/features/booking/models/court.dart';
import 'package:san_va_cau_app/features/branches/models/branch.dart';
import 'package:san_va_cau_app/features/branches/pages/branch_detail_page.dart';

class _FocusBookingApi extends BookingApi {
  @override
  Future<List<Court>> getCourts({String? branchId}) async => const [
    Court(
      id: 'court-1',
      branchId: 'branch-1',
      name: 'Sân 1',
      description: 'Thảm tiêu chuẩn',
      status: 'ACTIVE',
    ),
    Court(
      id: 'court-2',
      branchId: 'branch-1',
      name: 'Sân VIP 2',
      description: 'Thảm BWF',
      status: 'ACTIVE',
    ),
  ];

  @override
  Future<List<BookingSlot>> getAvailability({
    required String courtId,
    required String date,
  }) async => const [
    BookingSlot(
      timeSlotId: 'slot-1',
      startTime: '08:00:00',
      endTime: '08:30:00',
      price: 50000,
      isBooked: false,
    ),
  ];
}

void main() {
  group('Branch map resolution and court focus flow', () {
    test(
      'Branch.resolvedMapUrl uses explicit mapUrl or fallback map links',
      () {
        const explicitBranch = Branch(
          id: '1',
          name: 'Chi nhánh Custom',
          address: '10 Lê Lợi',
          openingTime: '06:00',
          closingTime: '22:00',
          status: 'ACTIVE',
          mapUrl: 'https://maps.app.goo.gl/custom',
        );
        expect(explicitBranch.resolvedMapUrl, 'https://maps.app.goo.gl/custom');

        final jsonBranch = Branch.fromJson({
          'id': '2',
          'name': 'Chi nhánh Thủ Đức',
          'address': 'Đường số 2, Trường Thọ',
          'openingTime': '06:00:00',
          'closingTime': '22:00:00',
          'status': 'ACTIVE',
        });
        expect(
          jsonBranch.resolvedMapUrl,
          'https://maps.app.goo.gl/kqmA3zLPSBjaM7496',
        );

        const fallbackBranch = Branch(
          id: '3',
          name: 'Chi nhánh Cần Thơ',
          address: '99 Ninh Kiều',
          openingTime: '06:00',
          closingTime: '22:00',
          status: 'ACTIVE',
        );
        expect(
          fallbackBranch.resolvedMapUrl,
          contains('https://www.google.com/maps/search/?api=1&query='),
        );
      },
    );

    testWidgets(
      'tapping court card opens standalone BookingPage focused on that court',
      (tester) async {
        const branch = Branch(
          id: 'branch-1',
          name: 'Chi nhánh Quận 1',
          address: '55B Nguyễn Thị Minh Khai',
          openingTime: '06:00',
          closingTime: '22:00',
          status: 'ACTIVE',
        );

        await tester.pumpWidget(
          MaterialApp(
            home: BranchDetailPage(
              branch: branch,
              bookingApi: _FocusBookingApi(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Mở bản đồ'), findsOneWidget);
        expect(find.text('Sân VIP 2'), findsOneWidget);

        await tester.scrollUntilVisible(find.text('Sân VIP 2'), 200);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sân VIP 2'));
        await tester.pumpAndSettle();

        expect(find.text('Đặt lịch theo sân'), findsOneWidget);
        expect(find.text('Đang xem'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.arrow_back));
        await tester.pumpAndSettle();

        expect(find.text('Chi tiết chi nhánh'), findsOneWidget);
      },
    );
  });
}
