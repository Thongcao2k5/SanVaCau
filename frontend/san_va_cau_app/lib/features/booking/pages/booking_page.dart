import '../../../core/widgets/app_image.dart';
import '../../../core/widgets/badminton_racket_icon.dart';

import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../../core/storage/token_storage.dart';
import '../../auth/data/auth_api.dart';
import '../../auth/pages/account_page.dart';
import '../../../core/theme/app_colors.dart';
import '../../branches/data/branch_api.dart';
import '../../branches/models/branch.dart';
import '../data/booking_api.dart';
import '../models/court.dart';
import '../widgets/booking_timeline.dart';
import 'court_detail_page.dart';
import '../../payments/data/payment_api.dart';

class BookingPage extends StatefulWidget {
  const BookingPage({
    super.key,
    this.initialBranch,
    this.initialCourtId,
    this.isStandalone = false,
    this.branchApi,
    this.bookingApi,
    this.onTimelineVisibilityChanged,
    this.authApi,
    this.paymentApi,
  });

  final Branch? initialBranch;
  final String? initialCourtId;
  final bool isStandalone;
  final BranchApi? branchApi;
  final BookingApi? bookingApi;
  final ValueChanged<bool>? onTimelineVisibilityChanged;
  final AuthApi? authApi;
  final PaymentApi? paymentApi;

  @override
  State<BookingPage> createState() => _BookingPageState();
}

class _BookingPageState extends State<BookingPage> {
  late final BranchApi _branchApi = widget.branchApi ?? BranchApi();
  late final BookingApi _bookingApi = widget.bookingApi ?? BookingApi();
  late Future<List<Branch>> _branchesFuture;
  Future<List<CourtSchedule>>? _scheduleFuture;
  Branch? _branch;

  DateTime _date = DateUtils.dateOnly(DateTime.now());
  final Map<String, CourtSlotSelection> _selected = {};
  bool _submitting = false;
  bool _checkingLogin = false;
  bool _hasScrolledToInitialCourt = false;
  final TokenStorage _tokenStorage = TokenStorage();
  final ScrollController _verticalScrollController = ScrollController();
  double _zoom = 1;

  String get _dateKey =>
      '${_date.year}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}';
  String get _dateLabel =>
      '${_date.day.toString().padLeft(2, '0')}/${_date.month.toString().padLeft(2, '0')}/${_date.year}';
  double get _total =>
      _selected.values.fold(0, (sum, slot) => sum + slot.slot.price);
  String _money(double value) =>
      '${value.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')} đ';

  @override
  void initState() {
    super.initState();
    _branchesFuture = widget.isStandalone && widget.initialBranch != null
        ? Future.value([widget.initialBranch!])
        : _branchApi.getBranches();
    if (widget.initialBranch != null) {
      _chooseBranch(widget.initialBranch!, notify: false);
    }
  }

  @override
  void dispose() {
    _verticalScrollController.dispose();
    super.dispose();
  }

  void _scrollToInitialCourt(List<CourtSchedule> schedules) {
    final targetCourtId = widget.initialCourtId;
    if (_hasScrolledToInitialCourt || targetCourtId == null) return;
    _hasScrolledToInitialCourt = true;
    final index = schedules.indexWhere(
      (schedule) => schedule.court.id == targetCourtId,
    );
    if (index <= 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_verticalScrollController.hasClients) return;
      final maxExtent = _verticalScrollController.position.maxScrollExtent;
      final targetOffset = (index * BookingTimeline.rowHeight).clamp(
        0.0,
        maxExtent,
      );
      _verticalScrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<List<CourtSchedule>> _loadSchedule(
    String branchId,
    String date,
  ) async {
    final courts = await _bookingApi.getCourts(branchId: branchId);
    return Future.wait(
      courts.map((court) async {
        try {
          final slots = await _bookingApi.getAvailability(
            courtId: court.id,
            date: date,
          );
          return CourtSchedule(court: court, slots: slots);
        } catch (_) {
          return CourtSchedule(court: court, slots: const [], hasError: true);
        }
      }),
    );
  }

  void _chooseBranch(Branch branch, {bool notify = true}) {
    setState(() {
      _branch = branch;

      _selected.clear();
      _scheduleFuture = _loadSchedule(branch.id, _dateKey);
    });
    if (notify) widget.onTimelineVisibilityChanged?.call(true);
  }

  void _backToBranches() {
    if (_submitting) return;
    setState(() {
      _branch = null;
      _selected.clear();
    });
    widget.onTimelineVisibilityChanged?.call(false);
  }

  void _refresh() {
    setState(() {
      _selected.clear();

      _scheduleFuture = _loadSchedule(_branch!.id, _dateKey);
    });
  }

  void _changeDate(DateTime date) {
    setState(() {
      _date = DateUtils.dateOnly(date);

      _selected.clear();
      _scheduleFuture = _loadSchedule(_branch!.id, _dateKey);
    });
  }

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(today) ? today : _date,
      firstDate: today,
      lastDate: today.add(const Duration(days: 30)),
    );
    if (picked != null && mounted) _changeDate(picked);
  }

  Map<String, List<String>> get _courtSlots {
    final groups = <String, List<String>>{};
    for (final selection in _selected.values) {
      groups
          .putIfAbsent(selection.court.id, () => [])
          .add(selection.slot.timeSlotId);
    }
    return groups;
  }

  void _toggle(Court court, BookingSlot slot) {
    final key = '${court.id}:${slot.timeSlotId}';
    setState(() {
      if (_selected.containsKey(key)) {
        _selected.remove(key);
      } else {
        _selected[key] = CourtSlotSelection(court: court, slot: slot);
      }
    });
  }

  Future<void> _review() async {
    if (_selected.isEmpty || _checkingLogin) return;
    setState(() => _checkingLogin = true);
    try {
      final token = await _tokenStorage.readToken();
      if (!mounted) return;
      if (token == null || token.isEmpty) {
        await _openLogin();
        return;
      }
    } finally {
      if (mounted) setState(() => _checkingLogin = false);
    }
    if (!mounted) return;
    final slots = _selected.values.toList()
      ..sort((a, b) {
        final courtOrder = a.court.name.compareTo(b.court.name);
        return courtOrder != 0
            ? courtOrder
            : a.slot.startTime.compareTo(b.slot.startTime);
      });
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.event_available_rounded,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Xác nhận đặt sân',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          'Kiểm tra lại lịch sân trước khi hoàn tất',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.ink, Color(0xFF282E3D)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _branch!.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_courtSlots.length} sân • $_dateLabel',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.78),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              for (final slot in slots)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.borderMuted),
                  ),
                  child: Row(
                    children: [
                      const BadmintonRacketIcon(
                        size: 18,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${slot.court.name}: ${slot.slot.startTime.substring(0, 5)} – ${slot.slot.endTime.substring(0, 5)}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        _money(slot.slot.price),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.18),
                  ),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Tổng tiền',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    Text(
                      _money(_total),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.payments_outlined,
                      size: 18,
                      color: AppColors.textSecondary,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Thanh toán tiền mặt tại sân. Nhân viên sẽ xác nhận sau khi nhận tiền.',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Xác nhận đặt sân'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed == true && mounted) await _submit();
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      await _bookingApi.createBookings(
        bookingDate: _dateKey,
        courtSlots: _courtSlots,
        paymentMethod: 'CASH',
      );
      if (!mounted) return;
      _refresh();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Đặt sân thành công. Vui lòng thanh toán tiền mặt tại sân.',
          ),
        ),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 401) {
        await _tokenStorage.clearToken();
        if (mounted) await _openLogin();
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.statusCode == 409
                ? 'Khung giờ vừa được đặt. Vui lòng chọn giờ khác.'
                : error.message,
          ),
        ),
      );
      if (error.statusCode == 409) _refresh();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không thể đặt sân. Kiểm tra kết nối và thử lại.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _openLogin() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AccountPage(
          authApi: widget.authApi,
          returnAfterAuthentication: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      _branch == null ? _branchPicker() : _timelinePage();

  Widget _branchPicker() => Scaffold(
    appBar: AppBar(title: const Text('Đặt sân')),
    body: FutureBuilder<List<Branch>>(
      future: _branchesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _error(
            'Không thể tải chi nhánh',
            () => setState(() => _branchesFuture = _branchApi.getBranches()),
          );
        }
        final branches = snapshot.data ?? [];
        if (branches.isEmpty) {
          return const Center(child: Text('Chưa có chi nhánh hoạt động.'));
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 108),
          children: [
            Text(
              'Bạn muốn chơi ở đâu?',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.3),
            ),
            const SizedBox(height: 6),
            const Text(
              'Chọn chi nhánh để xem lịch trống và đặt sân.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 18),
            for (final branch in branches)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.borderMuted),
                    boxShadow: AppColors.cardShadow,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: ValueKey('branch-${branch.id}'),
                      onTap: () => _chooseBranch(branch),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (branch.imageUrl?.isNotEmpty == true)
                            AspectRatio(
                              aspectRatio: 16 / 9,
                              child: AppImage(
                                source: branch.imageUrl!,
                                width: double.infinity,
                                height: double.infinity,
                                fit: BoxFit.cover,
                                fallback: _branchPlaceholder(),
                              ),
                            )
                          else
                            _branchPlaceholder(),
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  branch.name,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      Icons.location_on_outlined,
                                      size: 18,
                                      color: AppColors.primary,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        branch.address,
                                        style: const TextStyle(
                                          color: AppColors.textSecondary,
                                          height: 1.35,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceMuted,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    'Giờ mở cửa: ${_shortTime(branch.openingTime)} – ${_shortTime(branch.closingTime)}',
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                const Divider(height: 1),
                                const SizedBox(height: 12),
                                const Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Xem lịch & đặt sân',
                                        style: TextStyle(
                                          color: AppColors.primary,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    Icon(
                                      Icons.arrow_forward_rounded,
                                      color: AppColors.primary,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );

  String _shortTime(String value) =>
      value.length >= 5 ? value.substring(0, 5) : value;
  Widget _branchPlaceholder() => Container(
    height: 100,
    width: double.infinity,
    color: AppColors.primarySoft,
    child: const Center(child: BadmintonRacketIcon(size: 56, duotone: true)),
  );

  Widget _timelinePage() => PopScope(
    canPop: widget.isStandalone && !_submitting,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop && !widget.isStandalone) _backToBranches();
    },
    child: Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.ink,
        foregroundColor: Colors.white,
        leading: IconButton(
          onPressed: _submitting
              ? null
              : widget.isStandalone
              ? () => Navigator.of(context).maybePop()
              : _backToBranches,
          icon: const Icon(Icons.arrow_back),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Đặt lịch theo sân',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            Text(
              _branch!.name,
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withValues(alpha: 0.78),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _submitting ? null : _refresh,
            tooltip: 'Làm mới lịch',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: AppColors.ink,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Chọn ngày đặt sân',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _submitting ? null : _pickDate,
                      style: TextButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.14),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                      icon: const Icon(Icons.calendar_month_outlined, size: 18),
                      label: Text(_dateLabel),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    TimelineLegend(color: Colors.white, label: 'Trống'),
                    TimelineLegend(color: AppColors.info, label: 'Đã đặt'),
                    TimelineLegend(color: Color(0xFF9CA3AF), label: 'Khóa'),
                    TimelineLegend(
                      color: AppColors.primary,
                      label: 'Đang chọn',
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            color: AppColors.surfaceMuted,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                const Icon(
                  Icons.swipe_rounded,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Mỗi ô 30 phút • Chạm ô trống để chọn',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<CourtSchedule>>(
              future: _scheduleFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  );
                }
                if (snapshot.hasError) {
                  return _error('Không thể tải lịch sân', _refresh);
                }
                final schedules = snapshot.data ?? [];
                if (schedules.isEmpty) {
                  return _error(
                    'Chi nhánh này chưa có sân hoạt động.',
                    _refresh,
                  );
                }
                _scrollToInitialCourt(schedules);
                return SingleChildScrollView(
                  controller: _verticalScrollController,
                  child: Column(
                    children: [
                      BookingTimeline(
                        schedules: schedules,
                        selectedCourtIds: _courtSlots.keys.toSet(),
                        selectedSlotKeys: _selected.keys.toSet(),
                        focusedCourtId: widget.initialCourtId,
                        date: _date,
                        zoom: _zoom,
                        onSlotTap: _submitting ? null : _toggle,
                        onCourtInfo: (court) => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => CourtDetailPage(court: court),
                          ),
                        ),
                        onRetry: _submitting ? null : _refresh,
                      ),
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'Chọn 1 ô để đặt 30 phút, 3 ô liền nhau để đặt 1 giờ 30 phút. Có thể chọn nhiều sân; chạm lại ô để bỏ chọn.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.borderMuted)),
          boxShadow: [
            BoxShadow(
              color: Color(0x0D0F172A),
              blurRadius: 16,
              offset: Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.zoom_out,
                      size: 20,
                      color: AppColors.textSecondary,
                    ),
                    Expanded(
                      child: Slider(
                        value: _zoom,
                        min: .65,
                        max: 1.8,
                        activeColor: AppColors.primary,
                        onChanged: (value) => setState(() => _zoom = value),
                      ),
                    ),
                    const Icon(
                      Icons.zoom_in,
                      size: 20,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),
                if (_selected.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${_courtSlots.length} sân • ${_selected.length} khung giờ',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        Text(
                          _money(_total),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.all(16),
                    ),
                    onPressed:
                        _selected.isEmpty || _submitting || _checkingLogin
                        ? null
                        : _review,
                    child: Text(_submitting ? 'Đang đặt sân...' : 'TIẾP THEO'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _error(String message, VoidCallback retry) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          TextButton(onPressed: retry, child: const Text('Thử lại')),
        ],
      ),
    ),
  );
}
