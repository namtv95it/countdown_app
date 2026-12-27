import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:lunar/lunar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/preset_holidays.dart';
import '../models/anniversary.dart';
import '../services/localization_service.dart';
import 'add_event_screen.dart';

class CalendarScreen extends StatefulWidget {
  final List<Anniversary> anniversaries;
  final Color accentColor;
  final ValueChanged<List<Anniversary>> onEventsAdded;

  const CalendarScreen({
    super.key,
    required this.anniversaries,
    required this.accentColor,
    required this.onEventsAdded,
  });

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  static const String _prefShowPresetHolidays =
      'calendar_show_preset_holidays';

  late DateTime _focusedMonth;
  late DateTime _selectedDate;
  bool _showPresetHolidays = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _focusedMonth = DateTime(now.year, now.month, 1);
    _selectedDate = DateTime(now.year, now.month, now.day);
    _loadShowPresetHolidays();
  }

  Future<void> _loadShowPresetHolidays() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getBool(_prefShowPresetHolidays);
    if (saved != null && mounted) {
      setState(() => _showPresetHolidays = saved);
    }
  }

  Future<void> _toggleShowPresetHolidays() async {
    final next = !_showPresetHolidays;
    setState(() => _showPresetHolidays = next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefShowPresetHolidays, next);
  }

  Lunar _getLunar(DateTime solarDate) {
    return Solar.fromYmd(solarDate.year, solarDate.month, solarDate.day)
        .getLunar();
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  List<PresetHoliday> _getPresetHolidaysForDay(DateTime solarDate) {
    if (!_showPresetHolidays) return const [];
    final lunar = _getLunar(solarDate);
    return PresetHolidays.all.where((h) {
      if (h.isLunar) {
        return lunar.getMonth() == h.month && lunar.getDay() == h.day;
      }
      return solarDate.month == h.month && solarDate.day == h.day;
    }).toList();
  }

  List<Anniversary> _getAnniversariesForDay(DateTime solarDate) {
    final lunar = _getLunar(solarDate);
    return widget.anniversaries.where((event) {
      if (event.isYearly) {
        if (event.isLunar) {
          return lunar.getMonth() == event.date.month &&
              lunar.getDay() == event.date.day;
        }
        return solarDate.month == event.date.month &&
            solarDate.day == event.date.day;
      } else {
        if (event.isLunar) {
          return lunar.getYear() == event.date.year &&
              lunar.getMonth() == event.date.month &&
              lunar.getDay() == event.date.day;
        }
        return _isSameDay(event.date, solarDate);
      }
    }).toList();
  }

  bool _isPresetAlreadyAdded(PresetHoliday h) {
    final localizedTitle = t(h.title);
    return widget.anniversaries.any(
      (a) =>
          (a.title == localizedTitle || a.title == h.title) &&
          a.date.month == h.month &&
          a.date.day == h.day &&
          a.isLunar == h.isLunar,
    );
  }

  String _formatLunarShort(Lunar lunar) {
    final day = lunar.getDay();
    final month = lunar.getMonth().abs();
    if (day == 1) {
      return '1/$month';
    }
    return '$day';
  }

  String _formatLunarFull(Lunar lunar, String lang) {
    final day = lunar.getDay();
    final month = lunar.getMonth().abs();
    final leapSuffix = lunar.getMonth() < 0 ? t('leap_month_suffix') : '';
    if (lang == 'vi') {
      return '$day tháng $month$leapSuffix (${t('lunar_prefix')})';
    }
    return '${t('lunar_prefix')} $month/$day$leapSuffix';
  }

  String _formatDaysDifference(DateTime targetDate, String lang) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final normalizedTarget =
        DateTime(targetDate.year, targetDate.month, targetDate.day);
    final diff = normalizedTarget.difference(today).inDays;

    if (diff == 0) {
      return t('today');
    }
    if (diff > 0) {
      if (lang == 'en' && diff == 1) return 'In 1 day';
      return t('calendar_days_until').replaceAll('{days}', '$diff');
    }
    final passed = -diff;
    if (lang == 'en' && passed == 1) return '1 day ago';
    return t('calendar_days_ago').replaceAll('{days}', '$passed');
  }

  void _changeMonth(int delta) {
    setState(() {
      _focusedMonth =
          DateTime(_focusedMonth.year, _focusedMonth.month + delta, 1);
    });
  }

  void _jumpToToday() {
    final now = DateTime.now();
    setState(() {
      _focusedMonth = DateTime(now.year, now.month, 1);
      _selectedDate = DateTime(now.year, now.month, now.day);
    });
  }

  Future<void> _handleAddDay() async {
    final result = await Navigator.push<dynamic>(
      context,
      PageRouteBuilder(
        pageBuilder: (_, _, _) => AddEventScreen(
          existingEvents: widget.anniversaries,
          initialDate: _selectedDate,
        ),
        transitionsBuilder: (_, anim, _, child) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOut)),
            child: child,
          );
        },
      ),
    );

    if (result != null) {
      final added = <Anniversary>[];
      if (result is Anniversary) {
        added.add(result);
      } else if (result is List<Anniversary>) {
        added.addAll(result);
      }
      if (added.isNotEmpty) {
        widget.onEventsAdded(added);
      }
    }
  }

  void _handleQuickAddPreset(PresetHoliday h) {
    final newEvent = Anniversary(
      id: '${DateTime.now().millisecondsSinceEpoch}_${h.title}',
      title: t(h.title),
      date: DateTime(_selectedDate.year, h.month, h.day),
      emoji: h.emoji,
      colorValue: h.colorValue,
      isYearly: true,
      isLunar: h.isLunar,
      categoryId: h.categoryId,
    );
    widget.onEventsAdded([newEvent]);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: LocalizationService.languageNotifier,
      builder: (context, lang, _) {
        final rawMonthTitle = DateFormat('MMMM, yyyy', lang).format(_focusedMonth);
        final monthTitle = rawMonthTitle.isNotEmpty
            ? rawMonthTitle[0].toUpperCase() + rawMonthTitle.substring(1)
            : rawMonthTitle;

        final rawSelectedTitle =
            DateFormat('EEEE, dd/MM/yyyy', lang).format(_selectedDate);
        final selectedSolarTitle = rawSelectedTitle.isNotEmpty
            ? rawSelectedTitle[0].toUpperCase() + rawSelectedTitle.substring(1)
            : rawSelectedTitle;

        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final selectedLunar = _getLunar(_selectedDate);

        final daysInMonth =
            DateUtils.getDaysInMonth(_focusedMonth.year, _focusedMonth.month);
        final firstWeekdayOffset = _focusedMonth.weekday - 1;
        final totalCells = ((firstWeekdayOffset + daysInMonth + 6) ~/ 7) * 7;

        final weekdays = [
          t('weekday_mon'),
          t('weekday_tue'),
          t('weekday_wed'),
          t('weekday_thu'),
          t('weekday_fri'),
          t('weekday_sat'),
          t('weekday_sun'),
        ];

        final dayEvents = _getAnniversariesForDay(_selectedDate);
        final dayPresets = _getPresetHolidaysForDay(_selectedDate);

        return SafeArea(
          child: Column(
            children: [
              // Top App Bar
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: widget.accentColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.calendar_month_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      t('calendar_title'),
                      style: GoogleFonts.quicksand(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: _toggleShowPresetHolidays,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _showPresetHolidays
                              ? const Color(0xFFEF4444).withValues(alpha: 0.24)
                              : Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: _showPresetHolidays
                                ? const Color(0xFFEF4444).withValues(alpha: 0.6)
                                : Colors.white.withValues(alpha: 0.16),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _showPresetHolidays
                                  ? Icons.visibility_rounded
                                  : Icons.visibility_off_rounded,
                              size: 14,
                              color: _showPresetHolidays
                                  ? const Color(0xFFFCA5A5)
                                  : Colors.white60,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              t('show_holidays_toggle'),
                              style: GoogleFonts.quicksand(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _showPresetHolidays
                                    ? Colors.white
                                    : Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: _jumpToToday,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: widget.accentColor.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: widget.accentColor.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          t('today'),
                          style: GoogleFonts.quicksand(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // ── NỬA TRÊN: Danh sách ngày lễ & sự kiện của ngày đang chọn ──
              Expanded(
                child: _buildEventListSection(
                  selectedSolarTitle: selectedSolarTitle,
                  selectedLunar: selectedLunar,
                  lang: lang,
                  dayEvents: dayEvents,
                  dayPresets: dayPresets,
                ),
              ),

              const SizedBox(height: 10),

              // ── NỬA DƯỚI: Lịch Âm Dương ──
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: _buildCalendarSection(
                  monthTitle: monthTitle,
                  weekdays: weekdays,
                  totalCells: totalCells,
                  firstWeekdayOffset: firstWeekdayOffset,
                  daysInMonth: daysInMonth,
                  today: today,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCalendarSection({
    required String monthTitle,
    required List<String> weekdays,
    required int totalCells,
    required int firstWeekdayOffset,
    required int daysInMonth,
    required DateTime today,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0xFF12122A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Month Navigation
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => _changeMonth(-1),
                icon: const Icon(
                  Icons.chevron_left_rounded,
                  color: Colors.white,
                ),
              ),
              Text(
                monthTitle,
                style: GoogleFonts.quicksand(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => _changeMonth(1),
                icon: const Icon(
                  Icons.chevron_right_rounded,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),

          // Weekday Headers
          Row(
            children: List.generate(7, (idx) {
              final isSaturday = idx == 5;
              final isSunday = idx == 6;
              return Expanded(
                child: Center(
                  child: Text(
                    weekdays[idx],
                    style: GoogleFonts.quicksand(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isSunday
                          ? Colors.redAccent.withValues(alpha: 0.85)
                          : isSaturday
                              ? Colors.greenAccent.withValues(alpha: 0.85)
                              : Colors.white54,
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 6),

          // Calendar Grid
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: totalCells,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              childAspectRatio: 1.05,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
            ),
            itemBuilder: (context, index) {
              final dayNum = index - firstWeekdayOffset + 1;
              if (dayNum < 1 || dayNum > daysInMonth) {
                return const SizedBox.shrink();
              }

              final date = DateTime(
                _focusedMonth.year,
                _focusedMonth.month,
                dayNum,
              );
              final lunar = _getLunar(date);
              final isToday = _isSameDay(date, today);
              final isSelected = _isSameDay(date, _selectedDate);
              final isSaturday = date.weekday == DateTime.saturday;
              final isSunday = date.weekday == DateTime.sunday;

              final hasHoliday = _getPresetHolidaysForDay(date).isNotEmpty;
              final hasUserEvent = _getAnniversariesForDay(date).isNotEmpty;
              final isSpecialLunar = lunar.getDay() == 1 || lunar.getDay() == 15;

              return GestureDetector(
                onTap: () {
                  setState(() => _selectedDate = date);
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: isSelected
                        ? widget.accentColor.withValues(alpha: 0.28)
                        : isToday
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isSelected
                          ? widget.accentColor
                          : isToday
                              ? Colors.white38
                              : Colors.transparent,
                      width: isSelected ? 1.5 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$dayNum',
                        style: GoogleFonts.quicksand(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          height: 1.1,
                          color: isSunday
                              ? Colors.redAccent
                              : isSaturday
                                  ? Colors.greenAccent
                                  : Colors.white,
                        ),
                      ),
                      Text(
                        _formatLunarShort(lunar),
                        style: GoogleFonts.quicksand(
                          fontSize: 9.5,
                          height: 1.1,
                          fontWeight: isSpecialLunar
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isSpecialLunar
                              ? Colors.amberAccent
                              : Colors.white54,
                        ),
                      ),
                      if (hasHoliday || hasUserEvent) ...[
                        const SizedBox(height: 2),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (hasHoliday)
                              Container(
                                width: 4,
                                height: 4,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 1,
                                ),
                                decoration: const BoxDecoration(
                                  color: Color(0xFFEF4444),
                                  shape: BoxShape.circle,
                                ),
                              ),
                            if (hasUserEvent)
                              Container(
                                width: 4,
                                height: 4,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: widget.accentColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildEventListSection({
    required String selectedSolarTitle,
    required Lunar selectedLunar,
    required String lang,
    required List<Anniversary> dayEvents,
    required List<PresetHoliday> dayPresets,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF12122A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        children: [
          // Header ngày đang chọn + Nút Thêm ngày
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            decoration: BoxDecoration(
              color: widget.accentColor.withValues(alpha: 0.1),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
              border: Border(
                bottom: BorderSide(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    selectedSolarTitle,
                                    style: GoogleFonts.quicksand(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.nightlight_round,
                                        size: 12,
                                        color: Colors.amberAccent
                                            .withValues(alpha: 0.9),
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        _formatLunarFull(selectedLunar, lang),
                                        style: GoogleFonts.quicksand(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.amberAccent
                                              .withValues(alpha: 0.95),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  Builder(
                                    builder: (context) {
                                      final now = DateTime.now();
                                      final today = DateTime(
                                        now.year,
                                        now.month,
                                        now.day,
                                      );
                                      final diff = _selectedDate
                                          .difference(today)
                                          .inDays;
                                      final isFuture = diff > 0;
                                      final isToday = diff == 0;
                                      final badgeColor = isToday
                                          ? const Color(0xFF10B981)
                                          : isFuture
                                              ? widget.accentColor
                                              : Colors.white54;
                                      return Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: badgeColor.withValues(
                                            alpha: isFuture || isToday
                                                ? 0.2
                                                : 0.08,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          border: Border.all(
                                            color: badgeColor.withValues(
                                              alpha: 0.45,
                                            ),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              isToday
                                                  ? Icons.today_rounded
                                                  : isFuture
                                                      ? Icons
                                                          .hourglass_bottom_rounded
                                                      : Icons.history_rounded,
                                              size: 12,
                                              color: isToday
                                                  ? const Color(0xFF34D399)
                                                  : isFuture
                                                      ? Colors.white
                                                      : Colors.white70,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              _formatDaysDifference(
                                                _selectedDate,
                                                lang,
                                              ),
                                              style: GoogleFonts.quicksand(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: isToday
                                                    ? const Color(0xFF34D399)
                                                    : isFuture
                                                        ? Colors.white
                                                        : Colors.white70,
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                            ElevatedButton.icon(
                              onPressed: _handleAddDay,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: widget.accentColor,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: Text(
                                t('add_day'),
                                style: GoogleFonts.quicksand(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Danh sách cuộn
                      Expanded(
                        child: (dayEvents.isEmpty && dayPresets.isEmpty)
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.event_available_rounded,
                                        size: 36,
                                        color: Colors.white
                                            .withValues(alpha: 0.25),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        t('no_holidays_on_day'),
                                        textAlign: TextAlign.center,
                                        style: GoogleFonts.quicksand(
                                          fontSize: 13,
                                          color: Colors.white60,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : ListView(
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  12,
                                  14,
                                  24,
                                ),
                                children: [
                                  if (dayEvents.isNotEmpty) ...[
                                    Text(
                                      t('my_events'),
                                      style: GoogleFonts.quicksand(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white54,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    ...dayEvents.map(
                                      (event) => Container(
                                        margin:
                                            const EdgeInsets.only(bottom: 8),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: event.color
                                              .withValues(alpha: 0.14),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          border: Border.all(
                                            color: event.color
                                                .withValues(alpha: 0.35),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Text(
                                              event.emoji,
                                              style:
                                                  const TextStyle(fontSize: 22),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    event.title,
                                                    style:
                                                        GoogleFonts.quicksand(
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                  if (event.note.isNotEmpty)
                                                    Text(
                                                      event.note,
                                                      maxLines: 2,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style:
                                                          GoogleFonts.quicksand(
                                                        fontSize: 12,
                                                        color: Colors.white60,
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: Colors.white
                                                    .withValues(alpha: 0.1),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                event.isLunar
                                                    ? t('lunar_prefix')
                                                    : t('solar_prefix'),
                                                style: GoogleFonts.quicksand(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  color: Colors.white70,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    if (dayPresets.isNotEmpty)
                                      const SizedBox(height: 8),
                                  ],
                                  if (dayPresets.isNotEmpty) ...[
                                    Text(
                                      t('preset_holidays_label'),
                                      style: GoogleFonts.quicksand(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white54,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    ...dayPresets.map((h) {
                                      final added = _isPresetAlreadyAdded(h);
                                      final hColor = Color(h.colorValue);
                                      final badgeLabel = h.badge == 'vn'
                                          ? t('badge_vn')
                                          : t('badge_intl');
                                      return Container(
                                        margin:
                                            const EdgeInsets.only(bottom: 8),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white
                                              .withValues(alpha: 0.05),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          border: Border.all(
                                            color:
                                                hColor.withValues(alpha: 0.35),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Text(
                                              h.emoji,
                                              style:
                                                  const TextStyle(fontSize: 22),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    t(h.title),
                                                    style:
                                                        GoogleFonts.quicksand(
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    '$badgeLabel • ${h.isLunar ? t('lunar_prefix') : t('solar_prefix')}',
                                                    style:
                                                        GoogleFonts.quicksand(
                                                      fontSize: 11,
                                                      color: Colors.white60,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            if (added)
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 4,
                                                ),
                                                decoration: BoxDecoration(
                                                  color:
                                                      const Color(0xFF10B981)
                                                          .withValues(
                                                              alpha: 0.2),
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  t('added_badge'),
                                                  style: GoogleFonts.quicksand(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    color:
                                                        const Color(0xFF10B981),
                                                  ),
                                                ),
                                              )
                                            else
                                              InkWell(
                                                onTap: () =>
                                                    _handleQuickAddPreset(h),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                child: Container(
                                                  padding:
                                                      const EdgeInsets.all(6),
                                                  decoration: BoxDecoration(
                                                    color: widget.accentColor
                                                        .withValues(
                                                            alpha: 0.22),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            10),
                                                  ),
                                                  child: Icon(
                                                    Icons.add_rounded,
                                                    size: 18,
                                                    color: widget.accentColor,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      );
                                    }),
                                  ],
                                ],
                              ),
            ),
        ],
      ),
    );
  }
}
