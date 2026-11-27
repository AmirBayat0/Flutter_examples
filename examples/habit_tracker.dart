// =============================================================================
//  HABITUAL — a premium, iOS-inspired habit tracker (single-file Flutter app)
//
//  pubspec.yaml needs only:
//    dependencies:
//      flutter: { sdk: flutter }
//      shared_preferences: ^2.3.0
//
//  Requires Flutter 3.27+ (uses Color.withValues).
// =============================================================================

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart'
    show
        CupertinoAlertDialog,
        CupertinoDialogAction,
        CupertinoPageTransitionsBuilder,
        CupertinoSlidingSegmentedControl,
        CupertinoSwitch,
        CupertinoTextField,
        showCupertinoDialog;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

// =============================================================================
// 1. CONSTANTS, PALETTE & STATIC DATA
// =============================================================================

const Color kPrimary = Color(0xFF7C5CFC);
const Color kSecondary = Color(0xFF9D86FF);
const Color kMint = Color(0xFF3DDBA7);
const Color kSuccess = Color(0xFF34C759);
const String kAppName = 'Habitual';
const String kAppVersion = '1.0.0';

const List<Color> kHabitColors = [
  Color(0xFF7C5CFC), // purple
  Color(0xFF2FBF94), // mint
  Color(0xFFFF6B9D), // pink
  Color(0xFFFF9F43), // orange
  Color(0xFF4DA3FF), // blue
  Color(0xFFFF6B6B), // red
  Color(0xFFF0B429), // yellow
  Color(0xFF9B6BFF), // violet
];

const List<IconData> kIcons = [
  Icons.water_drop_rounded,
  Icons.menu_book_rounded,
  Icons.fitness_center_rounded,
  Icons.self_improvement_rounded,
  Icons.lightbulb_rounded,
  Icons.bedtime_rounded,
  Icons.eco_rounded,
  Icons.medication_rounded,
  Icons.directions_run_rounded,
  Icons.directions_walk_rounded,
  Icons.accessibility_new_rounded,
  Icons.event_note_rounded,
  Icons.mail_rounded,
  Icons.timer_rounded,
  Icons.phone_android_rounded,
  Icons.spa_rounded,
  Icons.favorite_rounded,
  Icons.air_rounded,
  Icons.translate_rounded,
  Icons.school_rounded,
  Icons.music_note_rounded,
  Icons.brush_rounded,
  Icons.code_rounded,
  Icons.savings_rounded,
  Icons.local_cafe_rounded,
  Icons.wb_sunny_rounded,
  Icons.psychology_rounded,
  Icons.edit_note_rounded,
  Icons.play_circle_rounded,
  Icons.emoji_events_rounded,
  Icons.restaurant_rounded,
  Icons.pets_rounded,
];

const List<String> kMonths = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
const List<String> kWeekdaysLong = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const List<String> kWeekdaysShort = [
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];
const List<String> kDayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

/// Theme-aware colours.
class Pal {
  Pal(this.dark);
  final bool dark;

  static Pal of(BuildContext c) =>
      Pal(Theme.of(c).brightness == Brightness.dark);

  Color get bg => dark ? const Color(0xFF0E0E13) : const Color(0xFFF6F4FB);
  Color get card => dark ? const Color(0xFF1A1A22) : Colors.white;
  Color get text => dark ? const Color(0xFFF4F3F8) : const Color(0xFF1C1B22);
  Color get sub => dark ? const Color(0xFF9A98A6) : const Color(0xFF7B7889);
  Color get line => dark ? const Color(0x14FFFFFF) : const Color(0x0F000000);
  Color get track => dark ? const Color(0xFF272731) : const Color(0xFFECE9F5);
  List<BoxShadow> get shadow => dark
      ? const []
      : const [
          BoxShadow(
            color: Color(0x112B1F5C),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ];
}

TextStyle ts(double size, FontWeight w, Color c, {double? ls, double? h}) =>
    TextStyle(
      fontSize: size,
      fontWeight: w,
      color: c,
      letterSpacing: ls,
      height: h,
    );

Duration ms(BuildContext c, int v) => MediaQuery.disableAnimationsOf(c)
    ? Duration.zero
    : Duration(milliseconds: v);

// =============================================================================
// 2. DATE HELPERS
// =============================================================================

String two(int n) => n.toString().padLeft(2, '0');
String keyOf(DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}';
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);
DateTime? parseKey(String k) {
  try {
    final p = k.split('-');
    return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
  } catch (_) {
    return null;
  }
}

String scheduleLabel(Set<int> days) {
  if (days.isEmpty || days.length == 7) return 'Every day';
  if (days.length == 5 && [1, 2, 3, 4, 5].every(days.contains))
    return 'Weekdays';
  if (days.length == 2 && days.contains(6) && days.contains(7))
    return 'Weekends';
  final sorted = days.toList()..sort();
  return sorted.map((d) => kWeekdaysShort[d - 1]).join(', ');
}

// =============================================================================
// 3. MODELS
// =============================================================================

class Habit {
  Habit({
    required this.id,
    required this.name,
    this.description = '',
    required this.iconIndex,
    required this.colorIndex,
    Set<int>? weekdays,
    DateTime? createdAt,
    Set<String>? completions,
  }) : weekdays = weekdays ?? <int>{},
       createdAt = dateOnly(createdAt ?? DateTime.now()),
       completions = completions ?? <String>{};

  final String id;
  String name;
  String description;
  int iconIndex;
  int colorIndex;

  /// Empty set means "every day". Otherwise values are DateTime.weekday (1-7).
  Set<int> weekdays;
  final DateTime createdAt;

  /// Unique, set-based completion records ("yyyy-MM-dd").
  final Set<String> completions;

  IconData get icon => kIcons[iconIndex.clamp(0, kIcons.length - 1).toInt()];
  Color get color =>
      kHabitColors[colorIndex.clamp(0, kHabitColors.length - 1).toInt()];

  bool scheduledOn(DateTime d) =>
      weekdays.isEmpty || weekdays.contains(d.weekday);
  bool existsOn(DateTime d) => !dateOnly(d).isBefore(createdAt);
  bool doneOn(DateTime d) => completions.contains(keyOf(d));

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'icon': iconIndex,
    'color': colorIndex,
    'days': (weekdays.toList()..sort()),
    'created': keyOf(createdAt),
    'done': (completions.toList()..sort()),
  };

  factory Habit.fromJson(Map<String, dynamic> j) => Habit(
    id: j['id'] as String,
    name: j['name'] as String,
    description: (j['description'] as String?) ?? '',
    iconIndex: ((j['icon'] as num?)?.toInt() ?? 0),
    colorIndex: ((j['color'] as num?)?.toInt() ?? 0),
    weekdays: ((j['days'] as List?) ?? const [])
        .map((e) => (e as num).toInt())
        .toSet(),
    createdAt: parseKey((j['created'] as String?) ?? ''),
    completions: ((j['done'] as List?) ?? const [])
        .map((e) => e.toString())
        .toSet(),
  );
}

class DayStat {
  const DayStat(this.date, this.scheduled, this.done);
  final DateTime date;
  final int scheduled;
  final int done;
  double? get ratio => scheduled == 0 ? null : done / scheduled;
}

class Consistent {
  const Consistent(this.habit, this.rate);
  final Habit habit;
  final double rate;
}

class HabitTemplate {
  const HabitTemplate(
    this.category,
    this.name,
    this.description,
    this.icon,
    this.colorIndex, {
    this.days = const <int>{},
  });
  final String category;
  final String name;
  final String description;
  final IconData icon;
  final int colorIndex;
  final Set<int> days;
}

const List<String> kCategories = [
  'Health',
  'Fitness',
  'Productivity',
  'Mindfulness',
  'Learning',
];
const Map<String, IconData> kCategoryIcons = {
  'Health': Icons.favorite_rounded,
  'Fitness': Icons.fitness_center_rounded,
  'Productivity': Icons.bolt_rounded,
  'Mindfulness': Icons.spa_rounded,
  'Learning': Icons.school_rounded,
};

const List<HabitTemplate> kTemplates = [
  HabitTemplate(
    'Health',
    'Drink 2L Water',
    'Stay hydrated through the day.',
    Icons.water_drop_rounded,
    4,
  ),
  HabitTemplate(
    'Health',
    'Sleep 8 Hours',
    'Protect your rest every night.',
    Icons.bedtime_rounded,
    7,
  ),
  HabitTemplate(
    'Health',
    'Eat a Fruit',
    'One fresh fruit a day.',
    Icons.eco_rounded,
    1,
  ),
  HabitTemplate(
    'Health',
    'Take Vitamins',
    'A small daily health boost.',
    Icons.medication_rounded,
    3,
  ),
  HabitTemplate(
    'Fitness',
    'Morning Workout',
    'Move your body before the day begins.',
    Icons.fitness_center_rounded,
    5,
  ),
  HabitTemplate(
    'Fitness',
    '10,000 Steps',
    'Walk your way to better health.',
    Icons.directions_walk_rounded,
    1,
  ),
  HabitTemplate(
    'Fitness',
    'Stretch 10 Minutes',
    'Loosen up and stay flexible.',
    Icons.accessibility_new_rounded,
    2,
  ),
  HabitTemplate(
    'Fitness',
    'Go for a Run',
    'Three runs a week keeps you strong.',
    Icons.directions_run_rounded,
    3,
    days: {1, 3, 5},
  ),
  HabitTemplate(
    'Productivity',
    'Plan Your Day',
    'Pick your top three priorities.',
    Icons.event_note_rounded,
    0,
  ),
  HabitTemplate(
    'Productivity',
    'Inbox Zero',
    'Clear your email on workdays.',
    Icons.mail_rounded,
    4,
    days: {1, 2, 3, 4, 5},
  ),
  HabitTemplate(
    'Productivity',
    'Deep Work 2h',
    'Two focused hours, no distractions.',
    Icons.timer_rounded,
    7,
    days: {1, 2, 3, 4, 5},
  ),
  HabitTemplate(
    'Productivity',
    'No Phone First Hour',
    'Start your morning on your terms.',
    Icons.phone_android_rounded,
    5,
  ),
  HabitTemplate(
    'Mindfulness',
    'Meditate',
    'Ten quiet minutes to reset.',
    Icons.self_improvement_rounded,
    0,
  ),
  HabitTemplate(
    'Mindfulness',
    'Gratitude Journal',
    'Write down three good things.',
    Icons.edit_note_rounded,
    6,
  ),
  HabitTemplate(
    'Mindfulness',
    'Breathing Exercise',
    'Slow breaths, calm mind.',
    Icons.air_rounded,
    4,
  ),
  HabitTemplate(
    'Mindfulness',
    'Digital Detox',
    'One screen-free day a week.',
    Icons.spa_rounded,
    1,
    days: {7},
  ),
  HabitTemplate(
    'Learning',
    'Read 20 Minutes',
    'A little reading goes a long way.',
    Icons.menu_book_rounded,
    3,
  ),
  HabitTemplate(
    'Learning',
    'Learn Something New',
    'Feed your curiosity every day.',
    Icons.lightbulb_rounded,
    6,
  ),
  HabitTemplate(
    'Learning',
    'Practice a Language',
    'Fifteen minutes of vocabulary.',
    Icons.translate_rounded,
    2,
  ),
  HabitTemplate(
    'Learning',
    'Watch a Lecture',
    'Learn from the best, weekly.',
    Icons.play_circle_rounded,
    7,
    days: {2, 4},
  ),
];

// =============================================================================
// 4. STATE (ChangeNotifier) — persistence, logic, statistics
// =============================================================================

enum Hap { light, medium, heavy, select }

class AppState extends ChangeNotifier with WidgetsBindingObserver {
  AppState() {
    WidgetsBinding.instance.addObserver(this);
    _clock = Timer.periodic(const Duration(seconds: 30), (_) => _checkDay());
  }

  List<Habit> habits = [];
  String userName = 'Amir';
  ThemeMode themeMode = ThemeMode.system;
  bool haptics = true;

  SharedPreferences? _prefs;
  Timer? _clock;
  String _dayKey = keyOf(DateTime.now());
  int _idCounter = 0;

  DateTime get today => dateOnly(DateTime.now());

  // ---- lifecycle -----------------------------------------------------------

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkDay();
  }

  void _checkDay() {
    final k = keyOf(DateTime.now());
    if (k != _dayKey) {
      _dayKey = k;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // ---- persistence ---------------------------------------------------------

  Future<void> load() async {
    try {
      final p = _prefs = await SharedPreferences.getInstance();
      userName = p.getString('userName') ?? userName;
      final tm = (p.getInt('themeMode') ?? 0).clamp(0, 2).toInt();
      themeMode = ThemeMode.values[tm];
      haptics = p.getBool('haptics') ?? true;
      final raw = p.getString('habits');
      if (raw != null) {
        final list = jsonDecode(raw) as List;
        habits = [
          for (final e in list)
            if (e is Map<String, dynamic>) Habit.fromJson(e),
        ];
      } else if (!(p.getBool('seeded') ?? false)) {
        habits = _seedHabits();
        await p.setBool('seeded', true);
        _saveHabits();
      }
    } catch (e) {
      debugPrint('Load failed: $e');
    }
  }

  List<Habit> _seedHabits() => [
    Habit(
      id: newId(),
      name: 'Drink 2L Water',
      description: 'Stay hydrated through the day',
      iconIndex: 0,
      colorIndex: 4,
    ),
    Habit(
      id: newId(),
      name: 'Read 20 Minutes',
      description: 'A little reading goes a long way',
      iconIndex: 1,
      colorIndex: 3,
    ),
    Habit(
      id: newId(),
      name: 'Morning Workout',
      description: 'Get your body moving',
      iconIndex: 2,
      colorIndex: 5,
    ),
    Habit(
      id: newId(),
      name: 'Meditate',
      description: 'Ten quiet minutes',
      iconIndex: 3,
      colorIndex: 0,
    ),
    Habit(
      id: newId(),
      name: 'Learn Something New',
      description: 'Feed your curiosity',
      iconIndex: 4,
      colorIndex: 6,
    ),
  ];

  Future<void> _saveHabits() async {
    try {
      await _prefs?.setString(
        'habits',
        jsonEncode(habits.map((h) => h.toJson()).toList()),
      );
    } catch (e) {
      debugPrint('Save failed: $e');
    }
  }

  String newId() =>
      '${DateTime.now().microsecondsSinceEpoch}-${_idCounter++}-${math.Random().nextInt(99999)}';

  void haptic(Hap k) {
    if (!haptics) return;
    switch (k) {
      case Hap.light:
        HapticFeedback.lightImpact();
      case Hap.medium:
        HapticFeedback.mediumImpact();
      case Hap.heavy:
        HapticFeedback.heavyImpact();
      case Hap.select:
        HapticFeedback.selectionClick();
    }
  }

  // ---- settings ------------------------------------------------------------

  void setUserName(String n) {
    final v = n.trim();
    if (v.isEmpty) return;
    userName = v;
    _prefs?.setString('userName', v);
    notifyListeners();
  }

  void setThemeMode(ThemeMode m) {
    themeMode = m;
    _prefs?.setInt('themeMode', m.index);
    notifyListeners();
  }

  void setHaptics(bool v) {
    haptics = v;
    _prefs?.setBool('haptics', v);
    notifyListeners();
  }

  // ---- habit mutations -----------------------------------------------------

  bool hasHabitNamed(String name, {String? excludeId}) {
    final n = name.trim().toLowerCase();
    return habits.any(
      (h) => h.id != excludeId && h.name.trim().toLowerCase() == n,
    );
  }

  void addHabit(Habit h) {
    habits.add(h);
    _saveHabits();
    notifyListeners();
  }

  void addFromTemplate(HabitTemplate t) {
    if (hasHabitNamed(t.name)) return;
    addHabit(
      Habit(
        id: newId(),
        name: t.name,
        description: t.description,
        iconIndex: math.max(0, kIcons.indexOf(t.icon)),
        colorIndex: t.colorIndex,
        weekdays: {...t.days},
      ),
    );
  }

  void updateHabit(
    Habit h, {
    required String name,
    required String description,
    required int iconIndex,
    required int colorIndex,
    required Set<int> weekdays,
  }) {
    h.name = name;
    h.description = description;
    h.iconIndex = iconIndex;
    h.colorIndex = colorIndex;
    h.weekdays = weekdays;
    _saveHabits();
    notifyListeners();
  }

  void deleteHabit(String id) {
    habits.removeWhere((h) => h.id == id);
    _saveHabits();
    notifyListeners();
  }

  void resetProgress() {
    for (final h in habits) {
      h.completions.clear();
    }
    _saveHabits();
    notifyListeners();
  }

  /// Toggles today's completion. Returns the new state.
  bool toggleToday(Habit h) {
    final k = keyOf(today);
    final nowDone = !h.completions.contains(k);
    if (nowDone) {
      h.completions.add(k);
    } else {
      h.completions.remove(k);
    }
    _saveHabits();
    notifyListeners();
    final list = todayHabits;
    if (nowDone && list.isNotEmpty && list.every((x) => x.doneOn(today))) {
      haptic(Hap.heavy);
    } else {
      haptic(nowDone ? Hap.medium : Hap.light);
    }
    return nowDone;
  }

  // ---- queries & statistics --------------------------------------------------

  List<Habit> get todayHabits =>
      habits.where((h) => h.scheduledOn(today)).toList();

  int get todayDone => todayHabits.where((h) => h.doneOn(today)).length;

  int currentStreak(Habit h) {
    var d = today;
    if (h.scheduledOn(d) && !h.doneOn(d)) d = addDays(d, -1);
    var n = 0;
    var guard = 0;
    while (guard++ < 4000) {
      if (d.isBefore(h.createdAt)) break;
      if (h.scheduledOn(d)) {
        if (h.doneOn(d)) {
          n++;
        } else {
          break;
        }
      }
      d = addDays(d, -1);
    }
    return n;
  }

  int bestStreak(Habit h) {
    var best = 0, run = 0;
    var d = h.createdAt;
    final end = today;
    while (!d.isAfter(end)) {
      if (h.scheduledOn(d)) {
        if (h.doneOn(d)) {
          run++;
          best = math.max(best, run);
        } else {
          run = 0;
        }
      }
      d = addDays(d, 1);
    }
    return best;
  }

  int get bestCurrentStreak =>
      habits.fold(0, (m, h) => math.max(m, currentStreak(h)));

  int get bestEverStreak =>
      habits.fold(0, (m, h) => math.max(m, bestStreak(h)));

  int get totalCompleted => habits.fold(0, (s, h) => s + h.completions.length);

  DayStat statFor(DateTime d) {
    var sch = 0, done = 0;
    for (final h in habits) {
      if (h.existsOn(d) && h.scheduledOn(d)) {
        sch++;
        if (h.doneOn(d)) done++;
      }
    }
    return DayStat(dateOnly(d), sch, done);
  }

  List<DayStat> lastDays(int n) => [
    for (var i = n - 1; i >= 0; i--) statFor(addDays(today, -i)),
  ];

  double get weeklyRate {
    final days = lastDays(7);
    final sch = days.fold(0, (s, d) => s + d.scheduled);
    final done = days.fold(0, (s, d) => s + d.done);
    return sch == 0 ? 0 : done / sch;
  }

  Consistent? get mostConsistent {
    Consistent? best;
    var bestDone = 0;
    for (final h in habits) {
      var sch = 0, done = 0;
      for (var i = 0; i < 30; i++) {
        final d = addDays(today, -i);
        if (h.existsOn(d) && h.scheduledOn(d)) {
          sch++;
          if (h.doneOn(d)) done++;
        }
      }
      if (sch == 0 || done == 0) continue;
      final r = done / sch;
      if (best == null ||
          r > best.rate ||
          (r == best.rate && done > bestDone)) {
        best = Consistent(h, r);
        bestDone = done;
      }
    }
    return best;
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
    : super(notifier: state);

  /// Rebuilds the caller when state changes.
  static AppState of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// For event handlers — no rebuild dependency.
  static AppState read(BuildContext c) =>
      c.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

// =============================================================================
// 5. APP ROOT & THEME
// =============================================================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final state = AppState();
  await state.load();
  runApp(HabitualApp(state: state));
}

ThemeData buildTheme(Brightness b) {
  final pal = Pal(b == Brightness.dark);
  final scheme = ColorScheme.fromSeed(seedColor: kPrimary, brightness: b)
      .copyWith(
        primary: kPrimary,
        secondary: kSecondary,
        tertiary: kMint,
        surface: pal.card,
      );
  return ThemeData(
    useMaterial3: true,
    brightness: b,
    colorScheme: scheme,
    scaffoldBackgroundColor: pal.bg,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    splashColor: Colors.transparent,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
      },
    ),
  );
}

class HabitualApp extends StatelessWidget {
  const HabitualApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: Builder(
        builder: (context) {
          final s = AppScope.of(context);
          return MaterialApp(
            title: kAppName,
            debugShowCheckedModeBanner: false,
            themeMode: s.themeMode,
            theme: buildTheme(Brightness.light),
            darkTheme: buildTheme(Brightness.dark),
            themeAnimationDuration: const Duration(milliseconds: 350),
            themeAnimationCurve: Curves.easeInOut,
            home: const RootShell(),
          );
        },
      ),
    );
  }
}

// =============================================================================
// 6. SHARED UI WIDGETS
// =============================================================================

/// Tap with a soft press-scale animation.
class PressScale extends StatefulWidget {
  const PressScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = 0.96,
  });
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: ms(context, 130),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Fade + slide-in entrance with optional stagger delay.
class Appear extends StatefulWidget {
  const Appear({super.key, required this.child, this.delayMs = 0});
  final Widget child;
  final int delayMs;

  @override
  State<Appear> createState() => _AppearState();
}

class _AppearState extends State<Appear> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _c,
    curve: Curves.easeOutCubic,
  );
  Timer? _t;

  @override
  void initState() {
    super.initState();
    if (widget.delayMs == 0) {
      _c.forward();
    } else {
      _t = Timer(Duration(milliseconds: widget.delayMs), () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return FadeTransition(
      opacity: _curve,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.06),
          end: Offset.zero,
        ).animate(_curve),
        child: widget.child,
      ),
    );
  }
}

class AnimatedCount extends StatelessWidget {
  const AnimatedCount({
    super.key,
    required this.value,
    this.style,
    this.suffix = '',
  });
  final int value;
  final TextStyle? style;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: ms(context, 700),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => Text('${v.round()}$suffix', style: style),
    );
  }
}

class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = 26,
  });
  final Widget child;
  final EdgeInsets padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: pal.card,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: pal.shadow,
        border: pal.dark ? Border.all(color: pal.line) : null,
      ),
      child: child,
    );
  }
}

class PageScroll extends StatelessWidget {
  const PageScroll({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(20, pad.top + 14, 20, pad.bottom + 120),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

class PageTitle extends StatelessWidget {
  const PageTitle(this.title, this.subtitle, {super.key});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: ts(34, FontWeight.w800, pal.text, ls: -0.8)),
          const SizedBox(height: 4),
          Text(subtitle, style: ts(15, FontWeight.w500, pal.sub)),
        ],
      ),
    );
  }
}

class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, this.size = 46, this.onTap});
  final String name;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    final w = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          colors: [kSecondary, kPrimary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: kPrimary.withValues(alpha: 0.35),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Text(
        initial,
        style: ts(size * 0.42, FontWeight.w700, Colors.white),
      ),
    );
    return onTap == null ? w : PressScale(onTap: onTap, child: w);
  }
}

class EmptyState extends StatefulWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  State<EmptyState> createState() => _EmptyStateState();
}

class _EmptyStateState extends State<EmptyState>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat(reverse: true);
  late final Animation<double> _a = CurvedAnimation(
    parent: _c,
    curve: Curves.easeInOut,
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 12),
      child: Column(
        children: [
          AnimatedBuilder(
            animation: _a,
            builder: (_, _) {
              final t = reduce ? 0.5 : _a.value;
              return SizedBox(
                width: 150,
                height: 150,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 110 + 28 * t,
                      height: 110 + 28 * t,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: kPrimary.withValues(
                          alpha: 0.07 + 0.05 * (1 - t),
                        ),
                      ),
                    ),
                    Container(
                      width: 92,
                      height: 92,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [kSecondary, kPrimary],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: kPrimary.withValues(alpha: 0.3),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      transform: Matrix4.translationValues(0, -8 * t + 4, 0),
                      child: Icon(widget.icon, color: Colors.white, size: 42),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          Text(
            widget.title,
            textAlign: TextAlign.center,
            style: ts(22, FontWeight.w700, pal.text, ls: -0.3),
          ),
          const SizedBox(height: 8),
          Text(
            widget.message,
            textAlign: TextAlign.center,
            style: ts(15, FontWeight.w400, pal.sub, h: 1.4),
          ),
          if (widget.actionLabel != null) ...[
            const SizedBox(height: 22),
            GradientButton(label: widget.actionLabel!, onTap: widget.onAction),
          ],
        ],
      ),
    );
  }
}

class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.label,
    this.onTap,
    this.icon,
    this.expand = false,
  });
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return PressScale(
      onTap: onTap,
      child: AnimatedOpacity(
        opacity: enabled ? 1 : 0.4,
        duration: ms(context, 200),
        child: Container(
          width: expand ? double.infinity : null,
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              colors: [kSecondary, kPrimary],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: enabled
                ? [
                    BoxShadow(
                      color: kPrimary.withValues(alpha: 0.35),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, color: Colors.white, size: 22),
                const SizedBox(width: 8),
              ],
              Text(label, style: ts(16, FontWeight.w700, Colors.white)),
            ],
          ),
        ),
      ),
    );
  }
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
}) async {
  final r = await showCupertinoDialog<bool>(
    context: context,
    builder: (ctx) => CupertinoAlertDialog(
      title: Text(title),
      content: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(message),
      ),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        CupertinoDialogAction(
          isDestructiveAction: true,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return r ?? false;
}

// =============================================================================
// 7. ROOT SHELL & CUSTOM FLOATING NAVIGATION
// =============================================================================

class RootShell extends StatefulWidget {
  const RootShell({super.key});
  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _tab = 0;

  void _go(int i) {
    if (i == _tab) return;
    AppScope.read(context).haptic(Hap.select);
    setState(() => _tab = i);
  }

  Widget _page() {
    switch (_tab) {
      case 1:
        return const ExplorePage();
      case 2:
        return const InsightsPage();
      case 3:
        return const ProfilePage();
      default:
        return HomePage(onProfile: () => _go(3));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final safe = MediaQuery.paddingOf(context).bottom;
    final navBottom = safe > 0 ? safe - 8 : 14.0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarBrightness: pal.dark ? Brightness.dark : Brightness.light,
        statusBarIconBrightness: pal.dark ? Brightness.light : Brightness.dark,
      ),
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            Positioned.fill(
              child: AnimatedSwitcher(
                duration: ms(context, 320),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.025),
                      end: Offset.zero,
                    ).animate(anim),
                    child: child,
                  ),
                ),
                layoutBuilder: (current, previous) => Stack(
                  fit: StackFit.expand,
                  children: [...previous, ?current],
                ),
                child: KeyedSubtree(key: ValueKey(_tab), child: _page()),
              ),
            ),
            // Floating "Add habit" pill — Home only.
            Positioned(
              right: 20,
              bottom: navBottom + 68 + 14,
              child: IgnorePointer(
                ignoring: _tab != 0,
                child: AnimatedScale(
                  scale: _tab == 0 ? 1 : 0,
                  duration: ms(context, 300),
                  curve: Curves.easeOutBack,
                  child: AnimatedOpacity(
                    opacity: _tab == 0 ? 1 : 0,
                    duration: ms(context, 200),
                    child: GradientButton(
                      label: 'Add habit',
                      icon: Icons.add_rounded,
                      onTap: () {
                        AppScope.read(context).haptic(Hap.light);
                        showHabitSheet(context);
                      },
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: navBottom,
              child: FloatingNav(index: _tab, onChanged: _go),
            ),
          ],
        ),
      ),
    );
  }
}

class FloatingNav extends StatelessWidget {
  const FloatingNav({super.key, required this.index, required this.onChanged});
  final int index;
  final ValueChanged<int> onChanged;

  static const _items = [
    (Icons.home_rounded, Icons.home_outlined, 'Home'),
    (Icons.explore_rounded, Icons.explore_outlined, 'Explore'),
    (Icons.insights_rounded, Icons.insights_outlined, 'Insights'),
    (Icons.person_rounded, Icons.person_outline_rounded, 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: pal.dark ? 0.45 : 0.12),
            blurRadius: 30,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            height: 68,
            decoration: BoxDecoration(
              color: pal.card.withValues(alpha: pal.dark ? 0.78 : 0.84),
              borderRadius: BorderRadius.circular(32),
              border: Border.all(
                color: pal.dark
                    ? const Color(0x1FFFFFFF)
                    : const Color(0x0D000000),
              ),
            ),
            child: LayoutBuilder(
              builder: (context, box) {
                final itemW = (box.maxWidth - 12) / _items.length;
                return Stack(
                  children: [
                    AnimatedPositioned(
                      duration: ms(context, 380),
                      curve: Curves.easeOutCubic,
                      left: 6 + index * itemW,
                      top: 6,
                      bottom: 6,
                      width: itemW,
                      child: Container(
                        decoration: BoxDecoration(
                          color: kPrimary.withValues(
                            alpha: pal.dark ? 0.22 : 0.12,
                          ),
                          borderRadius: BorderRadius.circular(26),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(6),
                      child: Row(
                        children: [
                          for (var i = 0; i < _items.length; i++)
                            Expanded(
                              child: PressScale(
                                scale: 0.92,
                                onTap: () => onChanged(i),
                                child: _NavItem(
                                  active: i == index,
                                  filled: _items[i].$1,
                                  outlined: _items[i].$2,
                                  label: _items[i].$3,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.active,
    required this.filled,
    required this.outlined,
    required this.label,
  });
  final bool active;
  final IconData filled;
  final IconData outlined;
  final String label;

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final color = active ? kPrimary : pal.sub;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AnimatedScale(
          scale: active ? 1.1 : 1,
          duration: ms(context, 300),
          curve: Curves.easeOutBack,
          child: AnimatedSwitcher(
            duration: ms(context, 250),
            transitionBuilder: (c, a) => ScaleTransition(
              scale: a,
              child: FadeTransition(opacity: a, child: c),
            ),
            child: Icon(
              active ? filled : outlined,
              key: ValueKey(active),
              size: 24,
              color: color,
            ),
          ),
        ),
        const SizedBox(height: 3),
        AnimatedDefaultTextStyle(
          duration: ms(context, 250),
          style: ts(11, active ? FontWeight.w700 : FontWeight.w500, color),
          child: Text(label),
        ),
      ],
    );
  }
}

// =============================================================================
// 8. HOME SCREEN
// =============================================================================

class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.onProfile});
  final VoidCallback onProfile;

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final pal = Pal.of(context);
    final now = DateTime.now();
    final list = s.todayHabits;
    final dateStr =
        '${kWeekdaysLong[now.weekday - 1]}, ${kMonths[now.month - 1]} ${now.day}';

    return PageScroll(
      children: [
        Appear(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dateStr.toUpperCase(),
                      style: ts(12, FontWeight.w700, pal.sub, ls: 0.8),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${_greeting()}, ${s.userName}!',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ts(
                        30,
                        FontWeight.w800,
                        pal.text,
                        ls: -0.8,
                        h: 1.1,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Avatar(name: s.userName, onTap: onProfile),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Appear(
          delayMs: 60,
          child: ProgressHero(habits: s.habits, today: s.today),
        ),
        const SizedBox(height: 28),
        Appear(
          delayMs: 120,
          child: Row(
            children: [
              Text(
                "Today's habits",
                style: ts(21, FontWeight.w700, pal.text, ls: -0.3),
              ),
              const Spacer(),
              if (list.isNotEmpty)
                Text(
                  '${s.todayDone}/${list.length}',
                  style: ts(15, FontWeight.w600, pal.sub),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (s.habits.isEmpty)
          EmptyState(
            icon: Icons.spa_rounded,
            title: 'Start your first habit',
            message: 'Small daily actions add up to big change. Create a habit or pick one from Explore.',
            actionLabel: 'Add a habit',
            onAction: () => showHabitSheet(context),
          )
        else if (list.isEmpty)
          const EmptyState(
            icon: Icons.free_breakfast_rounded,
            title: 'A day off',
            message: 'Nothing is scheduled for today. Enjoy the break — you earned it.',
          )
        else
          for (var i = 0; i < list.length; i++)
            Appear(
              key: ValueKey(list[i].id),
              delayMs: 160 + math.min(i, 8) * 55,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: HabitTile(habit: list[i]),
              ),
            ),
      ],
    );
  }
}

class ProgressHero extends StatelessWidget {
  const ProgressHero({super.key, required this.habits, required this.today});
  final List<Habit> habits;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final list = habits.where((h) => h.scheduledOn(today)).toList();
    final total = list.length;
    final done = list.where((h) => h.doneOn(today)).length;
    final p = total == 0 ? 0.0 : done / total;

    String title;
    String sub;
    if (habits.isEmpty) {
      title = "Let's build something good.";
      sub = 'Add your first habit to begin.';
    } else if (total == 0) {
      title = 'Enjoy your day off!';
      sub = 'No habits scheduled today.';
    } else {
      sub = '$done of $total habits completed today.';
      if (done == 0) {
        title = 'A fresh day. Start small.';
      } else if (p < 0.5) {
        title = 'Nice start — keep going!';
      } else if (p < 1) {
        title = "You're doing amazing!";
      } else {
        title = 'Perfect day! All done.';
      }
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(32),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF9378FF), Color(0xFF6A47F2)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: kPrimary.withValues(alpha: 0.35),
              blurRadius: 30,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -40,
              top: -50,
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
            ),
            Positioned(
              left: -30,
              bottom: -60,
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(22),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'TODAY',
                            style: ts(11, FontWeight.w700, Colors.white, ls: 1),
                          ),
                        ),
                        const SizedBox(height: 14),
                        AnimatedSwitcher(
                          duration: ms(context, 350),
                          child: Text(
                            title,
                            key: ValueKey(title),
                            style: ts(
                              24,
                              FontWeight.w800,
                              Colors.white,
                              ls: -0.4,
                              h: 1.15,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          sub,
                          style: ts(
                            14,
                            FontWeight.w500,
                            Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  SizedBox(
                    width: 104,
                    height: 104,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: p),
                      duration: ms(context, 900),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, _) => CustomPaint(
                        painter: RingPainter(
                          progress: v,
                          track: Colors.white.withValues(alpha: 0.22),
                          colors: const [Color(0xFF7CF0C8), Colors.white],
                          stroke: 11,
                        ),
                        child: Center(
                          child: AnimatedCount(
                            value: (p * 100).round(),
                            suffix: '%',
                            style: ts(24, FontWeight.w800, Colors.white),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RingPainter extends CustomPainter {
  RingPainter({
    required this.progress,
    required this.track,
    required this.colors,
    this.stroke = 10,
  });
  final double progress;
  final Color track;
  final List<Color> colors;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = (math.min(size.width, size.height) - stroke) / 2;
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track,
    );
    final pr = math.min(1.0, math.max(0.0, progress));
    if (pr <= 0.001) return;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: math.pi * 2,
        colors: colors,
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(rect);
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * pr, false, paint);
  }

  @override
  bool shouldRepaint(RingPainter old) =>
      old.progress != progress || old.track != track || old.stroke != stroke;
}

class HabitTile extends StatelessWidget {
  const HabitTile({super.key, required this.habit});
  final Habit habit;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final pal = Pal.of(context);
    final done = habit.doneOn(s.today);
    final color = habit.color;
    final streak = s.currentStreak(habit);
    final sub = habit.description.trim().isNotEmpty
        ? habit.description.trim()
        : scheduleLabel(habit.weekdays);

    return PressScale(
      scale: 0.975,
      onTap: () => s.toggleToday(habit),
      onLongPress: () {
        s.haptic(Hap.medium);
        showHabitSheet(context, habit: habit);
      },
      child: AnimatedContainer(
        duration: ms(context, 350),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: done
              ? Color.alphaBlend(
                  color.withValues(alpha: pal.dark ? 0.16 : 0.09),
                  pal.card,
                )
              : pal.card,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: done
                ? color.withValues(alpha: 0.35)
                : (pal.dark ? pal.line : Colors.transparent),
            width: 1.2,
          ),
          boxShadow: pal.shadow,
        ),
        child: Row(
          children: [
            AnimatedContainer(
              duration: ms(context, 350),
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: color.withValues(alpha: done ? 0.28 : 0.16),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(habit.icon, color: color, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedDefaultTextStyle(
                    duration: ms(context, 300),
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      color: done ? pal.text.withValues(alpha: 0.6) : pal.text,
                      decoration: done
                          ? TextDecoration.lineThrough
                          : TextDecoration.none,
                      decorationColor: pal.text.withValues(alpha: 0.4),
                    ),
                    child: Text(
                      habit.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ts(13, FontWeight.w500, pal.sub),
                  ),
                  AnimatedSize(
                    duration: ms(context, 300),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topLeft,
                    child: streak > 0
                        ? Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.local_fire_department_rounded,
                                  size: 16,
                                  color: Color(0xFFFF9F43),
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  streak == 1
                                      ? '1 day streak'
                                      : '$streak day streak',
                                  style: ts(
                                    12,
                                    FontWeight.w700,
                                    const Color(0xFFFF9F43),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                ],
              ),
            ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                s.haptic(Hap.light);
                showHabitSheet(context, habit: habit);
              },
              child: SizedBox(
                width: 34,
                height: 44,
                child: Icon(Icons.more_horiz_rounded, color: pal.sub, size: 22),
              ),
            ),
            const SizedBox(width: 4),
            CheckButton(done: done, color: color),
          ],
        ),
      ),
    );
  }
}

class CheckButton extends StatelessWidget {
  const CheckButton({super.key, required this.done, required this.color});
  final bool done;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return AnimatedContainer(
      duration: ms(context, 300),
      curve: Curves.easeOutCubic,
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? color : Colors.transparent,
        border: Border.all(
          color: done ? color : pal.sub.withValues(alpha: 0.4),
          width: 2,
        ),
        boxShadow: done
            ? [
                BoxShadow(
                  color: color.withValues(alpha: 0.4),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: AnimatedSwitcher(
        duration: ms(context, 320),
        transitionBuilder: (child, anim) => ScaleTransition(
          scale: anim.drive(CurveTween(curve: Curves.easeOutBack)),
          child: FadeTransition(opacity: anim, child: child),
        ),
        child: done
            ? const Icon(
                Icons.check_rounded,
                key: ValueKey('on'),
                size: 22,
                color: Colors.white,
              )
            : const SizedBox.shrink(key: ValueKey('off')),
      ),
    );
  }
}

// =============================================================================
// 9. ADD / EDIT HABIT SHEET
// =============================================================================

Future<void> showHabitSheet(BuildContext context, {Habit? habit}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.38),
    sheetAnimationStyle: AnimationStyle(
      duration: const Duration(milliseconds: 440),
      reverseDuration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    ),
    builder: (_) => HabitSheet(habit: habit),
  );
}

class HabitSheet extends StatefulWidget {
  const HabitSheet({super.key, this.habit});
  final Habit? habit;

  @override
  State<HabitSheet> createState() => _HabitSheetState();
}

class _HabitSheetState extends State<HabitSheet> {
  late final TextEditingController _name = TextEditingController(
    text: widget.habit?.name ?? '',
  );
  late final TextEditingController _desc = TextEditingController(
    text: widget.habit?.description ?? '',
  );
  late int _icon = widget.habit?.iconIndex ?? 0;
  late int _color = widget.habit?.colorIndex ?? 0;
  late bool _custom = widget.habit != null && widget.habit!.weekdays.isNotEmpty;
  late Set<int> _days = {...?widget.habit?.weekdays};

  bool get _editing => widget.habit != null;

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    super.dispose();
  }

  void _save() {
    final s = AppScope.read(context);
    var days = _custom ? {..._days} : <int>{};
    if (days.length == 7) days = <int>{};
    final name = _name.text.trim();
    final desc = _desc.text.trim();
    if (_editing) {
      s.updateHabit(
        widget.habit!,
        name: name,
        description: desc,
        iconIndex: _icon,
        colorIndex: _color,
        weekdays: days,
      );
    } else {
      s.addHabit(
        Habit(
          id: s.newId(),
          name: name,
          description: desc,
          iconIndex: _icon,
          colorIndex: _color,
          weekdays: days,
        ),
      );
    }
    s.haptic(Hap.medium);
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    final s = AppScope.read(context);
    final ok = await confirmDialog(
      context,
      title: 'Delete habit?',
      message:
          '"${widget.habit!.name}" and all of its history will be removed. This can\'t be undone.',
      confirmLabel: 'Delete',
    );
    if (!ok || !mounted) return;
    s.deleteHabit(widget.habit!.id);
    s.haptic(Hap.heavy);
    Navigator.pop(context);
  }

  InputDecoration _decoration(Pal pal, String hint) => InputDecoration(
    hintText: hint,
    hintStyle: ts(16, FontWeight.w500, pal.sub.withValues(alpha: 0.8)),
    filled: true,
    fillColor: pal.track,
    counterText: '',
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide.none,
    ),
  );

  Widget _label(Pal pal, String t) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 10),
    child: Text(
      t.toUpperCase(),
      style: ts(12, FontWeight.w700, pal.sub, ls: 0.8),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final pal = Pal.of(context);
    final color = kHabitColors[_color];
    final viewInset = MediaQuery.viewInsetsOf(context).bottom;
    final trimmed = _name.text.trim();
    final duplicate =
        trimmed.isNotEmpty &&
        s.hasHabitNamed(trimmed, excludeId: widget.habit?.id);
    final canSave =
        trimmed.isNotEmpty && !duplicate && (!_custom || _days.isNotEmpty);

    return AnimatedPadding(
      duration: ms(context, 150),
      padding: EdgeInsets.only(bottom: viewInset),
      child: Container(
        decoration: BoxDecoration(
          color: pal.bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(34)),
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            22,
            12,
            22,
            22 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                    color: pal.sub.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  AnimatedContainer(
                    duration: ms(context, 300),
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: AnimatedSwitcher(
                      duration: ms(context, 250),
                      transitionBuilder: (c, a) => ScaleTransition(
                        scale: a,
                        child: FadeTransition(opacity: a, child: c),
                      ),
                      child: Icon(
                        kIcons[_icon],
                        key: ValueKey('$_icon-$_color'),
                        color: color,
                        size: 32,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _editing ? 'Edit habit' : 'New habit',
                          style: ts(26, FontWeight.w800, pal.text, ls: -0.5),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _editing
                              ? 'Make it yours.'
                              : 'Keep it small. Keep it daily.',
                          style: ts(14, FontWeight.w500, pal.sub),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              _label(pal, 'Name'),
              TextField(
                controller: _name,
                maxLength: 40,
                textCapitalization: TextCapitalization.sentences,
                style: ts(17, FontWeight.w600, pal.text),
                cursorColor: kPrimary,
                decoration: _decoration(pal, 'e.g. Drink 2L Water'),
                onChanged: (_) => setState(() {}),
              ),
              AnimatedSize(
                duration: ms(context, 250),
                curve: Curves.easeOutCubic,
                child: duplicate
                    ? Padding(
                        padding: const EdgeInsets.only(top: 8, left: 4),
                        child: Text(
                          'You already have a habit with this name.',
                          style: ts(
                            13,
                            FontWeight.w600,
                            const Color(0xFFFF6B6B),
                          ),
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              ),
              _label(pal, 'Description (optional)'),
              TextField(
                controller: _desc,
                maxLength: 60,
                textCapitalization: TextCapitalization.sentences,
                style: ts(16, FontWeight.w500, pal.text),
                cursorColor: kPrimary,
                decoration: _decoration(pal, 'A short note to motivate you'),
              ),
              _label(pal, 'Icon'),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (var i = 0; i < kIcons.length; i++)
                    PressScale(
                      scale: 0.9,
                      onTap: () {
                        s.haptic(Hap.select);
                        setState(() => _icon = i);
                      },
                      child: AnimatedContainer(
                        duration: ms(context, 220),
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: i == _icon
                              ? color.withValues(alpha: 0.2)
                              : pal.track,
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: i == _icon ? color : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: Icon(
                          kIcons[i],
                          size: 22,
                          color: i == _icon ? color : pal.sub,
                        ),
                      ),
                    ),
                ],
              ),
              _label(pal, 'Color'),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (var i = 0; i < kHabitColors.length; i++)
                    PressScale(
                      scale: 0.88,
                      onTap: () {
                        s.haptic(Hap.select);
                        setState(() => _color = i);
                      },
                      child: AnimatedContainer(
                        duration: ms(context, 220),
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: kHabitColors[i],
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: i == _color ? pal.text : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                        child: AnimatedScale(
                          scale: i == _color ? 1 : 0,
                          duration: ms(context, 250),
                          curve: Curves.easeOutBack,
                          child: const Icon(
                            Icons.check_rounded,
                            size: 20,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              _label(pal, 'Repeat'),
              SizedBox(
                width: double.infinity,
                child: CupertinoSlidingSegmentedControl<bool>(
                  groupValue: _custom,
                  backgroundColor: pal.track,
                  thumbColor: pal.dark ? const Color(0xFF3A3A46) : Colors.white,
                  children: {
                    false: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Every day',
                        style: ts(14, FontWeight.w600, pal.text),
                      ),
                    ),
                    true: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Custom days',
                        style: ts(14, FontWeight.w600, pal.text),
                      ),
                    ),
                  },
                  onValueChanged: (v) {
                    if (v == null) return;
                    s.haptic(Hap.select);
                    setState(() {
                      _custom = v;
                      if (v && _days.isEmpty) _days = {1, 2, 3, 4, 5};
                    });
                  },
                ),
              ),
              AnimatedSize(
                duration: ms(context, 300),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: _custom
                    ? Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            for (var d = 1; d <= 7; d++)
                              PressScale(
                                scale: 0.88,
                                onTap: () {
                                  s.haptic(Hap.select);
                                  setState(() {
                                    if (!_days.remove(d)) _days.add(d);
                                  });
                                },
                                child: AnimatedContainer(
                                  duration: ms(context, 220),
                                  width: 40,
                                  height: 40,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: _days.contains(d)
                                        ? color
                                        : pal.track,
                                  ),
                                  child: Text(
                                    kDayLetters[d - 1],
                                    style: ts(
                                      14,
                                      FontWeight.w700,
                                      _days.contains(d)
                                          ? Colors.white
                                          : pal.sub,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              ),
              const SizedBox(height: 28),
              GradientButton(
                label: _editing ? 'Save changes' : 'Create habit',
                expand: true,
                onTap: canSave ? _save : null,
              ),
              if (_editing) ...[
                const SizedBox(height: 6),
                Center(
                  child: TextButton(
                    onPressed: _delete,
                    child: Text(
                      'Delete habit',
                      style: ts(16, FontWeight.w600, const Color(0xFFFF5B5B)),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// 10. EXPLORE SCREEN
// =============================================================================

class ExplorePage extends StatefulWidget {
  const ExplorePage({super.key});
  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  final TextEditingController _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  bool _matches(HabitTemplate t, String q) =>
      q.isEmpty ||
      t.name.toLowerCase().contains(q) ||
      t.description.toLowerCase().contains(q) ||
      t.category.toLowerCase().contains(q);

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final s = AppScope.of(context);
    final q = _q.text.trim().toLowerCase();
    final sections = <Widget>[];
    var idx = 0;

    for (final cat in kCategories) {
      final items = kTemplates
          .where((t) => t.category == cat && _matches(t, q))
          .toList();
      if (items.isEmpty) continue;
      sections.add(
        Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 12),
          child: Row(
            children: [
              Icon(kCategoryIcons[cat], size: 20, color: kPrimary),
              const SizedBox(width: 8),
              Text(cat, style: ts(20, FontWeight.w700, pal.text, ls: -0.3)),
            ],
          ),
        ),
      );
      for (final t in items) {
        sections.add(
          Appear(
            key: ValueKey(t.name),
            delayMs: math.min(idx++, 6) * 45,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TemplateTile(template: t, added: s.hasHabitNamed(t.name)),
            ),
          ),
        );
      }
    }

    return PageScroll(
      children: [
        const PageTitle('Explore', 'Pick a habit and make it yours.'),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: pal.card,
            borderRadius: BorderRadius.circular(18),
            boxShadow: pal.shadow,
            border: pal.dark ? Border.all(color: pal.line) : null,
          ),
          child: Row(
            children: [
              Icon(Icons.search_rounded, color: pal.sub),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _q,
                  onChanged: (_) => setState(() {}),
                  cursorColor: kPrimary,
                  style: ts(16, FontWeight.w500, pal.text),
                  decoration: InputDecoration(
                    hintText: 'Search habits',
                    hintStyle: ts(16, FontWeight.w500, pal.sub),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
              AnimatedSwitcher(
                duration: ms(context, 200),
                transitionBuilder: (c, a) =>
                    ScaleTransition(scale: a, child: c),
                child: q.isEmpty
                    ? const SizedBox(key: ValueKey('e'), width: 0)
                    : GestureDetector(
                        key: const ValueKey('x'),
                        onTap: () {
                          _q.clear();
                          setState(() {});
                        },
                        child: Icon(
                          Icons.cancel_rounded,
                          color: pal.sub.withValues(alpha: 0.7),
                          size: 20,
                        ),
                      ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        if (sections.isEmpty)
          const EmptyState(
            icon: Icons.search_off_rounded,
            title: 'No matches',
            message:
                'Try a different word, or create your own habit from Home.',
          )
        else
          ...sections,
      ],
    );
  }
}

class TemplateTile extends StatelessWidget {
  const TemplateTile({super.key, required this.template, required this.added});
  final HabitTemplate template;
  final bool added;

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    final s = AppScope.read(context);
    final color = kHabitColors[template.colorIndex];
    return SurfaceCard(
      radius: 24,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(template.icon, color: color, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  template.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ts(16, FontWeight.w700, pal.text, ls: -0.2),
                ),
                const SizedBox(height: 2),
                Text(
                  template.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ts(13, FontWeight.w500, pal.sub, h: 1.3),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: pal.track,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    scheduleLabel(template.days),
                    style: ts(11, FontWeight.w700, pal.sub),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          PressScale(
            scale: 0.92,
            onTap: added
                ? null
                : () {
                    s.addFromTemplate(template);
                    s.haptic(Hap.medium);
                  },
            child: AnimatedContainer(
              duration: ms(context, 300),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: added ? kSuccess.withValues(alpha: 0.15) : kPrimary,
                borderRadius: BorderRadius.circular(16),
              ),
              child: AnimatedSwitcher(
                duration: ms(context, 250),
                transitionBuilder: (c, a) => ScaleTransition(
                  scale: a,
                  child: FadeTransition(opacity: a, child: c),
                ),
                child: added
                    ? const Row(
                        key: ValueKey('added'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check_rounded, size: 16, color: kSuccess),
                          SizedBox(width: 3),
                          Text(
                            'Added',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: kSuccess,
                            ),
                          ),
                        ],
                      )
                    : const Row(
                        key: ValueKey('add'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.add_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                          SizedBox(width: 2),
                          Text(
                            'Add',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 11. INSIGHTS SCREEN
// =============================================================================

class InsightsPage extends StatefulWidget {
  const InsightsPage({super.key});
  @override
  State<InsightsPage> createState() => _InsightsPageState();
}

class _InsightsPageState extends State<InsightsPage> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final pal = Pal.of(context);

    if (s.habits.isEmpty) {
      return PageScroll(
        children: const [
          PageTitle('Insights', 'Your progress at a glance.'),
          EmptyState(
            icon: Icons.insights_rounded,
            title: 'Nothing to show yet',
            message: 'Add a habit and complete it for a few days — your charts will appear here.',
          ),
        ],
      );
    }

    final week = s.lastDays(7);
    final weekDone = week.fold(0, (a, d) => a + d.done);
    final weekSched = week.fold(0, (a, d) => a + d.scheduled);
    final consistent = s.mostConsistent;
    final rate = (s.weeklyRate * 100).round();

    return PageScroll(
      children: [
        const PageTitle('Insights', 'Your progress at a glance.'),
        Appear(
          child: _WeeklyChart(week: week, done: weekDone, scheduled: weekSched),
        ),
        const SizedBox(height: 16),
        Appear(
          delayMs: 80,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: StatCard(
                  icon: Icons.local_fire_department_rounded,
                  color: const Color(0xFFFF9F43),
                  label: 'Current streak',
                  value: AnimatedCount(
                    value: s.bestCurrentStreak,
                    style: ts(34, FontWeight.w800, pal.text, ls: -1),
                  ),
                  caption:
                      'Best ever: ${s.bestEverStreak} '
                      '${s.bestEverStreak == 1 ? 'day' : 'days'}',
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: StatCard(
                  icon: Icons.check_circle_rounded,
                  color: kSuccess,
                  label: 'Total completed',
                  value: AnimatedCount(
                    value: s.totalCompleted,
                    style: ts(34, FontWeight.w800, pal.text, ls: -1),
                  ),
                  caption: 'All time',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Appear(
          delayMs: 140,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: StatCard(
                  icon: Icons.trending_up_rounded,
                  color: kPrimary,
                  label: 'Weekly rate',
                  value: AnimatedCount(
                    value: rate,
                    suffix: '%',
                    style: ts(34, FontWeight.w800, pal.text, ls: -1),
                  ),
                  caption: 'Last 7 days',
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: StatCard(
                  icon: Icons.emoji_events_rounded,
                  color: const Color(0xFFF0B429),
                  label: 'Most consistent',
                  value: Text(
                    consistent?.habit.name ?? '—',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: ts(
                      consistent == null ? 34 : 19,
                      FontWeight.w800,
                      pal.text,
                      ls: -0.4,
                      h: 1.15,
                    ),
                  ),
                  caption: consistent == null
                      ? 'Complete a habit first'
                      : '${(consistent.rate * 100).round()}% · last 30 days',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Appear(delayMs: 200, child: _buildCalendar(context, s, pal)),
      ],
    );
  }

  Widget _buildCalendar(BuildContext context, AppState s, Pal pal) {
    final first = DateTime(_month.year, _month.month, 1);
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final offset = first.weekday - 1;
    final rows = ((offset + daysInMonth) / 7).ceil();
    final now = DateTime.now();
    final isCurrent = _month.year == now.year && _month.month == now.month;
    final today = s.today;

    Widget cell(int day) {
      final d = DateTime(_month.year, _month.month, day);
      final future = d.isAfter(today);
      final st = future ? null : s.statFor(d);
      final r = st?.ratio;
      final isToday = d == today;
      Color bg;
      if (r == null) {
        bg = pal.track.withValues(alpha: 0.5);
      } else if (r == 0) {
        bg = pal.track;
      } else {
        bg = Color.lerp(kPrimary.withValues(alpha: 0.3), kPrimary, r)!;
      }
      return Padding(
        padding: const EdgeInsets.all(3),
        child: AspectRatio(
          aspectRatio: 1,
          child: AnimatedContainer(
            duration: ms(context, 400),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(10),
              border: isToday ? Border.all(color: kPrimary, width: 2) : null,
            ),
            child: Text(
              '$day',
              style: ts(
                12,
                FontWeight.w600,
                (r ?? 0) > 0.55 ? Colors.white : pal.sub,
              ),
            ),
          ),
        ),
      );
    }

    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Activity',
                      style: ts(19, FontWeight.w700, pal.text, ls: -0.3),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${kMonths[_month.month - 1]} ${_month.year}',
                      style: ts(13, FontWeight.w500, pal.sub),
                    ),
                  ],
                ),
              ),
              _MonthButton(
                icon: Icons.chevron_left_rounded,
                onTap: () {
                  s.haptic(Hap.select);
                  setState(
                    () => _month = DateTime(_month.year, _month.month - 1),
                  );
                },
              ),
              const SizedBox(width: 8),
              _MonthButton(
                icon: Icons.chevron_right_rounded,
                onTap: isCurrent
                    ? null
                    : () {
                        s.haptic(Hap.select);
                        setState(
                          () =>
                              _month = DateTime(_month.year, _month.month + 1),
                        );
                      },
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (final l in kDayLetters)
                Expanded(
                  child: Center(
                    child: Text(l, style: ts(12, FontWeight.w700, pal.sub)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          AnimatedSwitcher(
            duration: ms(context, 300),
            child: Column(
              key: ValueKey('${_month.year}-${_month.month}'),
              children: [
                for (var r = 0; r < rows; r++)
                  Row(
                    children: [
                      for (var c = 0; c < 7; c++)
                        Expanded(
                          child: () {
                            final day = r * 7 + c - offset + 1;
                            if (day < 1 || day > daysInMonth) {
                              return const SizedBox.shrink();
                            }
                            return cell(day);
                          }(),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text('Less', style: ts(12, FontWeight.w600, pal.sub)),
              const SizedBox(width: 6),
              for (final v in const [0.0, 0.34, 0.67, 1.0])
                Container(
                  width: 14,
                  height: 14,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: v == 0
                        ? pal.track
                        : Color.lerp(
                            kPrimary.withValues(alpha: 0.3),
                            kPrimary,
                            v,
                          ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              const SizedBox(width: 6),
              Text('More', style: ts(12, FontWeight.w600, pal.sub)),
            ],
          ),
        ],
      ),
    );
  }
}

class _MonthButton extends StatelessWidget {
  const _MonthButton({required this.icon, this.onTap});
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return PressScale(
      scale: 0.9,
      onTap: onTap,
      child: AnimatedOpacity(
        duration: ms(context, 200),
        opacity: onTap == null ? 0.35 : 1,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: pal.track, shape: BoxShape.circle),
          child: Icon(icon, color: pal.text, size: 22),
        ),
      ),
    );
  }
}

class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.caption,
  });
  final IconData icon;
  final Color color;
  final String label;
  final Widget value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return SurfaceCard(
      radius: 24,
      padding: const EdgeInsets.all(16),
      child: SizedBox(
        height: 116,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, size: 18, color: color),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ts(13, FontWeight.w600, pal.sub),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 44,
              child: Align(alignment: Alignment.centerLeft, child: value),
            ),
            const SizedBox(height: 6),
            Text(
              caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ts(12, FontWeight.w600, pal.sub),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeeklyChart extends StatelessWidget {
  const _WeeklyChart({
    required this.week,
    required this.done,
    required this.scheduled,
  });
  final List<DayStat> week;
  final int done;
  final int scheduled;

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    const chartH = 130.0;
    final maxSched = week.fold(1, (m, d) => math.max(m, d.scheduled));
    final today = dateOnly(DateTime.now());

    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'This week',
                      style: ts(19, FontWeight.w700, pal.text, ls: -0.3),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Habits completed, last 7 days',
                      style: ts(13, FontWeight.w500, pal.sub),
                    ),
                  ],
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  AnimatedCount(
                    value: done,
                    style: ts(28, FontWeight.w800, pal.text, ls: -0.6),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4, left: 2),
                    child: Text(
                      '/$scheduled',
                      style: ts(14, FontWeight.w600, pal.sub),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: chartH + 64,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < week.length; i++)
                  Expanded(
                    child: _Bar(
                      stat: week[i],
                      chartH: chartH,
                      trackFrac: week[i].scheduled / maxSched,
                      fillFrac: week[i].done / maxSched,
                      isToday: week[i].date == today,
                      delayMs: i * 60,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.stat,
    required this.chartH,
    required this.trackFrac,
    required this.fillFrac,
    required this.isToday,
    required this.delayMs,
  });
  final DayStat stat;
  final double chartH;
  final double trackFrac;
  final double fillFrac;
  final bool isToday;
  final int delayMs;

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(
          '${stat.done}',
          style: ts(13, FontWeight.w700, stat.done > 0 ? pal.text : pal.sub),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: chartH,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: trackFrac),
              duration: ms(context, 700 + delayMs),
              curve: Curves.easeOutCubic,
              builder: (_, tv, _) => TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: fillFrac),
                duration: ms(context, 800 + delayMs),
                curve: Curves.easeOutCubic,
                builder: (_, fv, _) {
                  final trackH = math.max(8.0, chartH * tv);
                  final fillH = chartH * fv;
                  return SizedBox(
                    width: 26,
                    height: trackH,
                    child: Stack(
                      alignment: Alignment.bottomCenter,
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: pal.track,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        if (fillH > 1)
                          Container(
                            height: math.min(fillH, trackH),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              gradient: const LinearGradient(
                                colors: [kSecondary, kPrimary],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          kDayLetters[stat.date.weekday - 1],
          style: ts(
            13,
            isToday ? FontWeight.w800 : FontWeight.w600,
            isToday ? kPrimary : pal.sub,
          ),
        ),
        const SizedBox(height: 4),
        AnimatedContainer(
          duration: ms(context, 300),
          width: 5,
          height: 5,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isToday ? kPrimary : Colors.transparent,
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// 12. PROFILE SCREEN
// =============================================================================

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  Future<void> _rename(BuildContext context) async {
    final s = AppScope.read(context);
    final name = await showCupertinoDialog<String>(
      context: context,
      builder: (_) => _NameDialog(initial: s.userName),
    );
    if (name != null) {
      s.setUserName(name);
      s.haptic(Hap.light);
    }
  }

  Future<void> _reset(BuildContext context) async {
    final s = AppScope.read(context);
    final ok = await confirmDialog(
      context,
      title: 'Reset all progress?',
      message: 'Every completion record and streak will be cleared. Your habits will stay.',
      confirmLabel: 'Reset',
    );
    if (ok) {
      s.resetProgress();
      s.haptic(Hap.heavy);
    }
  }

  void _about(BuildContext context) {
    showCupertinoDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text(kAppName),
        content: const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            'A calm, beautiful way to build habits that last.\n\nVersion $kAppVersion\nYour data stays on this device.',
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final pal = Pal.of(context);

    return PageScroll(
      children: [
        const PageTitle('Profile', 'Your habits, your way.'),
        Appear(
          child: SurfaceCard(
            padding: const EdgeInsets.fromLTRB(18, 24, 18, 20),
            child: Column(
              children: [
                Avatar(name: s.userName, size: 84),
                const SizedBox(height: 14),
                PressScale(
                  onTap: () => _rename(context),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          s.userName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ts(24, FontWeight.w800, pal.text, ls: -0.5),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(Icons.edit_rounded, size: 18, color: pal.sub),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    _ProfileStat(value: s.habits.length, label: 'Habits'),
                    _VDivider(color: pal.line),
                    _ProfileStat(value: s.totalCompleted, label: 'Completed'),
                    _VDivider(color: pal.line),
                    _ProfileStat(value: s.bestCurrentStreak, label: 'Streak'),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        Appear(
          delayMs: 80,
          child: SurfaceCard(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _RowHead(
                        icon: Icons.dark_mode_rounded,
                        color: Color(0xFF6A47F2),
                        title: 'Appearance',
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: CupertinoSlidingSegmentedControl<ThemeMode>(
                          groupValue: s.themeMode,
                          backgroundColor: pal.track,
                          thumbColor: pal.dark
                              ? const Color(0xFF3A3A46)
                              : Colors.white,
                          children: {
                            for (final e in const {
                              ThemeMode.light: 'Light',
                              ThemeMode.dark: 'Dark',
                              ThemeMode.system: 'System',
                            }.entries)
                              e.key: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                child: Text(
                                  e.value,
                                  style: ts(14, FontWeight.w600, pal.text),
                                ),
                              ),
                          },
                          onValueChanged: (v) {
                            if (v == null) return;
                            s.haptic(Hap.select);
                            s.setThemeMode(v);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: pal.line),
                SettingsRow(
                  icon: Icons.vibration_rounded,
                  color: const Color(0xFFFF9F43),
                  title: 'Haptic feedback',
                  trailing: CupertinoSwitch(
                    value: s.haptics,
                    activeTrackColor: kPrimary,
                    onChanged: (v) {
                      s.setHaptics(v);
                      s.haptic(Hap.light);
                    },
                  ),
                ),
                Divider(height: 1, color: pal.line),
                SettingsRow(
                  icon: Icons.restart_alt_rounded,
                  color: const Color(0xFFFF5B5B),
                  title: 'Reset all progress',
                  onTap: () => _reset(context),
                  trailing: Icon(Icons.chevron_right_rounded, color: pal.sub),
                ),
                Divider(height: 1, color: pal.line),
                SettingsRow(
                  icon: Icons.info_rounded,
                  color: const Color(0xFF4DA3FF),
                  title: 'About $kAppName',
                  onTap: () => _about(context),
                  trailing: Icon(Icons.chevron_right_rounded, color: pal.sub),
                ),
                Divider(height: 1, color: pal.line),
                SettingsRow(
                  icon: Icons.tag_rounded,
                  color: const Color(0xFF2FBF94),
                  title: 'Version',
                  trailing: Text(
                    kAppVersion,
                    style: ts(15, FontWeight.w600, pal.sub),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _VDivider extends StatelessWidget {
  const _VDivider({required this.color});
  final Color color;
  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 38, color: color);
}

class _ProfileStat extends StatelessWidget {
  const _ProfileStat({required this.value, required this.label});
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Expanded(
      child: Column(
        children: [
          AnimatedCount(
            value: value,
            style: ts(26, FontWeight.w800, pal.text, ls: -0.6),
          ),
          const SizedBox(height: 2),
          Text(label, style: ts(13, FontWeight.w600, pal.sub)),
        ],
      ),
    );
  }
}

class _RowHead extends StatelessWidget {
  const _RowHead({
    required this.icon,
    required this.color,
    required this.title,
  });
  final IconData icon;
  final Color color;
  final String title;

  @override
  Widget build(BuildContext context) {
    final pal = Pal.of(context);
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, size: 19, color: color),
        ),
        const SizedBox(width: 12),
        Text(title, style: ts(16, FontWeight.w600, pal.text)),
      ],
    );
  }
}

class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.trailing,
    this.onTap,
  });
  final IconData icon;
  final Color color;
  final String title;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: _RowHead(icon: icon, color: color, title: title),
          ),
          trailing,
        ],
      ),
    );
    return onTap == null
        ? row
        : PressScale(scale: 0.985, onTap: onTap, child: row);
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initial});
  final String initial;
  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _c = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoAlertDialog(
      title: const Text('Your name'),
      content: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: CupertinoTextField(
          controller: _c,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          placeholder: 'Display name',
          inputFormatters: [LengthLimitingTextInputFormatter(24)],
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
      ),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        CupertinoDialogAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(context, _c.text),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
