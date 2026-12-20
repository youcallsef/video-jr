import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:just_audio/just_audio.dart';
import 'package:audio_service/audio_service.dart' hide MediaItem;
import 'package:audio_service/audio_service.dart' as audio show MediaItem;
import 'package:video_player/video_player.dart';
import 'package:video_thumbnail/video_thumbnail.dart';
import 'package:receive_intent/receive_intent.dart' as ri;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Color(0xFF0A0A0C),
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  try {
    final JrAudioHandler h = await AudioService.init<JrAudioHandler>(
      builder: () => JrAudioHandler(),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.jr.player.audio',
        androidNotificationChannelName: 'Video JR',
        androidNotificationOngoing: true,
        androidStopForegroundOnPause: true,
      ),
    ).timeout(const Duration(seconds: 6));
    PlayerEngine.instance.attachHandler(h);
  } catch (_) {
    // لو الخدمة مش متاحة، التشغيل بيكمل في المقدمة بس
  }
  OpenWith.instance.init();
  runApp(const JRPlayerApp());
}

class C {
  static const Color bg = Color(0xFF050507);
  static const Color bg2 = Color(0xFF0C0B0E);
  static const Color surface = Color(0xFF121016);
  static const Color surface2 = Color(0xFF2B2419);
  static const Color gold = Color(0xFFE6C15A);
  static const Color goldDeep = Color(0xFFA9781C);
  static const Color goldLight = Color(0xFFF7E7B0);
  static const Color accent = Color(0xFFE6C15A);
  static const Color accentSoft = Color(0x33E6C15A);
  static const Color text = Color(0xFFF8F4EA);
  static const Color muted = Color(0xFF9C9284);
  static const Color danger = Color(0xFFFF6B6B);

  static const LinearGradient goldGrad = LinearGradient(
    colors: <Color>[goldDeep, gold, goldLight, gold],
    stops: <double>[0.0, 0.42, 0.72, 1.0],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  static const LinearGradient goldGradH = LinearGradient(
    colors: <Color>[goldDeep, gold, goldLight],
    begin: Alignment.centerRight,
    end: Alignment.centerLeft,
  );

  static const LinearGradient cardGrad = LinearGradient(
    colors: <Color>[Color(0xFF1B1610), Color(0xFF0B0A0D)],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  static const LinearGradient screenGrad = LinearGradient(
    colors: <Color>[Color(0xFF0C0B0E), bg],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const BoxShadow goldGlow = BoxShadow(
    color: Color(0x2EE6C15A),
    blurRadius: 22,
    offset: Offset(0, 8),
  );
}

ThemeData jrTheme() {
  final ThemeData base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: C.bg,
    colorScheme: base.colorScheme.copyWith(
      primary: C.gold,
      secondary: C.goldLight,
      surface: C.surface,
      onSurface: C.text,
      onPrimary: C.bg,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      iconTheme: IconThemeData(color: C.gold),
      titleTextStyle:
          TextStyle(color: C.text, fontSize: 18, fontWeight: FontWeight.w800),
    ),
    textTheme: base.textTheme.apply(bodyColor: C.text, displayColor: C.text),
    dividerColor: C.surface2,
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith<Color>(
        (Set<WidgetState> states) =>
            states.contains(WidgetState.selected) ? C.gold : C.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith<Color>(
        (Set<WidgetState> states) => states.contains(WidgetState.selected)
            ? C.accentSoft
            : C.surface2,
      ),
    ),
    sliderTheme: const SliderThemeData(
      trackHeight: 4,
      activeTrackColor: C.gold,
      inactiveTrackColor: C.surface2,
      thumbColor: C.goldLight,
      overlayColor: C.accentSoft,
      thumbShape: RoundSliderThumbShape(enabledThumbRadius: 7),
      overlayShape: RoundSliderOverlayShape(overlayRadius: 16),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: Color(0xFF1B1610),
      contentTextStyle: TextStyle(color: C.goldLight, fontSize: 14),
      behavior: SnackBarBehavior.floating,
    ),
    dialogTheme: base.dialogTheme.copyWith(
      backgroundColor: C.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: C.surface2),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: C.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
    ),
  );
}

/// خلفية سوداء بحركة ذهبية خفيفة — تتكرر في كل الشاشات.
class JRBackground extends StatefulWidget {
  const JRBackground({super.key, required this.child});

  final Widget child;

  @override
  State<JRBackground> createState() => _JRBackgroundState();
}

class _JRBackgroundState extends State<JRBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (BuildContext ctx, Widget? child) {
        final double t = Curves.easeInOut.transform(_c.value);
        return DecoratedBox(
          decoration: const BoxDecoration(gradient: C.screenGrad),
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment(-0.9 + 1.8 * t, -1.0),
                        radius: 1.25,
                        colors: <Color>[
                          C.gold.withValues(alpha: 0.10),
                          C.gold.withValues(alpha: 0.02),
                          Colors.transparent,
                        ],
                        stops: const <double>[0.0, 0.45, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fill(child: child ?? const SizedBox.shrink()),
            ],
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// خط ذهبي متدرّج رفيع.
class GoldRule extends StatelessWidget {
  const GoldRule({super.key, this.height = 2, this.width});

  final double height;
  final double? width;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        gradient: C.goldGradH,
        borderRadius: BorderRadius.circular(height),
      ),
    );
  }
}

/// نص بتدرّج ذهبي.
class GoldText extends StatelessWidget {
  const GoldText(this.text, {super.key, this.size = 18, this.weight = FontWeight.w800});

  final String text;
  final double size;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (Rect r) => C.goldGradH.createShader(r),
      child: Text(
        text,
        style: TextStyle(
          fontSize: size,
          fontWeight: weight,
          color: Colors.white,
          height: 1.2,
        ),
      ),
    );
  }
}

class _GoldIconButton extends StatelessWidget {
  const _GoldIconButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: C.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: C.surface2),
          ),
          child: Icon(icon, size: 20, color: onTap == null ? C.muted : C.gold),
        ),
      ),
    );
  }
}

class JRPlayerApp extends StatelessWidget {
  const JRPlayerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Video JR',
      debugShowCheckedModeBanner: false,
      theme: jrTheme(),
      locale: const Locale('ar'),
      supportedLocales: const <Locale>[Locale('ar')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (BuildContext context, Widget? child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const _Bootstrap(),
    );
  }
}

class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> with WidgetsBindingObserver {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Store.instance.init().then((_) {
      if (mounted) setState(() {});
    });
    PlayerEngine.instance.addListener(_onPlayerChanged);
    OpenWith.instance.pending.addListener(_onExternalFile);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onExternalFile());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    OpenWith.instance.pending.removeListener(_onExternalFile);
    PlayerEngine.instance.removeListener(_onPlayerChanged);
    super.dispose();
  }

  /// الشاشة بتقفل أو التطبيق بيروح للخلفية: صوت الفيديو بيكمل من الخدمة.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      PlayerEngine.instance.onAppPaused();
    } else if (state == AppLifecycleState.resumed) {
      PlayerEngine.instance.onAppResumed();
    }
  }

  /// ملف اتفتح من مدير الملفات — بنشغّله ونفتح المشغل.
  void _onExternalFile() {
    final MediaItem? item = OpenWith.instance.pending.value;
    if (item == null || !mounted) return;
    OpenWith.instance.pending.value = null;
    _playExternal(item);
  }

  Future<void> _playExternal(MediaItem item) async {
    final MediaItem playing = await PlayerEngine.instance.openExternal(item);
    if (!mounted) return;
    final NavigatorState nav = Navigator.of(context);
    nav.popUntil((Route<dynamic> r) => r.isFirst);
    nav.push(
      MaterialPageRoute<void>(builder: (BuildContext ctx) {
        return PlayerScreen(item: playing);
      }),
    );
  }

  void _onPlayerChanged() {
    if (mounted) setState(() {});
  }

  void _openPlayer() {
    final MediaItem? item = PlayerEngine.instance.current;
    if (item == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (BuildContext ctx) {
        return PlayerScreen(item: item);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> screens = <Widget>[
      const LibraryScreen(),
      const PlaylistsScreen(),
      const ChatScreen(),
      const SettingsScreen(),
    ];
    return Scaffold(
      body: IndexedStack(index: _index, children: screens),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (PlayerEngine.instance.current != null)
            MiniPlayer(onTap: _openPlayer),
          _buildNavBar(),
        ],
      ),
    );
  }

  Widget _buildNavBar() {
    final List<_NavItem> items = <_NavItem>[
      const _NavItem('المكتبة', Icons.video_library_rounded),
      const _NavItem('القوائم', Icons.queue_music_rounded),
      const _NavItem('المساعد', Icons.auto_awesome_rounded),
      const _NavItem('الإعدادات', Icons.tune_rounded),
    ];
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[Color(0xFF0E0C09), C.bg],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        border: Border(top: BorderSide(color: C.surface2)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 70,
          child: Row(
            children: List<Widget>.generate(items.length, (int i) {
              final bool active = _index == i;
              return Expanded(
                child: InkWell(
                  onTap: () => setState(() => _index = i),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 15, vertical: 5),
                        decoration: BoxDecoration(
                          gradient: active ? C.goldGrad : null,
                          color: active ? null : Colors.transparent,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: active ? const <BoxShadow>[C.goldGlow] : null,
                        ),
                        child: Icon(
                          items[i].icon,
                          size: 22,
                          color: active ? C.bg : C.muted,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        items[i].label,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight:
                              active ? FontWeight.w800 : FontWeight.w500,
                          color: active ? C.goldLight : C.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  const _NavItem(this.label, this.icon);
  final String label;
  final IconData icon;
}

// ============================ الشريط الصغير ============================

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final PlayerEngine p = PlayerEngine.instance;
    final MediaItem? item = p.current;
    if (item == null) return const SizedBox.shrink();
    final Duration dur = p.duration;
    final Duration pos = p.position;
    final double prog = dur.inMilliseconds <= 0
        ? 0.0
        : (pos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0).toDouble();
    return Material(
      color: const Color(0xFF0E0C09),
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            LinearProgressIndicator(
              value: prog,
              minHeight: 2,
              backgroundColor: C.surface2,
              valueColor: const AlwaysStoppedAnimation<Color>(C.gold),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: <Widget>[
                  CoverBox(item: item, size: 40),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w600)),
                        Text(
                          p.isPlaying ? 'شغّال الآن' : 'متوقف',
                          style: const TextStyle(
                              fontSize: 11, color: C.goldLight),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: p.togglePlay,
                    icon: Icon(
                        p.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: C.gold),
                  ),
                  IconButton(
                    onPressed: p.stopAndClear,
                    icon: const Icon(Icons.close_rounded,
                        size: 18, color: C.muted),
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

class CoverBox extends StatelessWidget {
  const CoverBox({super.key, required this.item, required this.size});
  final MediaItem item;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.28),
        gradient: C.goldGrad,
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: C.gold.withValues(alpha: 0.18),
            blurRadius: size * 0.3,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.28),
        child: ThumbView(
          item: item,
          placeholder: Center(
            child: Icon(
              item.isVideo
                  ? Icons.movie_creation_rounded
                  : Icons.graphic_eq_rounded,
              size: size * 0.5,
              color: C.bg,
            ),
          ),
        ),
      ),
    );
  }
}
// ============================ الترحيب الأول ============================

class _WelcomeSlide {
  const _WelcomeSlide({
    required this.icon,
    required this.badge,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String badge;
  final String title;
  final String body;
}

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final PageController _pc = PageController();
  int _page = 0;

  static const List<_WelcomeSlide> _slides = <_WelcomeSlide>[
    _WelcomeSlide(
      icon: Icons.video_library_rounded,
      badge: 'مكتبتك',
      title: 'كل الفيديو والصوت اللي على تليفونك',
      body:
          'التطبيق بيقرا ملفات mp4 و mp3 من ذاكرة الموبايل ويعرضها في بطاقات كبيرة، مع بحث وترتيب ومفضلة و«كمّل اللي بدأته».',
    ),
    _WelcomeSlide(
      icon: Icons.auto_awesome_rounded,
      badge: 'المساعد',
      title: 'قوله «شغل فيديو كذا» وهو يشغّله',
      body:
          'شات ذكي جوه التطبيق بيتحكم في المشغّل: تشغيل بالاسم، وقف، تقديم وترجيع، سرعة، صوت، والملف اللي بعده. وبيفهم بالمايك كمان.',
    ),
    _WelcomeSlide(
      icon: Icons.diamond_rounded,
      badge: 'الشكل',
      title: 'أسود وذهبي، بتدرّج بيتحرك',
      body:
          'واجهة غامقة بتفاصيل ذهبية ناعمة، مشغّل بإيماءات، ترجمة بحجم ولون، وقوائم تشغيل.',
    ),
  ];

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  bool get _isLast => _page == _slides.length - 1;

  Future<void> _finish() async {
    await Store.instance.setOnboarded(true);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (BuildContext ctx) => const RootShell(),
      ),
    );
  }

  Future<void> _next() async {
    if (_isLast) {
      await _finish();
      return;
    }
    await _pc.nextPage(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      body: JRBackground(
        child: SafeArea(
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        gradient: C.goldGrad,
                        boxShadow: const <BoxShadow>[C.goldGlow],
                      ),
                      child: const Center(
                        child: Text('JR',
                            style: TextStyle(
                                color: C.bg,
                                fontSize: 13,
                                fontWeight: FontWeight.w900)),
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: _isLast ? null : _finish,
                      child: const Text('تخطي',
                          style: TextStyle(fontSize: 12.5, color: C.muted)),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pc,
                  onPageChanged: (int i) => setState(() => _page = i),
                  itemCount: _slides.length,
                  itemBuilder: (BuildContext ctx, int i) {
                    final _WelcomeSlide s = _slides[i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Container(
                            width: 132,
                            height: 132,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(44),
                              gradient: C.goldGrad,
                              boxShadow: <BoxShadow>[
                                BoxShadow(
                                  color: C.gold.withValues(alpha: 0.28),
                                  blurRadius: 44,
                                  offset: const Offset(0, 14),
                                ),
                              ],
                            ),
                            child: Icon(s.icon, size: 62, color: C.bg),
                          ),
                          const SizedBox(height: 30),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 5),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                  color: C.gold.withValues(alpha: 0.45)),
                            ),
                            child: Text(s.badge,
                                style: const TextStyle(
                                    fontSize: 11,
                                    color: C.gold,
                                    fontWeight: FontWeight.w700)),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            s.title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                height: 1.35),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            s.body,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontSize: 13,
                                color: C.muted,
                                height: 1.8),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List<Widget>.generate(_slides.length, (int i) {
                  final bool active = i == _page;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: active ? 26 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      gradient: active ? C.goldGrad : null,
                      color: active ? null : C.surface2,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  );
                }),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                child: _PillButton(
                  label: _isLast ? 'ابدأ' : 'التالي',
                  filled: true,
                  icon: _isLast ? Icons.play_arrow_rounded : Icons.arrow_back_rounded,
                  onTap: _next,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bootstrap extends StatefulWidget {
  const _Bootstrap();

  @override
  State<_Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<_Bootstrap> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    Store.instance.init().then((_) {
      if (mounted) setState(() => _ready = true);
    }).catchError((Object e) {
      if (mounted) setState(() => _ready = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(
        backgroundColor: C.bg,
        body: Center(
          child: CircularProgressIndicator(color: C.gold, strokeWidth: 2.4),
        ),
      );
    }
    if (Store.instance.onboarded) return const RootShell();
    return const WelcomeScreen();
  }
}

/// العلامة الذهبية الصغيرة اللي بتفتح المساعد من جوّه المشغّل.
class _AiMark extends StatelessWidget {
  const _AiMark({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: C.goldGrad,
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: C.gold.withValues(alpha: 0.35),
              blurRadius: 14,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: const Icon(Icons.auto_awesome_rounded, size: 17, color: C.bg),
      ),
    );
  }
}

class MediaItem {
  MediaItem({
    required this.path,
    required this.name,
    required this.isVideo,
    required this.size,
    required this.modified,
    this.durationMs = 0,
    this.kindUnknown = false,
  });

  final String path;
  final String name;
  final bool isVideo;
  final int size;
  final DateTime modified;
  int durationMs;

  /// true لو الملف جاي من برّه التطبيق ومش معروف هو فيديو ولا صوت.
  final bool kindUnknown;

  /// مسار content:// جاي من تطبيق تاني، مش مسار ملف عادي.
  bool get isContentUri => path.startsWith('content://');

  Map<String, dynamic> toJson() => <String, dynamic>{
        'path': path,
        'name': name,
        'video': isVideo,
        'size': size,
        'modified': modified.millisecondsSinceEpoch,
        'duration': durationMs,
      };

  static MediaItem fromJson(Map<String, dynamic> m) => MediaItem(
        path: (m['path'] ?? '') as String,
        name: (m['name'] ?? '') as String,
        isVideo: (m['video'] ?? false) as bool,
        size: (m['size'] ?? 0) as int,
        modified: DateTime.fromMillisecondsSinceEpoch((m['modified'] ?? 0) as int),
        durationMs: (m['duration'] ?? 0) as int,
      );
}

class Playlist {
  Playlist({required this.name, required this.paths});
  String name;
  List<String> paths;

  Map<String, dynamic> toJson() =>
      <String, dynamic>{'name': name, 'paths': paths};

  static Playlist fromJson(Map<String, dynamic> m) => Playlist(
        name: (m['name'] ?? '') as String,
        paths: ((m['paths'] ?? <dynamic>[]) as List<dynamic>)
            .map((dynamic e) => e.toString())
            .toList(),
      );
}

// ==================== فتح الملفات من برّه التطبيق ====================

/// بيستقبل الملف اللي المستخدم بيدوس عليه في مدير الملفات ويختار «Video JR».
/// شغال في الحالتين: التطبيق مقفول (cold start) أو مفتوح في الخلفية.
class OpenWith {
  OpenWith._();
  static final OpenWith instance = OpenWith._();

  /// الملف اللي وصل، وRootShell بياخده أول ما يبقى جاهز.
  final ValueNotifier<MediaItem?> pending = ValueNotifier<MediaItem?>(null);

  StreamSubscription<ri.Intent?>? _sub;
  bool _started = false;

  static const Set<String> _videoExt = <String>{
    'mp4',
    'mkv',
    'webm',
    'mov',
    '3gp',
    'avi',
    'm4v',
    'ts',
    'flv',
    'wmv',
    'mpg',
  };
  static const Set<String> _audioExt = <String>{
    'mp3',
    'm4a',
    'aac',
    'wav',
    'ogg',
    'oga',
    'opus',
    'flac',
    'amr',
    'wma',
  };

  /// بيتنادى مرة واحدة من main(). لو مفيش intent خالص التطبيق بيكمل عادي.
  Future<void> init() async {
    if (_started) return;
    _started = true;
    try {
      _take(await ri.ReceiveIntent.getInitialIntent());
    } catch (_) {
      // مفيش intent — التطبيق بيفتح عادي
    }
    try {
      _sub = ri.ReceiveIntent.receivedIntentStream.listen(
        _take,
        onError: (Object e, StackTrace st) {},
      );
    } catch (_) {
      // لو الستريم مش متاح، الفتح من برّه بيقف لوحده والباقي بيكمل
    }
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
  }

  void _take(ri.Intent? intent) {
    final MediaItem? item = _fromIntent(intent);
    if (item != null) pending.value = item;
  }

  MediaItem? _fromIntent(ri.Intent? intent) {
    if (intent == null || intent.isNull) return null;
    if (intent.action != 'android.intent.action.VIEW') return null;
    final String raw = intent.data ?? '';
    if (raw.isEmpty) return null;

    Uri uri;
    try {
      uri = Uri.parse(raw);
    } catch (_) {
      return null;
    }
    final String scheme = uri.scheme.toLowerCase();
    if (scheme != 'file' && scheme != 'content') return null;

    String path = raw;
    if (scheme == 'file') {
      try {
        path = uri.toFilePath();
      } catch (_) {
        path = uri.path;
      }
    }

    String name = _nameFrom(raw);
    int size = 0;
    DateTime modified = DateTime.now();
    if (scheme == 'file') {
      try {
        final File f = File(path);
        if (f.existsSync()) {
          final FileStat st = f.statSync();
          size = st.size;
          modified = st.modified;
          if (name.isEmpty) {
            final int cut = path.lastIndexOf('/');
            name = cut >= 0 ? path.substring(cut + 1) : path;
          }
        }
      } catch (_) {}
    }

    final bool? video = _looksVideo(raw, name);
    return MediaItem(
      path: path,
      name: name.isEmpty ? 'ملف من برّه التطبيق' : name,
      isVideo: video ?? true,
      kindUnknown: video == null,
      size: size,
      modified: modified,
    );
  }

  /// اسم مقروء من الـ uri لو موجود، وإلا فاضي.
  String _nameFrom(String raw) {
    String s = raw;
    try {
      s = Uri.decodeComponent(s);
    } catch (_) {}
    final int q = s.indexOf('?');
    if (q >= 0) s = s.substring(0, q);
    int cut = s.lastIndexOf('/');
    if (cut >= 0) s = s.substring(cut + 1);
    cut = s.lastIndexOf(':');
    if (cut >= 0 && cut < s.length - 1) s = s.substring(cut + 1);
    if (s.isEmpty) return '';
    if (RegExp(r'^[0-9]+$').hasMatch(s)) return '';
    return s;
  }

  /// true فيديو، false صوت، null مش معروف.
  bool? _looksVideo(String raw, String name) {
    final String low = raw.toLowerCase();
    if (low.contains('/video/')) return true;
    if (low.contains('/audio/')) return false;
    final String n = name.toLowerCase();
    final int dot = n.lastIndexOf('.');
    if (dot >= 0 && dot < n.length - 1) {
      final String ext = n.substring(dot + 1);
      if (_videoExt.contains(ext)) return true;
      if (_audioExt.contains(ext)) return false;
    }
    return null;
  }
}

// ============================ التخزين ============================

class Store {
  Store._();
  static final Store instance = Store._();

  SharedPreferences? _p;

  Future<void> init() async {
    if (_p != null) return;
    _p = await SharedPreferences.getInstance();
  }

  SharedPreferences? get prefs => _p;

  // ---------- الإعدادات ----------
  double get speed => _p?.getDouble('speed') ?? 1.0;
  Future<void> setSpeed(double v) async {
    await _p?.setDouble('speed', v);
  }

  int get subSize => _p?.getInt('subSize') ?? 20;
  Future<void> setSubSize(int v) async {
    await _p?.setInt('subSize', v);
  }

  String get subColor => _p?.getString('subColor') ?? 'white';
  Future<void> setSubColor(String v) async {
    await _p?.setString('subColor', v);
  }

  bool get autoResume => _p?.getBool('autoResume') ?? true;
  Future<void> setAutoResume(bool v) async {
    await _p?.setBool('autoResume', v);
  }

  bool get autoNext => _p?.getBool('autoNext') ?? true;
  Future<void> setAutoNext(bool v) async {
    await _p?.setBool('autoNext', v);
  }

  bool get hideSmall => _p?.getBool('hideSmall') ?? false;
  Future<void> setHideSmall(bool v) async {
    await _p?.setBool('hideSmall', v);
  }

  int get smallLimitKb => _p?.getInt('smallLimitKb') ?? 500;
  Future<void> setSmallLimitKb(int v) async {
    await _p?.setInt('smallLimitKb', v);
  }

  int get sortMode => _p?.getInt('sortMode') ?? 0;
  Future<void> setSortMode(int v) async {
    await _p?.setInt('sortMode', v);
  }

  /// التشغيل في الخلفية: صوت التشغيل يكمّل والشاشة مقفولة.
  bool get backgroundAudio => _p?.getBool('bgAudio') ?? true;
  Future<void> setBackgroundAudio(bool v) async {
    await _p?.setBool('bgAudio', v);
  }

  // ---------- مواضع التوقف ----------
  Map<String, int> _positions() {
    final String? raw = _p?.getString('positions');
    if (raw == null || raw.isEmpty) return <String, int>{};
    try {
      final Map<String, dynamic> m =
          jsonDecode(raw) as Map<String, dynamic>;
      final Map<String, int> out = <String, int>{};
      m.forEach((String k, dynamic v) {
        out[k] = (v as num).toInt();
      });
      return out;
    } catch (_) {
      return <String, int>{};
    }
  }

  int positionOf(String path) => _positions()[path] ?? 0;

  Future<void> savePosition(String path, int ms) async {
    if (_p == null) return;
    final Map<String, int> m = _positions();
    if (ms < 4000) {
      m.remove(path);
    } else {
      m[path] = ms;
    }
    if (m.length > 300) {
      final List<String> keys = m.keys.toList();
      for (int i = 0; i < keys.length - 300; i++) {
        m.remove(keys[i]);
      }
    }
    await _p?.setString('positions', jsonEncode(m));
  }

  Future<void> clearPosition(String path) async {
    if (_p == null) return;
    final Map<String, int> m = _positions();
    m.remove(path);
    await _p?.setString('positions', jsonEncode(m));
  }

  // ---------- مدد الملفات ----------
  Map<String, int> durations() {
    final String? raw = _p?.getString('durations');
    if (raw == null || raw.isEmpty) return <String, int>{};
    try {
      final Map<String, dynamic> m = jsonDecode(raw) as Map<String, dynamic>;
      final Map<String, int> out = <String, int>{};
      m.forEach((String k, dynamic v) {
        out[k] = (v as num).toInt();
      });
      return out;
    } catch (_) {
      return <String, int>{};
    }
  }

  Future<void> saveDurations(Map<String, int> batch) async {
    if (_p == null || batch.isEmpty) return;
    final Map<String, int> m = durations();
    m.addAll(batch);
    if (m.length > 3000) {
      final List<String> keys = m.keys.toList();
      for (int i = 0; i < keys.length - 3000; i++) {
        m.remove(keys[i]);
      }
    }
    await _p?.setString('durations', jsonEncode(m));
  }

  // ---------- آخر ملف ----------
  String? get lastPath => _p?.getString('lastPath');
  Future<void> setLastPath(String path) async {
    await _p?.setString('lastPath', path);
  }

  // ---------- المفضلة ----------
  List<String> get favourites =>
      _p?.getStringList('favourites') ?? <String>[];

  Future<void> toggleFavourite(String path) async {
    final List<String> f = List<String>.from(favourites);
    if (f.contains(path)) {
      f.remove(path);
    } else {
      f.add(path);
    }
    await _p?.setStringList('favourites', f);
  }

  // ---------- قوائم التشغيل ----------
  List<Playlist> playlists() {
    final String? raw = _p?.getString('playlists');
    if (raw == null || raw.isEmpty) return <Playlist>[];
    try {
      final List<dynamic> l = jsonDecode(raw) as List<dynamic>;
      return l
          .map((dynamic e) =>
              Playlist.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return <Playlist>[];
    }
  }

  Future<void> savePlaylists(List<Playlist> l) async {
    await _p?.setString(
        'playlists', jsonEncode(l.map((Playlist e) => e.toJson()).toList()));
  }

  // ---------- سجل المشاهدة ----------
  List<String> get history => _p?.getStringList('history') ?? <String>[];

  Future<void> pushHistory(String path) async {
    final List<String> h = List<String>.from(history);
    h.remove(path);
    h.insert(0, path);
    while (h.length > 30) {
      h.removeLast();
    }
    await _p?.setStringList('history', h);
  }

  // ---------- الترحيب ----------
  bool get onboarded => _p?.getBool('onboarded') ?? false;
  Future<void> setOnboarded(bool v) async {
    await _p?.setBool('onboarded', v);
  }

  // ---------- نقل المسار بعد إعادة التسمية ----------
  Future<void> migratePath(String oldPath, String newPath) async {
    final List<String> f = List<String>.from(favourites);
    final int fi = f.indexOf(oldPath);
    if (fi >= 0) {
      f[fi] = newPath;
      await _p?.setStringList('favourites', f);
    }
    final Map<String, int> pos = _positions();
    final int? ms = pos.remove(oldPath);
    if (ms != null) {
      pos[newPath] = ms;
      await _p?.setString('positions', jsonEncode(pos));
    }
    final List<Playlist> pls = playlists();
    bool changed = false;
    for (final Playlist pl in pls) {
      for (int i = 0; i < pl.paths.length; i++) {
        if (pl.paths[i] == oldPath) {
          pl.paths[i] = newPath;
          changed = true;
        }
      }
    }
    if (changed) await savePlaylists(pls);
    if (lastPath == oldPath) await setLastPath(newPath);
  }

  // ---------- نسيان مسار بعد الحذف ----------
  Future<void> forgetPath(String path) async {
    final List<String> f = List<String>.from(favourites);
    if (f.remove(path)) await _p?.setStringList('favourites', f);
    final Map<String, int> pos = _positions();
    if (pos.remove(path) != null) {
      await _p?.setString('positions', jsonEncode(pos));
    }
    final List<Playlist> pls = playlists();
    bool changed = false;
    for (final Playlist pl in pls) {
      final int before = pl.paths.length;
      pl.paths.removeWhere((String e) => e == path);
      if (pl.paths.length != before) changed = true;
    }
    if (changed) await savePlaylists(pls);
    final List<String> h = List<String>.from(history);
    if (h.remove(path)) await _p?.setStringList('history', h);
    if (lastPath == path) await _p?.remove('lastPath');
  }
}

// ============================ أدوات مساعدة ============================

String fmtDuration(Duration d) {
  if (d.inMilliseconds <= 0) return '--:--';
  final int total = d.inSeconds;
  final int h = total ~/ 3600;
  final int m = (total % 3600) ~/ 60;
  final int s = total % 60;
  final String mm = m.toString().padLeft(2, '0');
  final String ss = s.toString().padLeft(2, '0');
  return h > 0 ? '$h:$mm:$ss' : '$m:$ss';
}

String fmtSize(int bytes) {
  if (bytes <= 0) return '0 م.ب';
  final double mb = bytes / (1024 * 1024);
  if (mb < 1) {
    return '${(bytes / 1024).round()} ك.ب';
  }
  if (mb < 1024) {
    return '${mb.toStringAsFixed(mb < 10 ? 1 : 0)} م.ب';
  }
  return '${(mb / 1024).toStringAsFixed(2)} ج.ب';
}

// ============================ قراءة الملفات ============================

class MediaScanner {
  static Future<List<String>> _roots() async {
    if (await Directory('/storage/emulated/0').exists()) {
      return <String>['/storage/emulated/0'];
    }
    if (await Directory('/sdcard').exists()) return <String>['/sdcard'];
    return <String>[];
  }

  /// ترجع null لو الصلاحية اتقبلت، أو رسالة لعرضها للمستخدم.
  static Future<String?> ensurePermission() async {
    if (!Platform.isAndroid) return null;
    try {
      final Map<Permission, PermissionStatus> st =
          await <Permission>[Permission.videos, Permission.audio]
              .request();
      final PermissionStatus? video = st[Permission.videos];
      final PermissionStatus? audio = st[Permission.audio];
      // أندرويد 14+ ممكن يدي وصول للملفات المختارة بس (limited)،
      // وده مقبول: التطبيق يعرض اللي مسموح له بيه بدل ما يبان معطّل.
      final bool media = (video?.isGranted ?? false) ||
          (audio?.isGranted ?? false) ||
          (video?.isLimited ?? false) ||
          (audio?.isLimited ?? false);
      if (media) return null;
      final PermissionStatus legacy = await Permission.storage.request();
      if (legacy.isGranted) return null;
      final bool blocked = (st[Permission.videos]?.isPermanentlyDenied ??
              false) ||
          (st[Permission.audio]?.isPermanentlyDenied ?? false) ||
          legacy.isPermanentlyDenied;
      return blocked ? 'blocked' : 'denied';
    } catch (_) {
      return 'denied';
    }
  }

  /// ملف لازم يتخطى: مخفي، أو رايح لسلة محذوفات أندرويد
  /// (أندرويد بيسمّي المحذوف «-trashed-<رقم>»).
  static bool isJunkPath(String path) {
    final String low = path.toLowerCase();
    final int cut = low.lastIndexOf('/');
    final String base = cut >= 0 ? low.substring(cut + 1) : low;
    if (base.startsWith('.')) return true;
    if (low.contains('-trashed-')) return true;
    if (low.contains('/.trashed')) return true;
    if (low.contains('/.trash')) return true;
    return false;
  }

  static Future<List<MediaItem>> scan({int limit = 4000}) async {
    final List<MediaItem> out = <MediaItem>[];
    final Set<String> seen = <String>{};
    for (final String root in await _roots()) {
      if (!await Directory(root).exists()) continue;
      final List<Directory> queue = <Directory>[Directory(root)];
      int visited = 0;
      while (queue.isNotEmpty && out.length < limit && visited < 25000) {
        final Directory dir = queue.removeLast();
        visited++;
        try {
          await for (final FileSystemEntity e
              in dir.list(followLinks: false)) {
            final String p = e.path;
            final String low = p.toLowerCase();
            if (e is Directory) {
              final int cut = low.lastIndexOf('/');
              final String base = cut >= 0 ? low.substring(cut + 1) : low;
              if (base.startsWith('.') ||
                  base == 'android' ||
                  base == 'data' ||
                  base == 'obb' ||
                  base == 'lost+found') {
                continue;
              }
              queue.add(Directory(p));
            } else if (e is File) {
              if (isJunkPath(p)) continue;
              final bool video = low.endsWith('.mp4');
              final bool audio = low.endsWith('.mp3');
              if (!video && !audio) continue;
              if (!seen.add(p)) continue;
              try {
                final FileStat st = await e.stat();
                // صفر بايت أو أصغر من إنه يبقى ملف ميديا سليم.
                if (st.size < 2048) continue;
                final int cut = p.lastIndexOf('/');
                out.add(MediaItem(
                  path: p,
                  name: cut >= 0 ? p.substring(cut + 1) : p,
                  isVideo: video,
                  size: st.size,
                  modified: st.modified,
                ));
              } catch (_) {
                continue;
              }
            }
          }
        } catch (_) {
          continue;
        }
      }
    }
    return out;
  }
}

const List<String> sortLabels = <String>[
  'الأحدث',
  'الاسم',
  'الأكبر حجماً',
  'الأطول',
];

List<MediaItem> applySort(List<MediaItem> items, int mode) {
  final List<MediaItem> l = List<MediaItem>.from(items);
  switch (mode) {
    case 1:
      l.sort((MediaItem a, MediaItem b) =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      break;
    case 2:
      l.sort((MediaItem a, MediaItem b) => b.size.compareTo(a.size));
      break;
    case 3:
      l.sort((MediaItem a, MediaItem b) => b.durationMs.compareTo(a.durationMs));
      break;
    default:
      l.sort((MediaItem a, MediaItem b) => b.modified.compareTo(a.modified));
  }
  return l;
}

// ============================ محرك التشغيل ============================

/// فحص سريع للنت — التطبيق كله بيشتغل أوفلاين ما عدا المساعد.
class JrNet {
  static Future<bool> online() async {
    try {
      final List<InternetAddress> r = await InternetAddress.lookup(
        'api.apiaifree.com',
      ).timeout(const Duration(seconds: 4));
      return r.isNotEmpty && r.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }
}

/// خدمة الصوت في الخلفية: التشغيل بيكمل والشاشة مقفولة،
/// وفي إشعار فيه تشغيل ووقف وتقديم وترجيع.
class JrAudioHandler extends BaseAudioHandler with SeekHandler {
  JrAudioHandler() {
    player.playbackEventStream.listen(
      _broadcastState,
      onError: (Object e, StackTrace st) {},
    );
    player.processingStateStream.listen((ProcessingState st) {
      if (st == ProcessingState.completed) {
        PlayerEngine.instance.handleAudioCompleted();
      }
    });
  }

  final AudioPlayer player = AudioPlayer();

  static AudioProcessingState _map(ProcessingState s) {
    if (s == ProcessingState.loading) return AudioProcessingState.loading;
    if (s == ProcessingState.buffering) return AudioProcessingState.buffering;
    if (s == ProcessingState.ready) return AudioProcessingState.ready;
    if (s == ProcessingState.completed) return AudioProcessingState.completed;
    return AudioProcessingState.idle;
  }

  void _broadcastState(PlaybackEvent event) {
    final bool playing = player.playing;
    playbackState.add(
      playbackState.value.copyWith(
        controls: <MediaControl>[
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: const <MediaAction>{MediaAction.seek},
        androidCompactActionIndices: const <int>[0, 1, 2],
        processingState: _map(player.processingState),
        playing: playing,
        updatePosition: player.position,
        bufferedPosition: player.bufferedPosition,
        speed: player.speed,
      ),
    );
  }

  Future<void> loadTrack(String path, String title, int startAtMs,
      {bool isUri = false}) async {
    mediaItem.add(
      audio.MediaItem(
        id: path,
        title: title,
        album: 'Video JR',
        displayTitle: title,
      ),
    );
    await player.setAudioSource(
      isUri ? AudioSource.uri(Uri.parse(path)) : AudioSource.file(path),
      initialPosition: Duration(milliseconds: startAtMs),
    );
  }

  @override
  Future<void> play() => player.play();

  @override
  Future<void> pause() => player.pause();

  @override
  Future<void> seek(Duration position) => player.seek(position);

  @override
  Future<void> stop() async {
    await player.stop();
    await super.stop();
  }

  @override
  Future<void> skipToNext() async {
    await PlayerEngine.instance.next();
  }

  @override
  Future<void> skipToPrevious() async {
    await PlayerEngine.instance.previous();
  }
}

class PlayerEngine extends ChangeNotifier {
  PlayerEngine._();
  static final PlayerEngine instance = PlayerEngine._();

  JrAudioHandler? _handler;
  AudioPlayer? _fallback;

  VideoPlayerController? _c;
  Timer? _ticker;
  int _lastSavedSec = -1;
  bool _finished = false;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration?>? _durSub;
  StreamSubscription<PlayerState>? _stateSub;

  MediaItem? current;
  List<MediaItem> queue = <MediaItem>[];
  int index = -1;
  bool isPlaying = false;
  bool isBuffering = false;
  Duration position = Duration.zero;
  Duration duration = Duration.zero;
  double speed = 1.0;
  int repeatMode = 0; // 0 بدون، 1 تكرار واحد، 2 تكرار الكل
  bool shuffle = false;
  double volume = 1.0;
  String? error;

  /// التطبيق في الخلفية؟ بنشغّل صوت الفيديو من خدمة التشغيل وقتها.
  static bool _appInBackground = false;

  /// الفيديو الحالي شغال صوته بس من خدمة التشغيل (الشاشة مقفولة/التطبيق في الخلفية).
  bool _videoAudioOnly = false;

  VideoPlayerController? get controller => _c;

  AudioPlayer get _player => _handler?.player ?? (_fallback ??= AudioPlayer());

  bool get _isAudio =>
      _videoAudioOnly || (current != null && !current!.isVideo);

  void attachHandler(JrAudioHandler h) {
    _handler = h;
  }

  String get repeatLabel {
    switch (repeatMode) {
      case 1:
        return 'تكرار الملف';
      case 2:
        return 'تكرار الكل';
      default:
        return 'بدون تكرار';
    }
  }

  Future<void> open(
    MediaItem item, {
    List<MediaItem>? queueItems,
    int startAtMs = 0,
  }) async {
    if (queueItems != null) {
      queue = List<MediaItem>.from(queueItems);
      index = queue.indexWhere((MediaItem e) => e.path == item.path);
      if (index < 0) {
        queue.insert(0, item);
        index = 0;
      }
    } else {
      queue = <MediaItem>[item];
      index = 0;
    }
    current = item;
    error = null;
    _finished = false;
    position = Duration.zero;
    duration = Duration(milliseconds: item.durationMs);
    // فيديو والتطبيق في الخلفية؟ صوته بيتشغّل من خدمة التشغيل
    // بدل ما نفتح شاشة فيديو مش هتتشاف.
    _videoAudioOnly = item.isVideo &&
        _appInBackground &&
        Store.instance.backgroundAudio;
    notifyListeners();

    await _disposeController();

    if (item.isVideo && !_videoAudioOnly) {
      await _openVideo(item, startAtMs);
    } else {
      await _openAudio(item, startAtMs);
    }
    await Store.instance.setLastPath(item.path);
    await Store.instance.pushHistory(item.path);
    notifyListeners();
  }

  /// فتح ملف جاي من برّه التطبيق (مدير الملفات).
  /// لو النوع مش معروف، بيجرب يشغّله فيديو الأول وبعدين صوت.
  Future<MediaItem> openExternal(MediaItem item) async {
    await open(item);
    if (item.kindUnknown && error != null) {
      final MediaItem asAudio = MediaItem(
        path: item.path,
        name: item.name,
        isVideo: false,
        size: item.size,
        modified: item.modified,
        durationMs: item.durationMs,
      );
      await open(asAudio);
      return asAudio;
    }
    return item;
  }

  /// الشاشة اتقفلت أو التطبيق راح للخلفية: الفيديو بيسيب الشاشة
  /// وصوته بيكمل من خدمة التشغيل، فالإشعار وزراراته بيفضلوا شغالين.
  Future<void> onAppPaused() async {
    _appInBackground = true;
    if (!Store.instance.backgroundAudio) {
      if (isPlaying) await pause();
      return;
    }
    final MediaItem? cur = current;
    if (cur == null || !cur.isVideo || _videoAudioOnly) return;
    if (!isPlaying) return;
    final int posMs = position.inMilliseconds;
    _videoAudioOnly = true;
    await _disposeController();
    await _openAudio(cur, posMs);
    notifyListeners();
  }

  /// رجع للتطبيق: الفيديو بيفتح تاني من نفس اللحظة اللي الصوت واقف عندها.
  Future<void> onAppResumed() async {
    _appInBackground = false;
    if (!_videoAudioOnly) return;
    final MediaItem? cur = current;
    _videoAudioOnly = false;
    if (cur == null) return;
    final int posMs = position.inMilliseconds;
    final bool wasPlaying = isPlaying;
    await _stopAudio();
    await _openVideo(cur, posMs);
    if (!wasPlaying) await pause();
    notifyListeners();
  }

  Future<void> _stopAudio() async {
    _posSub?.cancel();
    _posSub = null;
    _durSub?.cancel();
    _durSub = null;
    _stateSub?.cancel();
    _stateSub = null;
    try {
      if (_handler != null) {
        await _handler!.stop();
      } else {
        await _player.stop();
      }
    } catch (_) {}
    isPlaying = false;
  }

  Future<void> _openVideo(MediaItem item, int startAtMs) async {
    try {
      final VideoPlayerController c = item.isContentUri
          ? VideoPlayerController.contentUri(Uri.parse(item.path))
          : VideoPlayerController.file(File(item.path));
      _c = c;
      await c.initialize();
      await c.setPlaybackSpeed(speed);
      await c.setVolume(volume);
      await c.setLooping(repeatMode == 1);
      if (startAtMs > 0) {
        await c.seekTo(Duration(milliseconds: startAtMs));
      }
      c.addListener(_onControllerTick);
      duration = c.value.duration;
      item.durationMs = duration.inMilliseconds;
      await c.play();
      isPlaying = true;
      _startTicker();
    } catch (e) {
      error = 'مش قادر يشغّل الملف ده';
      isPlaying = false;
      _c = null;
    }
  }

  Future<void> _openAudio(MediaItem item, int startAtMs) async {
    try {
      final AudioPlayer ap = _player;
      _posSub?.cancel();
      _durSub?.cancel();
      _stateSub?.cancel();
      _posSub = ap.positionStream.listen((Duration d) {
        position = d;
        notifyListeners();
      });
      _durSub = ap.durationStream.listen((Duration? d) {
        if (d != null && d.inMilliseconds > 0) {
          duration = d;
          item.durationMs = d.inMilliseconds;
          notifyListeners();
        }
      });
      _stateSub = ap.playerStateStream.listen((PlayerState s) {
        isPlaying = s.playing;
        isBuffering = s.processingState == ProcessingState.loading ||
            s.processingState == ProcessingState.buffering;
        notifyListeners();
      });
      await ap.setSpeed(speed);
      await ap.setVolume(volume);
      await ap.setLoopMode(
        repeatMode == 1 ? LoopMode.one : LoopMode.off,
      );
      if (_handler != null) {
        await _handler!.loadTrack(item.path, item.name, startAtMs,
            isUri: item.isContentUri);
      } else {
        await ap.setAudioSource(
          item.isContentUri
              ? AudioSource.uri(Uri.parse(item.path))
              : AudioSource.file(item.path),
          initialPosition: Duration(milliseconds: startAtMs),
        );
      }
      final Duration? d = ap.duration;
      if (d != null && d.inMilliseconds > 0) {
        duration = d;
        item.durationMs = d.inMilliseconds;
      }
      await ap.play();
      isPlaying = true;
      _startTicker();
    } catch (e) {
      error = 'مش قادر يشغّل الملف ده';
      isPlaying = false;
    }
  }

  void handleAudioCompleted() {
    _handleFinished();
  }

  void _onControllerTick() {
    final VideoPlayerController? c = _c;
    if (c == null) return;
    final VideoPlayerValue v = c.value;
    position = v.position;
    if (v.duration.inMilliseconds > 0) duration = v.duration;
    isBuffering = v.isBuffering;
    isPlaying = v.isPlaying;
    if (v.hasError) {
      error = 'حصل خطأ في التشغيل';
    }
    notifyListeners();
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 500), (Timer t) {
      final MediaItem? cur = current;
      if (cur == null) return;
      if (!_isAudio) {
        final VideoPlayerController? c = _c;
        if (c == null) return;
        position = c.value.position;
      }
      final int sec = position.inSeconds;
      if (sec != _lastSavedSec && sec % 5 == 0) {
        _lastSavedSec = sec;
        Store.instance.savePosition(cur.path, position.inMilliseconds);
      }
      if (duration.inMilliseconds > 0 &&
          position.inMilliseconds >= duration.inMilliseconds - 400 &&
          position.inMilliseconds > 1000) {
        _handleFinished();
      }
    });
  }

  Future<void> _handleFinished() async {
    if (_finished) return;
    _finished = true;
    if (current != null) {
      await Store.instance.clearPosition(current!.path);
    }
    if (repeatMode == 1) {
      await seekTo(Duration.zero);
      await resume();
      return;
    }
    if (Store.instance.autoNext) {
      await next(auto: true);
    } else {
      await pause();
    }
  }

  Future<void> togglePlay() async {
    if (_isAudio) {
      final AudioPlayer ap = _player;
      if (ap.playing) {
        await ap.pause();
        isPlaying = false;
      } else {
        await ap.play();
        isPlaying = true;
      }
      notifyListeners();
      return;
    }
    final VideoPlayerController? c = _c;
    if (c == null) return;
    if (c.value.isPlaying) {
      await c.pause();
      isPlaying = false;
    } else {
      await c.play();
      isPlaying = true;
    }
    notifyListeners();
  }

  Future<void> pause() async {
    if (_isAudio) {
      await _player.pause();
      isPlaying = false;
      notifyListeners();
      return;
    }
    final VideoPlayerController? c = _c;
    if (c == null) return;
    await c.pause();
    isPlaying = false;
    notifyListeners();
  }

  Future<void> resume() async {
    if (_isAudio) {
      await _player.play();
      isPlaying = true;
      notifyListeners();
      return;
    }
    final VideoPlayerController? c = _c;
    if (c == null) return;
    await c.play();
    isPlaying = true;
    _finished = false;
    notifyListeners();
  }

  Future<void> seekTo(Duration d) async {
    Duration target = d;
    if (target < Duration.zero) target = Duration.zero;
    if (duration.inMilliseconds > 0 &&
        target.inMilliseconds > duration.inMilliseconds) {
      target = duration;
    }
    if (_isAudio) {
      await _player.seek(target);
      position = target;
      notifyListeners();
      return;
    }
    final VideoPlayerController? c = _c;
    if (c == null) return;
    await c.seekTo(target);
    position = target;
    if (duration.inMilliseconds > 0 &&
        target.inMilliseconds < duration.inMilliseconds - 800) {
      _finished = false;
    }
    notifyListeners();
  }

  Future<void> skip(int seconds) async {
    await seekTo(position + Duration(seconds: seconds));
  }

  Future<void> setSpeed(double v) async {
    speed = v;
    if (_isAudio) {
      await _player.setSpeed(v);
    } else {
      await _c?.setPlaybackSpeed(v);
    }
    await Store.instance.setSpeed(v);
    notifyListeners();
  }

  Future<void> setVolume(double v) async {
    volume = v.clamp(0.0, 1.0).toDouble();
    if (_isAudio) {
      await _player.setVolume(volume);
    } else {
      await _c?.setVolume(volume);
    }
    notifyListeners();
  }

  Future<void> cycleRepeat() async {
    repeatMode = (repeatMode + 1) % 3;
    await _c?.setLooping(repeatMode == 1);
    if (_isAudio) {
      await _player.setLoopMode(repeatMode == 1 ? LoopMode.one : LoopMode.off);
    }
    notifyListeners();
  }

  void toggleShuffle() {
    shuffle = !shuffle;
    notifyListeners();
  }

  Future<void> next({bool auto = false}) async {
    if (queue.isEmpty || current == null) return;
    int target;
    if (shuffle && queue.length > 1) {
      target = index;
      while (target == index) {
        target = math.Random().nextInt(queue.length);
      }
    } else {
      target = index + 1;
      if (target >= queue.length) {
        if (repeatMode == 2 || !auto) {
          target = 0;
        } else {
          return;
        }
      }
    }
    await open(queue[target], queueItems: queue);
  }

  Future<void> previous() async {
    if (queue.isEmpty || current == null) return;
    int target = index - 1;
    if (target < 0) target = queue.length - 1;
    await open(queue[target], queueItems: queue);
  }

  Future<void> stopAndClear() async {
    final MediaItem? cur = current;
    if (cur != null) {
      await Store.instance.savePosition(cur.path, position.inMilliseconds);
    }
    await _disposeController();
    current = null;
    queue = <MediaItem>[];
    index = -1;
    isPlaying = false;
    position = Duration.zero;
    duration = Duration.zero;
    notifyListeners();
  }

  Future<void> _disposeController() async {
    _ticker?.cancel();
    _ticker = null;
    _posSub?.cancel();
    _posSub = null;
    _durSub?.cancel();
    _durSub = null;
    _stateSub?.cancel();
    _stateSub = null;
    final VideoPlayerController? c = _c;
    _c = null;
    if (c != null) {
      c.removeListener(_onControllerTick);
      try {
        await c.pause();
      } catch (_) {}
      await c.dispose();
    }
    try {
      await _player.pause();
    } catch (_) {}
  }

  @override
  void dispose() {
    _disposeController();
    super.dispose();
  }
}

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final TextEditingController _search = TextEditingController();
  List<MediaItem> _all = <MediaItem>[];
  bool _loading = true;
  String? _permMsg;
  String _query = '';
  bool _favOnly = false;
  bool _hideSmall = false;
  int _sortMode = 0;
  MediaItem? _last;

  @override
  void initState() {
    super.initState();
    _sortMode = Store.instance.sortMode;
    _hideSmall = Store.instance.hideSmall;
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _permMsg = null;
    });
    final String? msg = await MediaScanner.ensurePermission();
    if (msg != null) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _permMsg = msg;
      });
      return;
    }
    final List<MediaItem> items = await MediaScanner.scan();
    DurationProbe.warm(items);
    final String? lastPath = Store.instance.lastPath;
    MediaItem? last;
    if (lastPath != null) {
      for (final MediaItem it in items) {
        if (it.path == lastPath) {
          last = it;
          break;
        }
      }
    }
    if (!mounted) return;
    MediaIndex.all.value = items;
    setState(() {
      _all = items;
      _last = last;
      _loading = false;
    });
  }

  List<MediaItem> get _visible {
    List<MediaItem> l = _all;
    if (_favOnly) {
      final Set<String> favs = Store.instance.favourites.toSet();
      l = l.where((MediaItem e) => favs.contains(e.path)).toList();
    }
    if (_hideSmall) {
      final int limit = Store.instance.smallLimitKb * 1024;
      l = l.where((MediaItem e) => e.size >= limit).toList();
    }
    if (_query.trim().isNotEmpty) {
      final String q = _query.trim().toLowerCase();
      l = l
          .where((MediaItem e) => e.name.toLowerCase().contains(q))
          .toList();
    }
    return applySort(l, _sortMode);
  }

  void _openItem(MediaItem item) {
    final List<MediaItem> q = _visible;
    final int saved = Store.instance.positionOf(item.path);
    if (saved > 5000 && Store.instance.autoResume) {
      showModalBottomSheet<void>(
        context: context,
        backgroundColor: C.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        builder: (BuildContext ctx) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const GoldRule(width: 60),
                  const SizedBox(height: 12),
                  Text(item.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text('وقفت عند ${fmtDuration(Duration(milliseconds: saved))}',
                      style: const TextStyle(fontSize: 13, color: C.goldLight)),
                  const SizedBox(height: 18),
                  _PillButton(
                    label: 'كمّل من حيث وقفت',
                    filled: true,
                    icon: Icons.play_arrow_rounded,
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _start(item, q, saved);
                    },
                  ),
                  const SizedBox(height: 10),
                  _PillButton(
                    label: 'من البداية',
                    filled: false,
                    icon: Icons.restart_alt_rounded,
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _start(item, q, 0);
                    },
                  ),
                ],
              ),
            ),
          );
        },
      );
      return;
    }
    _start(item, q, 0);
  }

  void _start(MediaItem item, List<MediaItem> q, int atMs) {
    PlayerEngine.instance.open(item, queueItems: q, startAtMs: atMs);
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (BuildContext ctx) {
        return PlayerScreen(item: item);
      }),
    );
  }

  Future<void> _openStorage() async {
    final MediaItem? picked = await Navigator.of(context).push<MediaItem>(
      MaterialPageRoute<MediaItem>(
        builder: (BuildContext ctx) => const StorageBrowserScreen(),
      ),
    );
    if (picked == null || !mounted) return;
    _openItem(picked);
  }

  Future<void> _actions(MediaItem item) async {
    await showMediaActions(
      context: context,
      item: item,
      onPlay: () => _openItem(item),
      onChanged: () {
        if (mounted) _load();
      },
    );
  }

  Future<void> _showSort() async {
    final int? pick = await showModalBottomSheet<int>(
      context: context,
      builder: (BuildContext ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: List<Widget>.generate(sortLabels.length, (int i) {
              final bool active = i == _sortMode;
              return ListTile(
                title: Text(sortLabels[i],
                    style: TextStyle(
                        color: active ? C.gold : C.text,
                        fontWeight:
                            active ? FontWeight.w700 : FontWeight.w500)),
                trailing: active
                    ? const Icon(Icons.check_rounded, color: C.gold)
                    : null,
                onTap: () => Navigator.of(ctx).pop(i),
              );
            }),
          ),
        );
      },
    );
    if (pick == null) return;
    setState(() => _sortMode = pick);
    await Store.instance.setSortMode(pick);
  }

  @override
  Widget build(BuildContext context) {
    final List<MediaItem> items = _visible;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: JRBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: <Widget>[
              _header(),
              _searchBar(),
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: <Widget>[
                    _Chip(
                      label: 'المفضلة',
                      active: _favOnly,
                      onTap: () => setState(() => _favOnly = !_favOnly),
                    ),
                    const SizedBox(width: 8),
                    _Chip(
                      label: 'استبعاد الصغير',
                      active: _hideSmall,
                      onTap: () {
                        setState(() => _hideSmall = !_hideSmall);
                        Store.instance.setHideSmall(_hideSmall);
                      },
                    ),
                    const SizedBox(width: 8),
                    _Chip(
                      label: sortLabels[_sortMode],
                      active: false,
                      onTap: _showSort,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(child: _buildBody(items)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Row(
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              gradient: C.goldGrad,
              boxShadow: const <BoxShadow>[C.goldGlow],
            ),
            child: const Center(
              child: Text('JR',
                  style: TextStyle(
                      color: C.bg,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const GoldText('مكتبتي', size: 20),
                const SizedBox(height: 2),
                Text('${_all.length} ملف فيديو وصوت على الجهاز',
                    style: const TextStyle(fontSize: 11, color: C.muted)),
              ],
            ),
          ),
          _GoldIconButton(
            icon: Icons.folder_open_rounded,
            onTap: _openStorage,
          ),
          const SizedBox(width: 8),
          _GoldIconButton(
            icon: Icons.refresh_rounded,
            onTap: _loading ? null : _load,
          ),
        ],
      ),
    );
  }

  Widget _searchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Container(
        height: 52,
        decoration: BoxDecoration(
          gradient: C.cardGrad,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: C.gold.withValues(alpha: 0.40), width: 1.2),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: C.gold.withValues(alpha: 0.10),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: <Widget>[
            const SizedBox(width: 14),
            const Icon(Icons.search_rounded, color: C.gold, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _search,
                onChanged: (String v) => setState(() => _query = v),
                textInputAction: TextInputAction.search,
                style: const TextStyle(fontSize: 14),
                decoration: const InputDecoration(
                  hintText: 'دوّر على فيديو أو أغنية...',
                  hintStyle: TextStyle(color: C.muted, fontSize: 13),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            if (_query.isNotEmpty)
              IconButton(
                onPressed: () {
                  _search.clear();
                  setState(() => _query = '');
                },
                icon: const Icon(Icons.close_rounded, size: 18, color: C.muted),
              )
            else
              const SizedBox(width: 10),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(List<MediaItem> items) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: C.gold, strokeWidth: 2.5),
      );
    }
    if (_permMsg != null) {
      return _PermissionView(
        blocked: _permMsg == 'blocked',
        onRetry: _load,
      );
    }
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 86,
                height: 86,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: C.goldGrad,
                  boxShadow: const <BoxShadow>[C.goldGlow],
                ),
                child: const Icon(Icons.folder_open_rounded,
                    size: 40, color: C.bg),
              ),
              const SizedBox(height: 16),
              const Text('مفيش ملفات mp4 أو mp3 هنا',
                  style:
                      TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(
                _favOnly
                    ? 'جرّب تشيل فلتر المفضلة'
                    : 'افتح التخزين الداخلي وشوف مجلدات الفيديو والصوت',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 12.5, color: C.muted, height: 1.6),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: 200,
                child: _PillButton(
                  label: 'التخزين الداخلي',
                  filled: true,
                  icon: Icons.folder_rounded,
                  onTap: _openStorage,
                ),
              ),
            ],
          ),
        ),
      );
    }
    final bool withResume = _last != null && _query.isEmpty;
    return RefreshIndicator(
      color: C.gold,
      backgroundColor: C.surface,
      onRefresh: _load,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: <Widget>[
          if (withResume)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: _ResumeCard(
                  item: _last!,
                  onTap: () => _openItem(_last!),
                ),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 26),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.70,
              ),
              delegate: SliverChildBuilderDelegate(
                (BuildContext ctx, int i) {
                  final MediaItem item = items[i];
                  return MediaCard(
                    item: item,
                    onTap: () => _openItem(item),
                    onMenu: () => _actions(item),
                    favourite: Store.instance.favourites.contains(item.path),
                    savedMs: Store.instance.positionOf(item.path),
                  );
                },
                childCount: items.length,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================ عناصر مشتركة ============================

bool _notifyAsked = false;

/// أندرويد 13+ محتاج إذن إشعارات، ومن غيره شريط التحكم
/// في التشغيل مش هيظهر برّه التطبيق.
Future<void> askNotifyPermission(BuildContext context) async {
  if (!Platform.isAndroid || _notifyAsked) return;
  _notifyAsked = true;
  try {
    PermissionStatus st = await Permission.notification.status;
    if (st.isGranted || st.isLimited) return;
    st = await Permission.notification.request();
    if (st.isGranted || st.isLimited) return;
    if (!context.mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(
        content: Text(
          'من غير إذن الإشعارات مش هيظهر شريط التحكم في التشغيل برّه التطبيق. '
          'تقدر تفتحه من إعدادات التطبيق في أي وقت.',
        ),
        duration: Duration(seconds: 5),
      ),
    );
  } catch (_) {}
}

/// بيقصّر أي رسالة خطأ لسطر واحد قصير ينفع يتعرض للمستخدم.
String jrShort(Object e) {
  String s = e.toString().replaceAll('\n', ' ').trim();
  if (s.length > 90) s = s.substring(0, 90);
  return s;
}

void jrToast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}

class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.label,
    required this.onTap,
    this.filled = false,
    this.icon,
  });

  final String label;
  final VoidCallback onTap;
  final bool filled;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final Color fg = filled ? C.bg : C.gold;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(30),
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: onTap,
        child: Container(
          height: 48,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            gradient: filled ? C.goldGrad : null,
            color: filled ? null : Colors.transparent,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: filled ? Colors.transparent : C.gold.withValues(alpha: 0.5),
              width: 1.2,
            ),
            boxShadow: filled ? const <BoxShadow>[C.goldGlow] : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (icon != null) ...<Widget>[
                Icon(icon, size: 18, color: fg),
                const SizedBox(width: 8),
              ],
              Text(label,
                  style: TextStyle(
                      color: fg, fontSize: 14, fontWeight: FontWeight.w800)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          gradient: active ? C.goldGrad : C.cardGrad,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
            color: active ? Colors.transparent : C.gold.withValues(alpha: 0.22),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: active ? C.bg : C.goldLight,
          ),
        ),
      ),
    );
  }
}

class _PermissionView extends StatelessWidget {
  const _PermissionView({required this.blocked, required this.onRetry});
  final bool blocked;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 74,
              height: 74,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: C.goldGrad,
                boxShadow: const <BoxShadow>[C.goldGlow],
              ),
              child: const Icon(Icons.lock_outline_rounded,
                  size: 34, color: C.bg),
            ),
            const SizedBox(height: 16),
            const Text('محتاج إذن الملفات',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(
              blocked
                  ? 'الإذن مرفوض. افتح إعدادات التطبيق وفعّل «الصور والفيديو» و«الصوت»، وبعدها ارجع هنا.'
                  : 'عشان التطبيق يلاقي الفيديوهات والأغاني على الموبايل.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: C.muted, height: 1.6),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 200,
              child: _PillButton(
                label: blocked ? 'افتح الإعدادات' : 'اسمح بالوصول',
                filled: true,
                onTap: () {
                  if (blocked) {
                    openAppSettings();
                  } else {
                    onRetry();
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResumeCard extends StatelessWidget {
  const _ResumeCard({required this.item, required this.onTap});
  final MediaItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final int saved = Store.instance.positionOf(item.path);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              colors: <Color>[Color(0xFF2C2110), Color(0xFF0D0B08)],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            border: Border.all(color: C.gold.withValues(alpha: 0.45)),
          ),
          child: Row(
            children: <Widget>[
              CoverBox(item: item, size: 54),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text('كمّل اللي بدأته',
                        style: TextStyle(
                            fontSize: 11,
                            color: C.gold,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Text(
                      saved > 0
                          ? 'وقفت عند ${fmtDuration(Duration(milliseconds: saved))}'
                          : 'لسه ما بدأتش',
                      style: const TextStyle(fontSize: 11.5, color: C.muted),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.play_circle_fill_rounded,
                  size: 40, color: C.gold),
            ],
          ),
        ),
      ),
    );
  }
}

// ==================== صور الغلاف من الفيديو ====================

/// بياخد فريم من أول خمس ثواني من الفيديو، يخزنه في كاش التطبيق،
/// ويرجّعه من الكاش في المرات الجاية من غير ما يعيد التوليد.
class ThumbCache {
  ThumbCache._();

  /// الفريم المستهدف: خمس ثواني من أول الفيديو.
  static const int frameMs = 5000;

  static final Map<String, String?> _done = <String, String?>{};
  static final Map<String, Future<String?>> _running =
      <String, Future<String?>>{};

  /// طابور واحد: صورة واحدة بتتولد في المرة عشان المكتبة تفضل سلسة.
  static Future<void> _queue = Future<void>.value();

  static Directory? _dir;

  static String keyOf(MediaItem item) {
    final String seed =
        '${item.path}|${item.size}|${item.modified.millisecondsSinceEpoch}';
    int h = 0x811C9DC5;
    for (final int c in seed.codeUnits) {
      h ^= c;
      h = (h * 0x01000193) & 0xFFFFFFFF;
    }
    return h.toRadixString(16).padLeft(8, '0');
  }

  /// المسار لو الصورة اتولدت قبل كده في نفس تشغيل التطبيق.
  static String? cached(MediaItem item) => _done[keyOf(item)];

  /// بيرجع مسار صورة الغلاف، أو null لو مش ممكن نعملها.
  static Future<String?> of(MediaItem item) {
    if (!item.isVideo || item.isContentUri) {
      return Future<String?>.value(null);
    }
    final String key = keyOf(item);
    if (_done.containsKey(key)) return Future<String?>.value(_done[key]);
    final Future<String?>? running = _running[key];
    if (running != null) return running;
    final Future<String?> job = _enqueue(() => _build(item, key));
    _running[key] = job;
    return job;
  }

  static Future<String?> _enqueue(Future<String?> Function() job) {
    final Future<String?> result = _queue.then((_) => job());
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  static Future<Directory> _cacheDir() async {
    final Directory? known = _dir;
    if (known != null) return known;
    final Directory d = Directory('${Directory.systemTemp.path}/jr_thumbs');
    try {
      if (!await d.exists()) await d.create(recursive: true);
    } catch (_) {}
    _dir = d;
    return d;
  }

  static Future<String?> _build(MediaItem item, String key) async {
    final Directory dir = await _cacheDir();
    final String target = '${dir.path}/$key.jpg';
    try {
      final File old = File(target);
      if (await old.exists() && await old.length() > 256) {
        _done[key] = target;
        return target;
      }
    } catch (_) {}

    // خمس ثواني هي المطلوب، ولو الفيديو أقصر بنجيب من نصه،
    // وبعدين فريم أول ثانية، وأخيرًا أول فريم في الفيديو.
    final int wanted = item.durationMs > 1500
        ? (item.durationMs ~/ 2 < frameMs ? item.durationMs ~/ 2 : frameMs)
        : frameMs;
    final List<int> tries = <int>[wanted, 1000, 0];
    for (final int ms in tries) {
      try {
        final String? out = await VideoThumbnail.thumbnailFile(
          video: item.path,
          thumbnailPath: dir.path,
          imageFormat: ImageFormat.JPEG,
          maxWidth: 512,
          quality: 72,
          timeMs: ms,
        );
        if (out == null || out.isEmpty) continue;
        final File made = File(out);
        if (!await made.exists()) continue;
        if (made.path == target) {
          _done[key] = target;
          return target;
        }
        try {
          await made.copy(target);
          try {
            await made.delete();
          } catch (_) {}
          _done[key] = target;
          return target;
        } catch (_) {
          _done[key] = made.path;
          return made.path;
        }
      } catch (_) {
        continue;
      }
    }
    _done[key] = null;
    return null;
  }
}

// ==================== قراءة مدة الملفات ====================

/// بيقرا مدة كل ملف مرة واحدة، بيحفظها، ويرجّعها بعد كده من الذاكرة
/// أو من التخزين، عشان الكروت تبقى فيها المدة بدل ما تفضل فاضية.
class DurationProbe {
  DurationProbe._();

  static final Map<String, int> _mem = <String, int>{};
  static final Set<String> _tried = <String>{};
  static final Map<String, int> _pending = <String, int>{};
  static Timer? _flush;
  static bool _hydrated = false;

  /// طابور واحد: ملف واحد بيتقرا في المرة عشان التشغيل ميتعبش.
  static Future<void> _queue = Future<void>.value();

  static void _hydrateOnce() {
    if (_hydrated) return;
    if (Store.instance.prefs == null) return;
    _hydrated = true;
    _mem.addAll(Store.instance.durations());
  }

  static Future<int> of(MediaItem item) {
    _hydrateOnce();
    if (item.durationMs > 0) return Future<int>.value(item.durationMs);
    final int? saved = _mem[item.path];
    if (saved != null && saved > 0) {
      item.durationMs = saved;
      return Future<int>.value(saved);
    }
    if (item.isContentUri || _tried.contains(item.path)) {
      return Future<int>.value(0);
    }
    _tried.add(item.path);
    final Future<int> job = _enqueue(() => _probe(item));
    return job;
  }

  /// بيبدأ قراءة أول مجموعة ملفات في الخلفية بعد المسح.
  static void warm(List<MediaItem> items) {
    int started = 0;
    for (final MediaItem it in items) {
      if (started >= 40) break;
      if (it.durationMs > 0) continue;
      started++;
      of(it);
    }
  }

  static Future<int> _enqueue(Future<int> Function() job) {
    final Future<int> result = _queue.then((_) => job());
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  static Future<int> _probe(MediaItem item) async {
    // لو في حاجة شغالة بنستنى شوية، عشان ما نعملش تعارض مع المشغل.
    int waited = 0;
    while (PlayerEngine.instance.isPlaying && waited < 8000) {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      waited += 400;
    }
    if (PlayerEngine.instance.isPlaying) {
      _tried.remove(item.path);
      return 0;
    }
    int ms = 0;
    try {
      if (item.isVideo) {
        final VideoPlayerController c =
            VideoPlayerController.file(File(item.path));
        try {
          await c.initialize().timeout(const Duration(seconds: 10));
          ms = c.value.duration.inMilliseconds;
        } finally {
          try {
            await c.dispose();
          } catch (_) {}
        }
      } else {
        final AudioPlayer ap = AudioPlayer();
        try {
          await ap.setFilePath(item.path).timeout(const Duration(seconds: 10));
          ms = ap.duration?.inMilliseconds ?? 0;
        } finally {
          try {
            await ap.dispose();
          } catch (_) {}
        }
      }
    } catch (_) {
      ms = 0;
    }
    if (ms > 0) {
      _mem[item.path] = ms;
      item.durationMs = ms;
      _pending[item.path] = ms;
      _flush?.cancel();
      _flush = Timer(const Duration(seconds: 2), () {
        final Map<String, int> batch = Map<String, int>.from(_pending);
        _pending.clear();
        if (batch.isNotEmpty) Store.instance.saveDurations(batch);
      });
    }
    return ms;
  }
}

/// بيعرض صورة الغلاف لو موجودة، ولو لسه بتتولد أو مش موجودة
/// بيعرض placeholder من غير ما يعطّل الواجهة.
class ThumbView extends StatefulWidget {
  const ThumbView({super.key, required this.item, this.placeholder});
  final MediaItem item;
  final Widget? placeholder;

  @override
  State<ThumbView> createState() => _ThumbViewState();
}

class _ThumbViewState extends State<ThumbView> {
  String? _path;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ThumbView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.path != widget.item.path) {
      _path = null;
      _load();
    }
  }

  void _load() {
    if (!widget.item.isVideo) return;
    final String? known = ThumbCache.cached(widget.item);
    if (known != null) {
      _path = known;
      return;
    }
    ThumbCache.of(widget.item).then((String? p) {
      if (!mounted || p == null) return;
      setState(() => _path = p);
    }).catchError((Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    final String? p = _path;
    final Widget fallback = widget.placeholder ?? const SizedBox.shrink();
    if (p == null || p.isEmpty) return fallback;
    return Image.file(
      File(p),
      fit: BoxFit.cover,
      gaplessPlayback: true,
      cacheWidth: 512,
      errorBuilder: (BuildContext ctx, Object err, StackTrace? st) => fallback,
    );
  }
}

class MediaCard extends StatelessWidget {
  const MediaCard({
    super.key,
    required this.item,
    required this.onTap,
    required this.onMenu,
    required this.favourite,
    required this.savedMs,
  });

  final MediaItem item;
  final VoidCallback onTap;
  final VoidCallback onMenu;
  final bool favourite;
  final int savedMs;

  @override
  Widget build(BuildContext context) {
    final int dur = item.durationMs;
    final double prog = (savedMs > 0 && dur > 0)
        ? (savedMs / dur).clamp(0.0, 1.0).toDouble()
        : 0.0;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            gradient: C.cardGrad,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: C.gold.withValues(alpha: favourite ? 0.65 : 0.22),
              width: favourite ? 1.4 : 1.0,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.45),
                blurRadius: 14,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AspectRatio(
                aspectRatio: 1.45,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(21)),
                    gradient: item.isVideo
                        ? C.goldGrad
                        : const LinearGradient(
                            colors: <Color>[
                              Color(0xFF7A5510),
                              C.gold,
                              C.goldLight,
                            ],
                            begin: Alignment.bottomRight,
                            end: Alignment.topLeft,
                          ),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      Positioned.fill(
                        child: ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(21)),
                          child: ThumbView(
                            item: item,
                            placeholder: Center(
                              child: Icon(
                                item.isVideo
                                    ? Icons.movie_creation_rounded
                                    : Icons.graphic_eq_rounded,
                                size: 52,
                                color: C.bg.withValues(alpha: 0.85),
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (item.isVideo)
                        const IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: <Color>[
                                  Color(0x00000000),
                                  Color(0x73000000),
                                ],
                                stops: <double>[0.5, 1.0],
                              ),
                            ),
                          ),
                        ),
                      Positioned(
                        top: 6,
                        left: 6,
                        child: _MiniRound(
                          icon: Icons.more_vert_rounded,
                          onTap: onMenu,
                        ),
                      ),
                      if (favourite)
                        const Positioned(
                          top: 9,
                          right: 9,
                          child: Icon(Icons.favorite_rounded,
                              size: 16, color: C.bg),
                        ),
                      Positioned(
                        bottom: 7,
                        right: 8,
                        child: _DurationBadge(item: item),
                      ),
                      if (prog > 0)
                        Positioned(
                          bottom: 0,
                          left: 0,
                          right: 0,
                          child: ClipRRect(
                            borderRadius: const BorderRadius.vertical(
                                bottom: Radius.circular(0)),
                            child: LinearProgressIndicator(
                              value: prog,
                              minHeight: 3,
                              backgroundColor: Colors.transparent,
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                  C.bg),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        item.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        children: <Widget>[
                          Icon(
                            item.isVideo
                                ? Icons.videocam_rounded
                                : Icons.audiotrack_rounded,
                            size: 12,
                            color: C.gold,
                          ),
                          const SizedBox(width: 4),
                          Text(fmtSize(item.size),
                              style: const TextStyle(
                                  fontSize: 10.5, color: C.muted)),
                          const Spacer(),
                          Text(
                            item.isVideo ? 'فيديو' : 'صوت',
                            style: const TextStyle(
                                fontSize: 10.5, color: C.goldLight),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// شارة المدة: بتظهر أول ما المدة تتقرأ، وبتفضل مخفية قبل كده.
class _DurationBadge extends StatefulWidget {
  const _DurationBadge({required this.item});
  final MediaItem item;

  @override
  State<_DurationBadge> createState() => _DurationBadgeState();
}

class _DurationBadgeState extends State<_DurationBadge> {
  int _ms = 0;

  @override
  void initState() {
    super.initState();
    _ms = widget.item.durationMs;
    if (_ms <= 0) _ask();
  }

  @override
  void didUpdateWidget(_DurationBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.path != widget.item.path) {
      _ms = widget.item.durationMs;
      if (_ms <= 0) _ask();
    }
  }

  void _ask() {
    DurationProbe.of(widget.item).then((int ms) {
      if (!mounted || ms <= 0) return;
      setState(() => _ms = ms);
    }).catchError((Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    if (_ms <= 0) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: C.bg.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        fmtDuration(Duration(milliseconds: _ms)),
        style: const TextStyle(
            fontSize: 10, color: C.goldLight, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _MiniRound extends StatelessWidget {
  const _MiniRound({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: C.bg.withValues(alpha: 0.45),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Icon(icon, size: 18, color: C.goldLight),
        ),
      ),
    );
  }
}

// ============================ قوائم الإجراءات ============================

class _SheetShell extends StatelessWidget {
  const _SheetShell({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[Color(0xFF17130D), Color(0xFF0A090C)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: C.surface2)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const SizedBox(height: 10),
              const GoldRule(width: 52),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetAction extends StatelessWidget {
  const _SheetAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final Color c = danger ? C.danger : C.text;
    return ListTile(
      onTap: onTap,
      dense: true,
      leading: Icon(icon, size: 20, color: danger ? C.danger : C.gold),
      title: Text(label,
          style: TextStyle(
              fontSize: 13.5, color: c, fontWeight: FontWeight.w600)),
    );
  }
}

Future<void> showMediaActions({
  required BuildContext context,
  required MediaItem item,
  required VoidCallback onPlay,
  VoidCallback? onChanged,
}) async {
  final bool fav = Store.instance.favourites.contains(item.path);
  final String? pick = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (BuildContext ctx) {
      return _SheetShell(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
              child: Text(
                item.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
            _SheetAction(
              icon: Icons.play_arrow_rounded,
              label: 'تشغيل',
              onTap: () => Navigator.of(ctx).pop('play'),
            ),
            _SheetAction(
              icon: fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              label: fav ? 'شيله من المفضلة' : 'ضيفه للمفضلة',
              onTap: () => Navigator.of(ctx).pop('fav'),
            ),
            _SheetAction(
              icon: Icons.playlist_add_rounded,
              label: 'ضيفه لقائمة تشغيل',
              onTap: () => Navigator.of(ctx).pop('playlist'),
            ),
            _SheetAction(
              icon: Icons.drive_file_rename_outline_rounded,
              label: 'إعادة تسمية',
              onTap: () => Navigator.of(ctx).pop('rename'),
            ),
            _SheetAction(
              icon: Icons.info_outline_rounded,
              label: 'تفاصيل الملف',
              onTap: () => Navigator.of(ctx).pop('details'),
            ),
            const Divider(height: 1, color: C.surface2),
            _SheetAction(
              icon: Icons.delete_outline_rounded,
              label: 'حذف من الجهاز',
              danger: true,
              onTap: () => Navigator.of(ctx).pop('delete'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      );
    },
  );
  if (pick == null || !context.mounted) return;
  switch (pick) {
    case 'play':
      onPlay();
      return;
    case 'fav':
      await Store.instance.toggleFavourite(item.path);
      onChanged?.call();
      return;
    case 'playlist':
      await addToPlaylist(context, item.path);
      return;
    case 'rename':
      await renameMedia(context, item, onChanged);
      return;
    case 'details':
      await showDetailsDialog(context, item);
      return;
    case 'delete':
      await deleteMedia(context, item, onChanged);
      return;
  }
}

Future<String?> askName(
    BuildContext context, String title, String hint) async {
  final TextEditingController c = TextEditingController();
  final String? name = await showDialog<String>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      title: Text(title, style: const TextStyle(fontSize: 16)),
      content: TextField(
        controller: c,
        autofocus: true,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: C.muted),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('إلغاء', style: TextStyle(color: C.muted)),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(c.text.trim()),
          child: const Text('تمام',
              style: TextStyle(color: C.gold, fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );
  return name;
}

Future<void> addToPlaylist(BuildContext context, String path) async {
  final List<Playlist> lists = Store.instance.playlists();
  final String? pick = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (BuildContext ctx) {
      return _SheetShell(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 12, 18, 6),
              child: Text('ضيفه لقائمة',
                  style:
                      TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            ),
            if (lists.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                child: Text('مفيش قوائم لسه — اعمل واحدة من هنا',
                    style: TextStyle(fontSize: 12.5, color: C.muted)),
              ),
            ...lists.map((Playlist pl) => _SheetAction(
                  icon: Icons.queue_music_rounded,
                  label: pl.name,
                  onTap: () => Navigator.of(ctx).pop(pl.name),
                )),
            _SheetAction(
              icon: Icons.add_rounded,
              label: 'قائمة جديدة',
              onTap: () => Navigator.of(ctx).pop('__new__'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      );
    },
  );
  if (pick == null || !context.mounted) return;
  final List<Playlist> all = Store.instance.playlists();
  String target = pick;
  if (pick == '__new__') {
    final String? name = await askName(context, 'قائمة جديدة', 'اسم القائمة');
    if (name == null || name.isEmpty) return;
    all.add(Playlist(name: name, paths: <String>[path]));
    target = name;
  } else {
    final int i = all.indexWhere((Playlist e) => e.name == pick);
    if (i < 0) return;
    if (!all[i].paths.contains(path)) all[i].paths.add(path);
  }
  await Store.instance.savePlaylists(all);
  if (!context.mounted) return;
  jrToast(context, 'اتضاف لقائمة "$target"');
}

Future<void> renameMedia(
  BuildContext context,
  MediaItem item,
  VoidCallback? onChanged,
) async {
  final int dot = item.name.lastIndexOf('.');
  final String base = dot > 0 ? item.name.substring(0, dot) : item.name;
  final String ext = dot > 0 ? item.name.substring(dot) : '';
  final TextEditingController c = TextEditingController(text: base);
  final String? name = await showDialog<String>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      title: const Text('إعادة تسمية', style: TextStyle(fontSize: 16)),
      content: TextField(
        controller: c,
        autofocus: true,
        decoration: const InputDecoration(
          hintText: 'الاسم الجديد',
          hintStyle: TextStyle(color: C.muted),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('إلغاء', style: TextStyle(color: C.muted)),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(c.text.trim()),
          child: const Text('غيّر',
              style: TextStyle(color: C.gold, fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );
  if (name == null || name.trim().isEmpty) return;
  final int cut = item.path.lastIndexOf('/');
  final String dir = cut >= 0 ? item.path.substring(0, cut) : '';
  final String newPath = '$dir/${name.trim()}$ext';
  if (newPath == item.path) return;
  try {
    await File(item.path).rename(newPath);
    await Store.instance.migratePath(item.path, newPath);
    if (PlayerEngine.instance.current?.path == item.path) {
      await PlayerEngine.instance.stopAndClear();
    }
    onChanged?.call();
    if (context.mounted) jrToast(context, 'الاسم اتغيّر');
  } catch (_) {
    if (context.mounted) jrToast(context, 'مش قادر يغيّر الاسم');
  }
}

Future<void> deleteMedia(
  BuildContext context,
  MediaItem item,
  VoidCallback? onChanged,
) async {
  final bool? ok = await showDialog<bool>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      title: const Text('حذف الملف؟', style: TextStyle(fontSize: 16)),
      content: Text(
        'هيتحذف "${item.name}" من ذاكرة الموبايل نهائيًا، ومش هينفع نرجّعه.',
        style: const TextStyle(fontSize: 13, height: 1.6),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('إلغاء', style: TextStyle(color: C.muted)),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('احذف',
              style: TextStyle(color: C.danger, fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  try {
    final File f = File(item.path);
    if (await f.exists()) await f.delete();
    await Store.instance.forgetPath(item.path);
    if (PlayerEngine.instance.current?.path == item.path) {
      await PlayerEngine.instance.stopAndClear();
    }
    onChanged?.call();
    if (context.mounted) jrToast(context, 'اتحذف');
  } catch (_) {
    if (context.mounted) jrToast(context, 'مش قادر يمسح الملف');
  }
}

Widget detailRow(String k, String v) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(k, style: const TextStyle(fontSize: 11, color: C.muted)),
        const SizedBox(height: 2),
        Text(v, style: const TextStyle(fontSize: 13, height: 1.5)),
      ],
    ),
  );
}

Future<void> showDetailsDialog(BuildContext context, MediaItem item) async {
  int size = item.size;
  DateTime mod = item.modified;
  try {
    final FileStat st = await File(item.path).stat();
    size = st.size;
    mod = st.modified;
  } catch (_) {}
  if (!context.mounted) return;
  String two(int v) => v.toString().padLeft(2, '0');
  await showDialog<void>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      title: const Text('تفاصيل الملف', style: TextStyle(fontSize: 16)),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            detailRow('الاسم', item.name),
            detailRow('النوع', item.isVideo ? 'فيديو mp4' : 'صوت mp3'),
            detailRow('الحجم', fmtSize(size)),
            detailRow('آخر تعديل',
                '${mod.year}/${two(mod.month)}/${two(mod.day)}  ${two(mod.hour)}:${two(mod.minute)}'),
            detailRow(
                'المدة',
                item.durationMs > 0
                    ? fmtDuration(Duration(milliseconds: item.durationMs))
                    : 'لسه ما اتشغّلش'),
            detailRow('المسار', item.path),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('تمام', style: TextStyle(color: C.gold)),
        ),
      ],
    ),
  );
}

// ============================ التخزين الداخلي ============================

class StorageBrowserScreen extends StatefulWidget {
  const StorageBrowserScreen({super.key});

  @override
  State<StorageBrowserScreen> createState() => _StorageBrowserScreenState();
}

class _StorageBrowserScreenState extends State<StorageBrowserScreen> {
  String _dir = '/storage/emulated/0';
  List<FileSystemEntity> _entries = <FileSystemEntity>[];
  bool _loading = true;
  String _filter = '';
  final TextEditingController _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _boot();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _boot() async {
    for (final String cand in <String>[
      '/storage/emulated/0',
      '/sdcard',
    ]) {
      if (await Directory(cand).exists()) {
        _dir = cand;
        break;
      }
    }
    await _list();
  }

  Future<void> _list() async {
    setState(() => _loading = true);
    final List<FileSystemEntity> out = <FileSystemEntity>[];
    try {
      await for (final FileSystemEntity e
          in Directory(_dir).list(followLinks: false)) {
        if (e is Directory) {
          out.add(e);
        } else if (e is File) {
          final String low = e.path.toLowerCase();
          if (low.endsWith('.mp4') || low.endsWith('.mp3')) out.add(e);
        }
        if (out.length > 900) break;
      }
    } catch (_) {}
    out.sort((FileSystemEntity a, FileSystemEntity b) {
      final bool ad = a is Directory;
      final bool bd = b is Directory;
      if (ad != bd) return ad ? -1 : 1;
      final String an = a.path.split('/').last.toLowerCase();
      final String bn = b.path.split('/').last.toLowerCase();
      return an.compareTo(bn);
    });
    if (!mounted) return;
    setState(() {
      _entries = out;
      _loading = false;
    });
  }

  void _up() {
    if (_dir == '/storage/emulated/0' || _dir == '/sdcard') return;
    final int cut = _dir.lastIndexOf('/');
    if (cut <= 0) return;
    _dir = _dir.substring(0, cut);
    _filter = '';
    _search.clear();
    _list();
  }

  void _go(String path) {
    _dir = path;
    _filter = '';
    _search.clear();
    _list();
  }

  IconData _iconFor(FileSystemEntity e) {
    if (e is Directory) return Icons.folder_rounded;
    final String low = e.path.toLowerCase();
    if (low.endsWith('.mp4')) return Icons.movie_creation_rounded;
    if (low.endsWith('.mp3')) return Icons.graphic_eq_rounded;
    if (low.endsWith('.jpg') ||
        low.endsWith('.jpeg') ||
        low.endsWith('.png') ||
        low.endsWith('.webp')) {
      return Icons.image_rounded;
    }
    if (low.endsWith('.srt') || low.endsWith('.vtt')) {
      return Icons.subtitles_rounded;
    }
    if (low.endsWith('.apk')) return Icons.android_rounded;
    return Icons.insert_drive_file_rounded;
  }

  bool _isMedia(FileSystemEntity e) {
    if (e is! File) return false;
    final String low = e.path.toLowerCase();
    return low.endsWith('.mp4') || low.endsWith('.mp3');
  }

  Future<void> _open(FileSystemEntity e) async {
    if (e is Directory) {
      _go(e.path);
      return;
    }
    if (!_isMedia(e)) {
      jrToast(context, 'الملف ده مش mp4 ولا mp3');
      return;
    }
    final MediaItem? item = await itemFromPath(e.path);
    if (!mounted) return;
    if (item == null) {
      jrToast(context, 'مش قادر يقرا الملف');
      return;
    }
    Navigator.of(context).pop(item);
  }

  List<FileSystemEntity> get _visible {
    if (_filter.trim().isEmpty) return _entries;
    final String q = _filter.trim().toLowerCase();
    return _entries
        .where((FileSystemEntity e) =>
            e.path.split('/').last.toLowerCase().contains(q))
        .toList();
  }

  String _sizeText(FileSystemEntity e) {
    if (e is Directory) return 'مجلد';
    final String low = e.path.toLowerCase();
    if (low.endsWith('.mp4')) return 'فيديو';
    if (low.endsWith('.mp3')) return 'صوت';
    return low.split('.').last.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final List<FileSystemEntity> items = _visible;
    final List<String> crumbs =
        _dir.split('/').where((String s) => s.isNotEmpty).toList();
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(
        title: Text(crumbs.isEmpty ? 'التخزين' : crumbs.last,
            style: const TextStyle(fontSize: 15)),
        leading: IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_forward_rounded),
        ),
        actions: <Widget>[
          IconButton(
            onPressed: _up,
            icon: const Icon(Icons.arrow_upward_rounded),
          ),
          IconButton(
            onPressed: _loading ? null : _list,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: JRBackground(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
              child: Container(
                height: 46,
                decoration: BoxDecoration(
                  gradient: C.cardGrad,
                  borderRadius: BorderRadius.circular(23),
                  border: Border.all(
                      color: C.gold.withValues(alpha: 0.35), width: 1.1),
                ),
                child: Row(
                  children: <Widget>[
                    const SizedBox(width: 12),
                    const Icon(Icons.search_rounded,
                        size: 18, color: C.gold),
                    const SizedBox(width: 6),
                    Expanded(
                      child: TextField(
                        controller: _search,
                        onChanged: (String v) => setState(() => _filter = v),
                        style: const TextStyle(fontSize: 13),
                        decoration: const InputDecoration(
                          hintText: 'فلتر في المجلد ده...',
                          hintStyle:
                              TextStyle(color: C.muted, fontSize: 12.5),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(
              height: 34,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: <Widget>[
                  _Chip(
                    label: 'ذاكرة الجهاز',
                    active: false,
                    onTap: () => _go('/storage/emulated/0'),
                  ),
                  const SizedBox(width: 8),
                  _Chip(
                    label: 'التنزيلات',
                    active: false,
                    onTap: () => _go('/storage/emulated/0/Download'),
                  ),
                  const SizedBox(width: 8),
                  _Chip(
                    label: 'الأفلام',
                    active: false,
                    onTap: () => _go('/storage/emulated/0/Movies'),
                  ),
                  const SizedBox(width: 8),
                  _Chip(
                    label: 'الموسيقى',
                    active: false,
                    onTap: () => _go('/storage/emulated/0/Music'),
                  ),
                  const SizedBox(width: 8),
                  _Chip(
                    label: 'واتساب',
                    active: false,
                    onTap: () =>
                        _go('/storage/emulated/0/Android/media/com.whatsapp/WhatsApp/Media'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(
                          color: C.gold, strokeWidth: 2.2))
                  : items.isEmpty
                      ? const Center(
                          child: Text('المجلد فاضي',
                              style:
                                  TextStyle(fontSize: 13, color: C.muted)),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                          itemCount: items.length,
                          itemBuilder: (BuildContext ctx, int i) {
                            final FileSystemEntity e = items[i];
                            final String name = e.path.split('/').last;
                            final bool media = _isMedia(e);
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Material(
                                color: C.surface,
                                borderRadius: BorderRadius.circular(14),
                                child: ListTile(
                                  dense: true,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    side: BorderSide(
                                      color: media
                                          ? C.gold.withValues(alpha: 0.35)
                                          : C.surface2,
                                    ),
                                  ),
                                  leading: Icon(
                                    _iconFor(e),
                                    size: 22,
                                    color: media
                                        ? C.gold
                                        : (e is Directory
                                            ? C.goldLight
                                            : C.muted),
                                  ),
                                  title: Text(
                                    name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                  subtitle: Text(
                                    _sizeText(e),
                                    style: const TextStyle(
                                        fontSize: 10.5, color: C.muted),
                                  ),
                                  trailing: e is Directory
                                      ? const Icon(Icons.chevron_left_rounded,
                                          color: C.muted)
                                      : media
                                          ? const Icon(
                                              Icons.play_circle_outline_rounded,
                                              color: C.gold)
                                          : null,
                                  onTap: () => _open(e),
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================ شاشة التشغيل ============================



class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key, required this.item});
  final MediaItem item;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  final PlayerEngine _p = PlayerEngine.instance;

  bool _controls = true;
  bool _fullscreen = false;
  bool _bailing = false;
  bool _bg = Store.instance.backgroundAudio;
  Timer? _hideTimer;

  Duration? _dragTarget;
  Duration _dragBase = Duration.zero;
  double _volBase = 1.0;
  double? _volShown;

  List<SrtCue> _cues = <SrtCue>[];
  String? _subName;
  int _cueIndex = -1;

  @override
  void initState() {
    super.initState();
    _p.addListener(_onTick);
    _restartHideTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) askNotifyPermission(context);
    });
  }

  @override
  void dispose() {
    _p.removeListener(_onTick);
    _hideTimer?.cancel();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    super.dispose();
  }

  void _onTick() {
    if (!mounted) return;
    final String? err = _p.error;
    if (err != null && !_bailing) {
      _bailing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _bailOut());
    }
    int idx = -1;
    if (_cues.isNotEmpty) {
      final int ms = _p.position.inMilliseconds;
      for (int i = 0; i < _cues.length; i++) {
        if (ms >= _cues[i].start && ms <= _cues[i].end) {
          idx = i;
          break;
        }
      }
    }
    setState(() {
      if (idx != _cueIndex) _cueIndex = idx;
    });
  }

  /// الملف فشل يفتح: بنرجع للمكتبة برسالة واضحة بدل شاشة ميتة.
  void _bailOut() {
    if (!mounted) return;
    final String name = _p.current?.name ?? widget.item.name;
    final ScaffoldMessengerState? messenger =
        ScaffoldMessenger.maybeOf(context);
    final NavigatorState nav = Navigator.of(context);
    if (nav.canPop()) nav.pop();
    messenger?.showSnackBar(
      SnackBar(
        content: Text('مش قادر يشغّل «$name» — يمكن الملف تالف أو اتحرك من مكانه.'),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _restartHideTimer() {
    _hideTimer?.cancel();
    if (!_p.isPlaying) return;
    _hideTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _controls = false);
    });
  }

  void _tapVideo() {
    setState(() => _controls = !_controls);
    if (_controls) _restartHideTimer();
  }

  Future<void> _toggleFullscreen() async {
    final bool next = !_fullscreen;
    setState(() => _fullscreen = next);
    if (next) {
      await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
        DeviceOrientation.portraitUp,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  Future<void> _pickSubtitle() async {
    final String? path = await pickFileWithExtension(context, <String>['srt', 'vtt']);
    if (path == null) return;
    try {
      final String raw = await File(path).readAsString();
      final List<SrtCue> cues = SrtParser.parse(raw);
      if (!mounted) return;
      setState(() {
        _cues = cues;
        _cueIndex = -1;
        _subName = path.split('/').last;
      });
      if (cues.isEmpty) {
        _toast('الملف فاضي أو صيغته مش مفهومة');
      } else {
        _toast('اتحمّل ${cues.length} سطر ترجمة');
      }
    } catch (e) {
      _toast('مش قادر يقرا ملف الترجمة');
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final MediaItem item = _p.current ?? widget.item;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        top: !_fullscreen,
        bottom: !_fullscreen,
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: item.isVideo ? _buildVideo() : _buildAudio(item),
            ),
            if (item.isVideo && _cueIndex >= 0)
              Positioned(
                left: 18,
                right: 18,
                bottom: _controls ? 150 : 40,
                child: IgnorePointer(
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _cues[_cueIndex].text,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: Store.instance.subSize.toDouble(),
                          color: subColor(Store.instance.subColor),
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (_volShown != null)
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 20, vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        _volShown! <= 0.01
                            ? Icons.volume_off_rounded
                            : Icons.volume_up_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                      const SizedBox(height: 6),
                      Text('${(_volShown! * 100).round()}%',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 13)),
                    ],
                  ),
                ),
              ),
            if (_dragTarget != null)
              Positioned(
                top: 24,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      '${fmtDuration(_dragTarget!)} / ${fmtDuration(_p.duration)}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            if (_controls) _buildOverlay(item),
          ],
        ),
      ),
    );
  }

  Widget _buildVideo() {
    if (_p.error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.error_outline_rounded,
                  size: 46, color: C.danger),
              const SizedBox(height: 12),
              Text(_p.error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: Colors.white)),
            ],
          ),
        ),
      );
    }
    final VideoPlayerController? c = _p.controller;
    if (c == null || !c.value.isInitialized) {
      return const Center(
        child: CircularProgressIndicator(color: C.accent, strokeWidth: 2.5),
      );
    }
    final double ar = c.value.aspectRatio <= 0 ? 16 / 9 : c.value.aspectRatio;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _tapVideo,
      onDoubleTapDown: (TapDownDetails d) {
        final double w = MediaQuery.of(context).size.width;
        _p.skip(d.localPosition.dx > w / 2 ? 10 : -10);
        setState(() => _controls = true);
        _restartHideTimer();
      },
      onDoubleTap: () {},
      onHorizontalDragStart: (DragStartDetails d) {
        _dragBase = _p.position;
        _dragTarget = _p.position;
      },
      onHorizontalDragUpdate: (DragUpdateDetails d) {
        final double w = MediaQuery.of(context).size.width;
        final int total = _p.duration.inMilliseconds;
        if (total <= 0 || w <= 0) return;
        final int delta = (d.delta.dx / w * total * 0.35).round();
        final int next =
            ((_dragTarget ?? _dragBase).inMilliseconds + delta).clamp(0, total).toInt();
        setState(() => _dragTarget = Duration(milliseconds: next));
      },
      onHorizontalDragEnd: (DragEndDetails d) {
        final Duration? t = _dragTarget;
        setState(() {
          _dragTarget = null;
        });
        if (t != null) _p.seekTo(t);
      },
      onVerticalDragStart: (DragStartDetails d) {
        final double w = MediaQuery.of(context).size.width;
        if (d.localPosition.dx < w * 0.55) return;
        _volBase = _p.volume;
        setState(() => _volShown = _p.volume);
      },
      onVerticalDragUpdate: (DragUpdateDetails d) {
        if (_volShown == null) return;
        final double v = (_volBase - d.delta.dy / 220).clamp(0.0, 1.0).toDouble();
        _volBase = v;
        setState(() => _volShown = v);
        _p.setVolume(v);
      },
      onVerticalDragEnd: (DragEndDetails d) {
        Future<void>.delayed(const Duration(milliseconds: 600), () {
          if (mounted) setState(() => _volShown = null);
        });
      },
      child: Center(
        child: AspectRatio(
          aspectRatio: ar,
          child: VideoPlayer(_p.controller!),
        ),
      ),
    );
  }

  Widget _buildAudio(MediaItem item) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _tapVideo,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: <Color>[Color(0xFF1C1409), C.bg],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Column(
          children: <Widget>[
            const Spacer(flex: 2),
            Container(
              width: 176,
              height: 176,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(40),
                gradient: C.goldGrad,
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: C.gold.withValues(alpha: 0.30),
                    blurRadius: 46,
                    offset: const Offset(0, 16),
                  ),
                ],
              ),
              child: const Icon(Icons.graphic_eq_rounded,
                  size: 84, color: C.bg),
            ),
            const SizedBox(height: 26),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Text(
                item.name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w700, height: 1.35),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              item.isVideo ? 'فيديو' : 'ملف صوتي',
              style: const TextStyle(fontSize: 12, color: C.goldLight),
            ),
            const Spacer(flex: 3),
          ],
        ),
      ),
    );
  }

  Widget _buildOverlay(MediaItem item) {
    return Positioned.fill(
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: IgnorePointer(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: <Color>[
                      Color(0xCC000000),
                      Color(0x00000000),
                      Color(0xE6000000),
                    ],
                    stops: <double>[0.0, 0.42, 1.0],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Column(
              children: <Widget>[
                _topBar(item),
                const Spacer(),
                _bottomPanel(item),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _topBar(MediaItem item) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
      child: Row(
        children: <Widget>[
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.keyboard_arrow_down_rounded,
                size: 30, color: Colors.white),
          ),
          Expanded(
            child: Text(
              item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.white),
            ),
          ),
          _AiMark(onTap: _openAssistant),
          const SizedBox(width: 2),
          IconButton(
            tooltip: 'ترجمة',
            onPressed: _pickSubtitle,
            icon: Icon(
              _cues.isEmpty
                  ? Icons.subtitles_outlined
                  : Icons.subtitles_rounded,
              color: _cues.isEmpty ? Colors.white : C.gold,
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
            color: C.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: C.surface2),
            ),
            onSelected: _onMenu,
            itemBuilder: (BuildContext ctx) => <PopupMenuEntry<String>>[
              _menuItem('stop', Icons.stop_circle_outlined, 'وقف التشغيل'),
              _menuItem(
                  'switch', Icons.swap_horiz_rounded, 'التبديل لملف تاني'),
              _menuItem('queue', Icons.queue_music_rounded, 'الملفات اللي بعدها'),
              const PopupMenuDivider(),
              _menuItem('fwd', Icons.forward_30_rounded, 'تقديم ٣٠ ثانية'),
              _menuItem('rew', Icons.replay_30_rounded, 'ترجيع ٣٠ ثانية'),
              _menuItem('start', Icons.restart_alt_rounded, 'من الأول'),
              const PopupMenuDivider(),
              _menuItem('speed', Icons.speed_rounded, 'سرعة التشغيل'),
              _menuItem(
                  'repeat', Icons.repeat_rounded, 'تكرار: ${_p.repeatLabel}'),
              _menuItem('sub', Icons.subtitles_rounded, 'تحميل ملف ترجمة'),
              if (_cues.isNotEmpty)
                _menuItem(
                    'substyle', Icons.format_size_rounded, 'شكل الترجمة'),
              if (_cues.isNotEmpty)
                _menuItem(
                    'suboff', Icons.subtitles_off_rounded, 'إغلاق الترجمة'),
              const PopupMenuDivider(),
              _menuItem('volume', Icons.volume_up_rounded, 'مستوى الصوت'),
              if (item.isVideo)
                _menuItem(
                  'full',
                  Icons.fullscreen_rounded,
                  _fullscreen ? 'خروج من الشاشة الكاملة' : 'شاشة كاملة',
                ),
              _menuItem('details', Icons.info_outline_rounded, 'تفاصيل الملف'),
            ],
          ),
        ],
      ),
    );
  }

  PopupMenuItem<String> _menuItem(
      String value, IconData icon, String label) {
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: <Widget>[
          Icon(icon, size: 18, color: C.gold),
          const SizedBox(width: 10),
          Text(label, style: const TextStyle(fontSize: 13.5, color: C.text)),
        ],
      ),
    );
  }

  void _openAssistant() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext ctx) => const ChatScreen(),
      ),
    );
  }

  Future<void> _onMenu(String v) async {
    switch (v) {
      case 'stop':
        await _p.stopAndClear();
        if (mounted) Navigator.of(context).maybePop();
        return;
      case 'switch':
        await _openAnother();
        return;
      case 'queue':
        await _queueSheet();
        return;
      case 'fwd':
        await _p.skip(30);
        return;
      case 'rew':
        await _p.skip(-30);
        return;
      case 'start':
        await _p.seekTo(Duration.zero);
        return;
      case 'speed':
        await _speedSheet();
        return;
      case 'repeat':
        await _p.cycleRepeat();
        return;
      case 'sub':
        await _pickSubtitle();
        return;
      case 'substyle':
        await _subtitleStyleSheet();
        return;
      case 'suboff':
        setState(() {
          _cues = <SrtCue>[];
          _cueIndex = -1;
          _subName = null;
        });
        _toast('الترجمة اتشالت');
        return;
      case 'volume':
        await _volumeSheet();
        return;
      case 'full':
        await _toggleFullscreen();
        return;
      case 'details':
        await showDetailsDialog(context, _p.current ?? widget.item);
        return;
    }
  }

  Future<void> _openAnother() async {
    final MediaItem? picked = await Navigator.of(context).push<MediaItem>(
      MaterialPageRoute<MediaItem>(
        builder: (BuildContext ctx) => const StorageBrowserScreen(),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _cues = <SrtCue>[];
      _cueIndex = -1;
      _subName = null;
    });
    await _p.open(picked);
  }

  Future<void> _queueSheet() async {
    final List<MediaItem> q = _p.queue;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: C.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (BuildContext ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const SizedBox(height: 12),
              const GoldRule(width: 52),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('الملفات اللي في القائمة',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              ),
              if (q.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('مفيش ملفات تانية في القائمة',
                      style: TextStyle(fontSize: 13, color: C.muted)),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 330),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: q.length,
                    itemBuilder: (BuildContext c2, int i) {
                      final MediaItem m = q[i];
                      final bool active = _p.current?.path == m.path;
                      return ListTile(
                        dense: true,
                        leading: Icon(
                          m.isVideo
                              ? Icons.movie_creation_rounded
                              : Icons.graphic_eq_rounded,
                          size: 20,
                          color: active ? C.gold : C.muted,
                        ),
                        title: Text(
                          m.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 13,
                              color: active ? C.gold : C.text),
                        ),
                        onTap: () async {
                          Navigator.of(ctx).pop();
                          if (active) return;
                          setState(() {
                            _cues = <SrtCue>[];
                            _cueIndex = -1;
                            _subName = null;
                          });
                          await _p.open(m, queueItems: q);
                        },
                      );
                    },
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: _PillButton(
                  label: 'تصفح مجلدات الفيديو والصوت',
                  filled: true,
                  icon: Icons.folder_open_rounded,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _openAnother();
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _volumeSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: C.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext c2, StateSetter setSheet) {
            final double v = _p.volume;
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Text('مستوى الصوت',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700)),
                    Slider(
                      value: v.clamp(0.0, 1.0).toDouble(),
                      min: 0,
                      max: 1,
                      divisions: 20,
                      onChanged: (double x) {
                        _p.setVolume(x);
                        setSheet(() {});
                      },
                    ),
                    Text('${(v * 100).round()}%',
                        style: const TextStyle(
                            fontSize: 12, color: C.gold)),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _bottomPanel(MediaItem item) {
    final String? sub = _subName;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (sub != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.subtitles_rounded,
                      size: 14, color: C.goldLight),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 11, color: C.goldLight)),
                  ),
                ],
              ),
            ),
          _SeekBar(
            engine: _p,
            onSeek: (Duration d) => _p.seekTo(d),
            onTouch: () {
              _hideTimer?.cancel();
            },
            onRelease: _restartHideTimer,
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: <Widget>[
              _IconBtn(
                icon: Icons.shuffle_rounded,
                active: _p.shuffle,
                onTap: _p.toggleShuffle,
              ),
              _IconBtn(
                icon: Icons.skip_previous_rounded,
                size: 30,
                onTap: () => _p.previous(),
              ),
              _IconBtn(
                icon: Icons.replay_10_rounded,
                size: 30,
                onTap: () => _p.skip(-10),
              ),
              GestureDetector(
                onTap: () {
                  _p.togglePlay();
                  _restartHideTimer();
                },
                child: Container(
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(
                    color: C.accent,
                    shape: BoxShape.circle,
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: C.accent.withValues(alpha: 0.45),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Icon(
                    _p.isPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    size: 34,
                    color: Colors.white,
                  ),
                ),
              ),
              _IconBtn(
                icon: Icons.forward_10_rounded,
                size: 30,
                onTap: () => _p.skip(10),
              ),
              _IconBtn(
                icon: Icons.skip_next_rounded,
                size: 30,
                onTap: () => _p.next(),
              ),
              _IconBtn(
                icon: _p.repeatMode == 1
                    ? Icons.repeat_one_rounded
                    : Icons.repeat_rounded,
                active: _p.repeatMode != 0,
                onTap: () => _p.cycleRepeat(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _MiniChip(
                label: '${_p.speed.toStringAsFixed(_p.speed == 1.0 ? 0 : 1)}×',
                onTap: _speedSheet,
              ),
              _MiniChip(
                label: _p.repeatLabel,
                onTap: () => _p.cycleRepeat(),
              ),
              _MiniChip(
                label: _bg ? 'خلفية: شغالة' : 'خلفية: مقفولة',
                active: _bg,
                onTap: _toggleBackground,
              ),
              if (item.isVideo)
                _MiniChip(
                  label: _fullscreen ? 'خروج' : 'شاشة كاملة',
                  onTap: _toggleFullscreen,
                ),
            ],
          ),
        ],
      ),
    );
  }

  void _toggleBackground() {
    final bool next = !_bg;
    setState(() => _bg = next);
    Store.instance.setBackgroundAudio(next);
    _toast(next
        ? 'التشغيل في الخلفية اتفعّل — الصوت هيكمّل والشاشة مقفولة.'
        : 'التشغيل في الخلفية اتقفل — التشغيل هيقف لما تقفل الشاشة.');
    _restartHideTimer();
  }

  Future<void> _speedSheet() async {
    final List<double> speeds = <double>[
      0.5,
      0.75,
      1.0,
      1.25,
      1.5,
      1.75,
      2.0,
    ];
    final double? pick = await showModalBottomSheet<double>(
      context: context,
      builder: (BuildContext ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Text('سرعة التشغيل',
                    style: TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700)),
              ),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: speeds.map((double s) {
                  final bool active = (_p.speed - s).abs() < 0.01;
                  return _Chip(
                    label: '${s.toStringAsFixed(s == 1.0 ? 0 : 2)}×',
                    active: active,
                    onTap: () => Navigator.of(ctx).pop(s),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
    if (pick != null) await _p.setSpeed(pick);
  }

  Future<void> _subtitleStyleSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setSheet) {
            final int size = Store.instance.subSize;
            final String color = Store.instance.subColor;
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Text('شكل الترجمة',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 16),
                    Row(
                      children: <Widget>[
                        const Text('الحجم',
                            style:
                                TextStyle(fontSize: 13, color: C.muted)),
                        Expanded(
                          child: Slider(
                            value: size.toDouble(),
                            min: 12,
                            max: 34,
                            divisions: 22,
                            label: '$size',
                            onChanged: (double v) {
                              Store.instance.setSubSize(v.round());
                              setSheet(() {});
                              setState(() {});
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: subColorOptions.keys.map((String key) {
                        final bool active = key == color;
                        return Padding(
                          padding: const EdgeInsets.only(left: 10),
                          child: GestureDetector(
                            onTap: () {
                              Store.instance.setSubColor(key);
                              setSheet(() {});
                              setState(() {});
                            },
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: subColorOptions[key],
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: active ? C.accent : C.surface2,
                                  width: active ? 3 : 1,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),
                    _PillButton(
                      label: 'تم',
                      filled: true,
                      onTap: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// ============================ أدوات شاشة التشغيل ============================

class _IconBtn extends StatelessWidget {
  const _IconBtn({
    required this.icon,
    required this.onTap,
    this.size = 24,
    this.active = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      icon: Icon(icon,
          size: size, color: active ? C.accent : Colors.white),
      padding: const EdgeInsets.all(6),
      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
    );
  }
}

class _MiniChip extends StatelessWidget {
  const _MiniChip({
    required this.label,
    required this.onTap,
    this.active = false,
  });
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? C.gold.withValues(alpha: 0.22)
              : Colors.white.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(20),
          border: active
              ? Border.all(color: C.gold.withValues(alpha: 0.75), width: 1.1)
              : null,
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 11.5,
                color: active ? C.goldLight : Colors.white,
                fontWeight: FontWeight.w600)),
      ),
    );
  }
}

class _SeekBar extends StatefulWidget {
  const _SeekBar({
    required this.engine,
    required this.onSeek,
    required this.onTouch,
    required this.onRelease,
  });

  final PlayerEngine engine;
  final void Function(Duration) onSeek;
  final VoidCallback onTouch;
  final VoidCallback onRelease;

  @override
  State<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<_SeekBar> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final int total = widget.engine.duration.inMilliseconds;
    final double max = total <= 0 ? 1.0 : total.toDouble();
    double current = widget.engine.position.inMilliseconds.toDouble();
    if (_drag != null) current = _drag!;
    if (current > max) current = max;
    if (current < 0) current = 0;
    return Column(
      children: <Widget>[
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 3.5,
            activeTrackColor: C.accent,
            inactiveTrackColor: Colors.white.withValues(alpha: 0.22),
            thumbColor: Colors.white,
            overlayColor: C.accentSoft,
            thumbShape:
                const RoundSliderThumbShape(enabledThumbRadius: 6.5),
          ),
          child: Slider(
            value: current,
            max: max,
            onChangeStart: (double v) {
              widget.onTouch();
              setState(() => _drag = v);
            },
            onChanged: (double v) => setState(() => _drag = v),
            onChangeEnd: (double v) {
              setState(() => _drag = null);
              widget.onSeek(Duration(milliseconds: v.round()));
              widget.onRelease();
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                fmtDuration(Duration(milliseconds: current.round())),
                style: const TextStyle(fontSize: 11, color: Colors.white70),
              ),
              Text(
                fmtDuration(widget.engine.duration),
                style: const TextStyle(fontSize: 11, color: Colors.white70),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ============================ الترجمة ============================

class SrtCue {
  SrtCue(this.start, this.end, this.text);
  final int start;
  final int end;
  final String text;
}

class SrtParser {
  static int _ms(String raw) {
    final String t = raw.trim().replaceAll(',', '.');
    final List<String> parts = t.split(':');
    if (parts.length < 3) return 0;
    final double sec = double.tryParse(parts[2].trim()) ?? 0;
    final int m = int.tryParse(parts[1].trim()) ?? 0;
    final int h = int.tryParse(parts[0].trim()) ?? 0;
    return ((h * 3600 + m * 60) * 1000) + (sec * 1000).round();
  }

  static List<SrtCue> parse(String raw) {
    final List<SrtCue> out = <SrtCue>[];
    final List<String> lines = raw
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split('\n');
    int i = 0;
    while (i < lines.length) {
      final String line = lines[i].trim();
      if (line.contains('-->')) {
        final List<String> parts = line.split('-->');
        final int start = _ms(parts[0]);
        int end = 0;
        if (parts.length > 1) {
          final String tail = parts[1].trim();
          final List<String> pieces = tail.split(' ');
          end = _ms(pieces.first);
        }
        final List<String> text = <String>[];
        i++;
        while (i < lines.length && lines[i].trim().isNotEmpty) {
          final String l = lines[i].trim();
          if (!l.contains('-->')) text.add(l);
          i++;
        }
        if (text.isNotEmpty && end > start) {
          out.add(SrtCue(start, end, text.join('\n')));
        }
      } else {
        i++;
      }
    }
    return out;
  }
}

const Map<String, Color> subColorOptions = <String, Color>{
  'white': Color(0xFFFFFFFF),
  'yellow': Color(0xFFFFE066),
  'cyan': Color(0xFF22D3EE),
  'green': Color(0xFF7CF08A),
};

Color subColor(String key) => subColorOptions[key] ?? Colors.white;

// ============================ متصفح ملفات بسيط ============================

Future<String?> pickFileWithExtension(
    BuildContext context, List<String> exts) {
  return showDialog<String>(
    context: context,
    builder: (BuildContext ctx) => _FileBrowserDialog(exts: exts),
  );
}

class _FileBrowserDialog extends StatefulWidget {
  const _FileBrowserDialog({required this.exts});
  final List<String> exts;

  @override
  State<_FileBrowserDialog> createState() => _FileBrowserDialogState();
}

class _FileBrowserDialogState extends State<_FileBrowserDialog> {
  String _dir = '/storage/emulated/0';
  List<FileSystemEntity> _entries = <FileSystemEntity>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    for (final String cand in <String>[
      '/storage/emulated/0/Download',
      '/storage/emulated/0',
      '/sdcard',
    ]) {
      if (await Directory(cand).exists()) {
        _dir = cand;
        break;
      }
    }
    await _list();
  }

  Future<void> _list() async {
    setState(() => _loading = true);
    final List<FileSystemEntity> out = <FileSystemEntity>[];
    try {
      await for (final FileSystemEntity e
          in Directory(_dir).list(followLinks: false)) {
        if (e is Directory) {
          out.add(e);
        } else if (e is File) {
          final String low = e.path.toLowerCase();
          for (final String ext in widget.exts) {
            if (low.endsWith('.$ext')) {
              out.add(e);
              break;
            }
          }
        }
      }
    } catch (_) {}
    out.sort((FileSystemEntity a, FileSystemEntity b) {
      final bool ad = a is Directory;
      final bool bd = b is Directory;
      if (ad != bd) return ad ? -1 : 1;
      return a.path.toLowerCase().compareTo(b.path.toLowerCase());
    });
    if (!mounted) return;
    setState(() {
      _entries = out;
      _loading = false;
    });
  }

  void _up() {
    final int cut = _dir.lastIndexOf('/');
    if (cut <= 0) return;
    _dir = _dir.substring(0, cut);
    _list();
  }

  @override
  Widget build(BuildContext context) {
    final List<String> crumbs =
        _dir.split('/').where((String s) => s.isNotEmpty).toList();
    return Dialog(
      backgroundColor: C.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: SizedBox(
        height: 460,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 6, 4),
              child: Row(
                children: <Widget>[
                  IconButton(
                    onPressed: _up,
                    icon: const Icon(Icons.arrow_upward_rounded,
                        size: 20, color: C.muted),
                  ),
                  Expanded(
                    child: Text(
                      crumbs.isEmpty ? '/' : '/${crumbs.last}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded,
                        size: 20, color: C.muted),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(
                          color: C.accent, strokeWidth: 2))
                  : ListView.builder(
                      itemCount: _entries.length,
                      itemBuilder: (BuildContext ctx, int i) {
                        final FileSystemEntity e = _entries[i];
                        final bool isDir = e is Directory;
                        final int cut = e.path.lastIndexOf('/');
                        final String name =
                            cut >= 0 ? e.path.substring(cut + 1) : e.path;
                        return ListTile(
                          dense: true,
                          leading: Icon(
                            isDir
                                ? Icons.folder_rounded
                                : Icons.subtitles_rounded,
                            size: 20,
                            color: isDir ? C.accent : C.goldLight,
                          ),
                          title: Text(name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13)),
                          onTap: () {
                            if (isDir) {
                              _dir = e.path;
                              _list();
                            } else {
                              Navigator.of(context).pop(e.path);
                            }
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================ قوائم التشغيل ============================

Future<MediaItem?> itemFromPath(String path) async {
  try {
    final File f = File(path);
    if (!await f.exists()) return null;
    final FileStat st = await f.stat();
    final String low = path.toLowerCase();
    final int cut = path.lastIndexOf('/');
    return MediaItem(
      path: path,
      name: cut >= 0 ? path.substring(cut + 1) : path,
      isVideo: low.endsWith('.mp4'),
      size: st.size,
      modified: st.modified,
    );
  } catch (_) {
    return null;
  }
}

class PlaylistsScreen extends StatefulWidget {
  const PlaylistsScreen({super.key});

  @override
  State<PlaylistsScreen> createState() => _PlaylistsScreenState();
}

class _PlaylistsScreenState extends State<PlaylistsScreen> {
  List<Playlist> _lists = <Playlist>[];
  List<String> _favs = <String>[];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _lists = Store.instance.playlists();
      _favs = Store.instance.favourites;
    });
  }

  Future<void> _create() async {
    final TextEditingController c = TextEditingController();
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('قائمة جديدة', style: TextStyle(fontSize: 16)),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'اسم القائمة',
            hintStyle: TextStyle(color: C.muted),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('إلغاء', style: TextStyle(color: C.muted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(c.text.trim()),
            child: const Text('إنشاء', style: TextStyle(color: C.accent)),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    final List<Playlist> l = Store.instance.playlists();
    l.add(Playlist(name: name, paths: <String>[]));
    await Store.instance.savePlaylists(l);
    _reload();
  }

  Future<void> _open(Playlist pl) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext ctx) => _PlaylistDetail(
          index: _lists.indexOf(pl),
          onChanged: _reload,
        ),
      ),
    );
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('القوائم والمفضلة'),
        actions: <Widget>[
          IconButton(
            onPressed: _create,
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
        children: <Widget>[
          _SectionTitle('المفضلة (${_favs.length})'),
          if (_favs.isEmpty)
            const _EmptyLine('دوس على القلب في أي ملف يتحفظ هنا')
          else
            _PathList(paths: _favs, onChanged: _reload),
          const SizedBox(height: 18),
          _SectionTitle('قوائم التشغيل (${_lists.length})'),
          if (_lists.isEmpty)
            const _EmptyLine('اعمل قائمة وسمّيها زي ما تحب')
          else
            ..._lists.map((Playlist pl) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: C.surface,
                  borderRadius: BorderRadius.circular(16),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    leading: const Icon(Icons.queue_music_rounded,
                        color: C.accent),
                    title: Text(pl.name,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600)),
                    subtitle: Text('${pl.paths.length} ملف',
                        style: const TextStyle(
                            fontSize: 11.5, color: C.muted)),
                    trailing: const Icon(Icons.chevron_left_rounded,
                        color: C.muted),
                    onTap: () => _open(pl),
                    onLongPress: () async {
                      final List<Playlist> l = Store.instance.playlists();
                      l.removeWhere((Playlist e) => e.name == pl.name);
                      await Store.instance.savePlaylists(l);
                      _reload();
                    },
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Text(text,
          style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: C.muted)),
    );
  }
}

class _EmptyLine extends StatelessWidget {
  const _EmptyLine(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: C.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(text,
          style: const TextStyle(fontSize: 12.5, color: C.muted)),
    );
  }
}

class _PathList extends StatelessWidget {
  const _PathList({required this.paths, required this.onChanged});
  final List<String> paths;
  final VoidCallback onChanged;

  Future<void> _play(BuildContext context, int i) async {
    final MediaItem? item = await itemFromPath(paths[i]);
    if (item == null || !context.mounted) return;
    final List<MediaItem> q = <MediaItem>[];
    for (final String p in paths) {
      final MediaItem? m = await itemFromPath(p);
      if (m != null) q.add(m);
    }
    if (q.isEmpty) return;
    await PlayerEngine.instance.open(item, queueItems: q);
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
          builder: (BuildContext ctx) => PlayerScreen(item: item)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List<Widget>.generate(paths.length, (int i) {
        final String p = paths[i];
        final int cut = p.lastIndexOf('/');
        final String name = cut >= 0 ? p.substring(cut + 1) : p;
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Material(
            color: C.surface,
            borderRadius: BorderRadius.circular(14),
            child: ListTile(
              dense: true,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              leading: const Icon(Icons.play_circle_outline_rounded,
                  color: C.accent, size: 22),
              title: Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13)),
              onTap: () => _play(context, i),
            ),
          ),
        );
      }),
    );
  }
}

class _PlaylistDetail extends StatefulWidget {
  const _PlaylistDetail({required this.index, required this.onChanged});
  final int index;
  final VoidCallback onChanged;

  @override
  State<_PlaylistDetail> createState() => _PlaylistDetailState();
}

class _PlaylistDetailState extends State<_PlaylistDetail> {
  late Playlist _pl;

  @override
  void initState() {
    super.initState();
    final List<Playlist> l = Store.instance.playlists();
    _pl = widget.index >= 0 && widget.index < l.length
        ? l[widget.index]
        : Playlist(name: 'قائمة', paths: <String>[]);
  }

  Future<void> _save() async {
    final List<Playlist> l = Store.instance.playlists();
    if (widget.index >= 0 && widget.index < l.length) {
      l[widget.index] = _pl;
      await Store.instance.savePlaylists(l);
    }
    widget.onChanged();
  }

  Future<void> _addFiles() async {
    final String? path = await pickMediaFile(context);
    if (path == null) return;
    if (_pl.paths.contains(path)) return;
    setState(() => _pl.paths.add(path));
    await _save();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_pl.name),
        actions: <Widget>[
          IconButton(
            onPressed: _addFiles,
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: _pl.paths.isEmpty
          ? const Center(
              child: Text('القائمة فاضية — دوس + عشان تضيف ملفات',
                  style: TextStyle(fontSize: 13, color: C.muted)))
          : ListView.builder(
              padding: const EdgeInsets.all(14),
              itemCount: _pl.paths.length,
              itemBuilder: (BuildContext ctx, int i) {
                final String p = _pl.paths[i];
                final int cut = p.lastIndexOf('/');
                final String name = cut >= 0 ? p.substring(cut + 1) : p;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Material(
                    color: C.surface,
                    borderRadius: BorderRadius.circular(14),
                    child: ListTile(
                      dense: true,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      title: Text(name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13)),
                      trailing: IconButton(
                        onPressed: () async {
                          setState(() => _pl.paths.removeAt(i));
                          await _save();
                        },
                        icon: const Icon(Icons.close_rounded,
                            size: 18, color: C.muted),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

Future<String?> pickMediaFile(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (BuildContext ctx) =>
        const _FileBrowserDialog(exts: <String>['mp4', 'mp3']),
  );
}

// ============================ الإعدادات ============================

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  Widget build(BuildContext context) {
    final Store s = Store.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 30),
        children: <Widget>[
          const _SectionTitle('التشغيل'),
          _Card(children: <Widget>[
            _SwitchRow(
              title: 'كمّل من حيث وقفت',
              subtitle: 'يسألك قبل ما يبدأ لو فيه موضع محفوظ',
              value: s.autoResume,
              onChanged: (bool v) async {
                await s.setAutoResume(v);
                setState(() {});
              },
            ),
            _SwitchRow(
              title: 'شغّل اللي بعده تلقائي',
              subtitle: 'لما الملف يخلص ينتقل للي بعده',
              value: s.autoNext,
              onChanged: (bool v) async {
                await s.setAutoNext(v);
                setState(() {});
              },
            ),
            _SliderRow(
              title: 'سرعة التشغيل الافتراضية',
              value: s.speed,
              min: 0.5,
              max: 2.0,
              divisions: 6,
              label: '${s.speed.toStringAsFixed(2)}×',
              onChanged: (double v) async {
                await s.setSpeed(v);
                await PlayerEngine.instance.setSpeed(v);
                setState(() {});
              },
            ),
          ]),
          const SizedBox(height: 18),
          const _SectionTitle('الصوت'),
          _Card(children: <Widget>[
            _SliderRow(
              title: 'مستوى الصوت',
              value: PlayerEngine.instance.volume,
              min: 0.0,
              max: 1.0,
              divisions: 20,
              label: '${(PlayerEngine.instance.volume * 100).round()}%',
              onChanged: (double v) async {
                await PlayerEngine.instance.setVolume(v);
                setState(() {});
              },
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: Text(
                'لو الملف صوته واطي، ارفع صوت الموبايل نفسه — التطبيق بيشتغل لأقصى مستوى من غير تشويه.',
                style: TextStyle(fontSize: 11.5, color: C.muted, height: 1.6),
              ),
            ),
          ]),
          const SizedBox(height: 18),
          const _SectionTitle('الترجمة'),
          _Card(children: <Widget>[
            _SliderRow(
              title: 'حجم خط الترجمة',
              value: s.subSize.toDouble(),
              min: 12,
              max: 34,
              divisions: 22,
              label: '${s.subSize}',
              onChanged: (double v) async {
                await s.setSubSize(v.round());
                setState(() {});
              },
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 2, 4, 12),
              child: Row(
                children: <Widget>[
                  const Text('لون الترجمة',
                      style: TextStyle(fontSize: 13.5)),
                  const Spacer(),
                  ...subColorOptions.keys.map((String key) {
                    final bool active = key == s.subColor;
                    return Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: GestureDetector(
                        onTap: () async {
                          await s.setSubColor(key);
                          setState(() {});
                        },
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: subColorOptions[key],
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: active ? C.accent : C.surface2,
                              width: active ? 3 : 1,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ]),
          const SizedBox(height: 18),
          const _SectionTitle('المكتبة'),
          _Card(children: <Widget>[
            _SwitchRow(
              title: 'استبعاد الملفات الصغيرة',
              subtitle: 'يخفي مقاطع أقل من ${s.smallLimitKb} ك.ب',
              value: s.hideSmall,
              onChanged: (bool v) async {
                await s.setHideSmall(v);
                setState(() {});
              },
            ),
            _SliderRow(
              title: 'حد الحجم',
              value: s.smallLimitKb.toDouble(),
              min: 100,
              max: 3000,
              divisions: 29,
              label: '${s.smallLimitKb} ك.ب',
              onChanged: (double v) async {
                await s.setSmallLimitKb(v.round());
                setState(() {});
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('مسح مواضع التوقف',
                  style: TextStyle(fontSize: 13.5)),
              subtitle: const Text('بيرجّع كل الملفات للبداية',
                  style: TextStyle(fontSize: 11.5, color: C.muted)),
              trailing: const Icon(Icons.delete_outline_rounded,
                  size: 20, color: C.danger),
              onTap: () async {
                await Store.instance.prefs?.remove('positions');
                await Store.instance.prefs?.remove('history');
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('اتمسحت')),
                );
              },
            ),
          ]),
          const SizedBox(height: 22),
          Center(
            child: Column(
              children: <Widget>[
                const Text('Video JR',
                    style: TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('مشغّل فيديو وصوت — mp4 و mp3',
                    style:
                        const TextStyle(fontSize: 11.5, color: C.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: C.surface,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: C.surface2),
        ),
        child: Column(children: children),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title, style: const TextStyle(fontSize: 13.5)),
      subtitle: Text(subtitle,
          style: const TextStyle(fontSize: 11.5, color: C.muted)),
      value: value,
      onChanged: onChanged,
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.label,
    required this.onChanged,
  });

  final String title;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String label;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            children: <Widget>[
              Text(title, style: const TextStyle(fontSize: 13.5)),
              const Spacer(),
              Text(label,
                  style: const TextStyle(fontSize: 12, color: C.accent)),
            ],
          ),
        ),
        Slider(
          value: value.clamp(min, max).toDouble(),
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

// ============================ المساعد ============================

// ============================ المساعد الذكي ============================

/// فهرس الملفات اللي المكتبة لاقتها، عشان المساعد يشغّل بالاسم.
class MediaIndex {
  static final ValueNotifier<List<MediaItem>> all =
      ValueNotifier<List<MediaItem>>(<MediaItem>[]);
}

class AiChat {
  static const String identityAnswer = 'أنا مشغل فيديو JR المتطور.';

  static const String _system =
      'انت المساعد الذكي اللي جوه تطبيق «مشغل فيديو JR المتطور»، تطبيق أندرويد لتشغيل الفيديو والصوت. '
      'رد بالعربي المصري، باختصار وبشكل مباشر ومفيد. لو السؤال تقني، اشرح الخطوات بالترتيب. '
      'لو المستخدم سألك مين انت أو عن اسمك، قوله إنك «مشغل فيديو JR المتطور». '
      'متعملش تعريف بنفسك ومتقولش اسمك في أي رد تاني، ومتبدأش ردودك بترحيب أو تعريف.';

  static const List<String> _idKeys = <String>[
    'انت مين',
    'انتي مين',
    'مين انت',
    'مين انتا',
    'مين حضرتك',
    'انت ايه',
    'اسمك ايه',
    'ايه اسمك',
    'ما اسمك',
    'مين اسمك',
    'who are you',
    'what are you',
    'your name',
  ];

  static const List<String> _foreignIds = <String>[
    'semalt',
    'نيموترون',
    'nvidia',
    'chatgpt',
    'gemini',
    'جيميناي',
    'openai',
    'gpt-4',
    'gpt-6',
    'claude',
    'كلود',
  ];

  static String normalize(String s) {
    String t = s.toLowerCase().trim();
    t = t.replaceAll(RegExp(r'[\u064B-\u0652\u0640]'), '');
    t = t.replaceAll('أ', 'ا');
    t = t.replaceAll('إ', 'ا');
    t = t.replaceAll('آ', 'ا');
    t = t.replaceAll('ى', 'ي');
    t = t.replaceAll('ة', 'ه');
    t = t.replaceAll(RegExp(r'[؟?!.,،:;]'), ' ');
    t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
    return t;
  }

  /// هل السؤال عن هوية المساعد؟ الرد وقتها جاهز ومحلي، مش من النت.
  static bool isIdentityQuestion(String raw) {
    final String t = normalize(raw);
    if (t.isEmpty) return false;
    for (final String k in _idKeys) {
      if (t.contains(k)) return true;
    }
    return false;
  }

  /// يشيل أول سطر لو بيعرّف نفسه كنموذج تاني.
  static String tidy(String raw) {
    String out = raw.trim();
    if (out.isEmpty) return out;
    final List<String> lines = out.split('\n');
    int guard = 0;
    while (lines.length > 1 && guard < 2) {
      final String first = lines.first.trim();
      if (first.isEmpty) {
        lines.removeAt(0);
        guard++;
        continue;
      }
      final String low = first.toLowerCase();
      final bool firstPerson = low.contains('انا') ||
          low.contains('أنا') ||
          low.contains('اسمي') ||
          low.contains('اسمى');
      final bool selfIntro = low.startsWith('انا نموذج') ||
          low.startsWith('أنا نموذج') ||
          low.contains('انا مساعد ذكاء') ||
          low.contains('أنا مساعد ذكاء');
      final bool foreign =
          _foreignIds.any((String f) => low.contains(f));
      if (firstPerson && (selfIntro || foreign)) {
        lines.removeAt(0);
        guard++;
        continue;
      }
      break;
    }
    out = lines.join('\n').trim();
    return out.isEmpty ? identityAnswer : out;
  }

  static const String endpoint =
      'https://api.apiaifree.com/v1/chat/completions';
  static const String model = 'free-ai';
  static const Duration attemptTimeout = Duration(seconds: 30);

  /// بيسأل APIAIFree بس. لو فشل، بيرجّع سبب واضح بالعربي
  /// بدل ما يفشل في صمت، ومحاولة تانية تلقائية لو المشكلة مؤقتة.
  static Future<AiReply> ask(List<Map<String, String>> history) async {
    final List<Map<String, dynamic>> msgs = <Map<String, dynamic>>[
      <String, dynamic>{'role': 'system', 'content': _system},
    ];
    for (final Map<String, String> m in history) {
      final String role = m['role'] ?? 'user';
      final String content = m['content'] ?? '';
      if (content.trim().isEmpty) continue;
      msgs.add(<String, dynamic>{'role': role, 'content': content});
    }
    final Map<String, dynamic> body = <String, dynamic>{
      'model': model,
      'messages': msgs,
    };

    final AiReply first = await _attempt(body);
    if (first.text != null || !first.retryable) return first;
    // محاولة واحدة كمان بعد وقفة قصيرة: أغلب فشل أول مرة بيكون مؤقت.
    await Future<void>.delayed(const Duration(milliseconds: 900));
    return _attempt(body);
  }

  static Future<AiReply> _attempt(Map<String, dynamic> body) async {
    try {
      final String raw = await _post(endpoint, body).timeout(attemptTimeout);
      final String? text = _extract(raw);
      if (text == null || text.trim().isEmpty) {
        return const AiReply(error: 'السيرفر رجّع رد فاضي.', retryable: true);
      }
      return AiReply(text: tidy(text.trim()));
    } on AiHttpError catch (e) {
      return AiReply(
        error: _httpMessage(e.status),
        retryable: e.status == 408 || e.status == 429 || e.status >= 500,
      );
    } on TimeoutException {
      return const AiReply(
        error: 'السيرفر ماردّش في ٣٠ ثانية.',
        retryable: true,
      );
    } on HandshakeException {
      return const AiReply(
        error: 'الاتصال بالسيرفر اترفض لأسباب أمان.',
        retryable: true,
      );
    } on SocketException {
      return const AiReply(
        error: 'مفيش اتصال بالسيرفر. اتأكد إن النت شغال.',
        retryable: true,
        offline: true,
      );
    } on HttpException catch (e) {
      return AiReply(
        error: 'الاتصال بالسيرفر اتقطع (${e.message}).',
        retryable: true,
      );
    } catch (e) {
      return AiReply(
        error: 'خطأ غير متوقع: ${jrShort(e)}',
        retryable: true,
      );
    }
  }

  static String _httpMessage(int status) {
    if (status == 400) return 'السيرفر رفض شكل الطلب (كود 400).';
    if (status == 401 || status == 403) {
      return 'السيرفر رفض الوصول (كود $status).';
    }
    if (status == 404) return 'مسار المساعد مش موجود على السيرفر (كود 404).';
    if (status == 408) return 'السيرفر ماردّش في الوقت (كود 408).';
    if (status == 429) {
      return 'السيرفر مزنوق من كتر الطلبات (كود 429). استنى دقيقة وجرّب.';
    }
    if (status >= 500) return 'السيرفر نفسه واقع دلوقتي (كود $status).';
    return 'السيرفر رد بكود $status.';
  }

  static Future<String> _post(String url, Map<String, dynamic> body) async {
    final HttpClient client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 15);
    try {
      final HttpClientRequest req = await client.postUrl(Uri.parse(url));
      req.headers.contentType = ContentType.json;
      req.headers.set('Accept', 'application/json');
      req.headers.set('User-Agent', 'VideoJR/1.0 (Android)');
      final List<int> payload = utf8.encode(jsonEncode(body));
      req.headers.contentLength = payload.length;
      req.add(payload);
      final HttpClientResponse res = await req.close();
      final String text = await res.transform(utf8.decoder).join();
      if (res.statusCode != 200) {
        throw AiHttpError(res.statusCode, text);
      }
      return text;
    } finally {
      client.close(force: true);
    }
  }

  static String? _extract(String raw) {
    try {
      final dynamic decoded = jsonDecode(raw);
      if (decoded is Map) {
        final dynamic choices = decoded['choices'];
        if (choices is List && choices.isNotEmpty) {
          final dynamic first = choices.first;
          if (first is Map) {
            final dynamic message = first['message'];
            if (message is Map) {
              final dynamic content = message['content'];
              if (content is String && content.trim().isNotEmpty) {
                return content.trim();
              }
              if (content is List) {
                final List<String> parts = <String>[];
                for (final dynamic part in content) {
                  if (part is Map && part['text'] is String) {
                    parts.add(part['text'] as String);
                  }
                }
                if (parts.isNotEmpty) return parts.join('\n').trim();
              }
            }
            final dynamic t = first['text'];
            if (t is String && t.trim().isNotEmpty) return t.trim();
          }
        }
      }
    } catch (_) {
      // الرد ممكن يكون نص عادي مش JSON
    }
    final String plain = raw.trim();
    return plain.isEmpty ? null : plain;
  }
}

/// نتيجة سؤال المساعد: إما نص الرد، أو سبب الفشل بالعربي.
class AiReply {
  const AiReply({
    this.text,
    this.error,
    this.retryable = false,
    this.offline = false,
  });

  final String? text;
  final String? error;
  final bool retryable;
  final bool offline;
}

/// خطأ HTTP من السيرفر، شايل الكود والرد عشان نعرف نقول السبب.
class AiHttpError implements Exception {
  AiHttpError(this.status, this.body);
  final int status;
  final String body;

  @override
  String toString() => 'AiHttpError($status)';
}

// ============================ أوامر التشغيل ============================

class JrCommand {
  const JrCommand(this.kind, {this.amount, this.query});
  final String kind;
  final int? amount;
  final String? query;
}

class JrCmds {
  static const List<String> _fillers = <String>[
    'لي',
    'لى',
    'فيديو',
    'الفيديو',
    'اغنيه',
    'الاغنيه',
    'اغنية',
    'ملف',
    'الملف',
    'مقطع',
    'المقطع',
    'فيلم',
    'الفيلم',
  ];

  static String digits(String s) {
    const String ar = '٠١٢٣٤٥٦٧٨٩';
    const String fa = '۰۱۲۳۴۵۶۷۸۹';
    final StringBuffer b = StringBuffer();
    for (final int r in s.runes) {
      final String ch = String.fromCharCode(r);
      final int a = ar.indexOf(ch);
      if (a >= 0) {
        b.write(a);
        continue;
      }
      final int f = fa.indexOf(ch);
      if (f >= 0) {
        b.write(f);
        continue;
      }
      b.write(ch);
    }
    return b.toString();
  }

  static double? numOf(String s) {
    final RegExpMatch? m = RegExp(r'\d+(?:\.\d+)?').firstMatch(s);
    if (m == null) return null;
    return double.tryParse(m.group(0) ?? '');
  }

  static JrCommand? parse(String raw) {
    String t = digits(AiChat.normalize(raw));
    t = t.replaceAll('يا jr', ' ');
    t = t.replaceAll('يا مساعد', ' ');
    t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (t.isEmpty || t.length > 90) return null;

    bool st(List<String> v) => v.any((String k) => t.startsWith(k));
    bool ct(List<String> v) => v.any((String k) => t.contains(k));

    if (ct(<String>[
      'اللي كنت بتسمعه',
      'اللي كنت بتشغله',
      'اللي كنت شغله',
      'من حيث وقفت',
      'اخر حاجه شغلتها',
      'اخر حاجة شغلتها',
    ])) {
      return const JrCommand('last');
    }

    if (st(<String>['وقف', 'اوقف', 'بطل', 'اسكت', 'اقفل'])) {
      if (t.contains('الصوت')) return const JrCommand('mute');
      return const JrCommand('pause');
    }
    if (ct(<String>['وقف التشغيل', 'وقف الفيديو', 'وقف الاغنيه'])) {
      return const JrCommand('pause');
    }

    if (ct(<String>[
      'اللي بعده',
      'الملف اللي بعد',
      'اللي بعد كده',
      'بعد كده',
      'التالي',
      'اللي جاي',
    ])) {
      return const JrCommand('next');
    }
    if (ct(<String>[
      'اللي قبله',
      'الملف اللي قبل',
      'اللي قبل كده',
      'السابق',
      'اللي فات',
    ])) {
      return const JrCommand('prev');
    }

    if (st(<String>['قدم', 'اتقدم', 'تقدم']) || ct(<String>['لقدام'])) {
      final double? n = numOf(t);
      return JrCommand('fwd', amount: n == null ? 10 : n.round());
    }
    if (st(<String>['رجع', 'ارجع', 'ترجع']) || ct(<String>['لورا'])) {
      final double? n = numOf(t);
      if (n == null && ct(<String>['تشغيل', 'شغل', 'كمل'])) {
        return const JrCommand('resume');
      }
      return JrCommand('back', amount: n == null ? 10 : n.round());
    }

    if (ct(<String>['الصوت', 'صوت'])) {
      final double? n = numOf(t);
      if (ct(<String>['علي', 'ارفع', 'زود', 'كبر'])) {
        return const JrCommand('volup');
      }
      if (ct(<String>['وطي', 'قلل', 'نزل', 'صغر'])) {
        return const JrCommand('voldown');
      }
      if (n != null) return JrCommand('volset', amount: n.round());
    }

    if (ct(<String>['السرعه', 'سرعه'])) {
      final double? n = numOf(t);
      if (n != null) return JrCommand('speed', amount: (n * 100).round());
      if (ct(<String>['سرع', 'زود'])) return const JrCommand('speed', amount: 150);
      if (ct(<String>['بطئ', 'بطء', 'قلل'])) {
        return const JrCommand('speed', amount: 75);
      }
    }

    if (t == 'شغل' || t == 'شغله' || st(<String>['كمل', 'استمر', 'شغل تاني'])) {
      return const JrCommand('resume');
    }

    const List<String> verbs = <String>[
      'شغللي',
      'شغل',
      'افتح',
      'ابدا',
      'هات',
    ];
    for (final String v in verbs) {
      if (t.startsWith(v)) {
        String q = t.substring(v.length).trim();
        bool changed = true;
        while (changed) {
          changed = false;
          for (final String f in _fillers) {
            if (q == f) {
              q = '';
              changed = true;
            } else if (q.startsWith('$f ')) {
              q = q.substring(f.length + 1).trim();
              changed = true;
            }
          }
        }
        if (q.isEmpty) return const JrCommand('resume');
        return JrCommand('play', query: q);
      }
    }
    return null;
  }
}

class JrSearch {
  static String norm(String s) {
    String t = s.toLowerCase();
    final int dot = t.lastIndexOf('.');
    if (dot > 0) t = t.substring(0, dot);
    t = t.replaceAll(RegExp(r'[\u064B-\u0652\u0640]'), '');
    t = t.replaceAll('أ', 'ا');
    t = t.replaceAll('إ', 'ا');
    t = t.replaceAll('آ', 'ا');
    t = t.replaceAll('ى', 'ي');
    t = t.replaceAll('ة', 'ه');
    t = t.replaceAll(RegExp(r'[^0-9a-z\u0600-\u06FF ]'), ' ');
    t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
    return t;
  }

  static int scoreOf(MediaItem it, String q) {
    final String name = norm(it.name);
    final String query = norm(q);
    if (query.isEmpty) return 0;
    int score = 0;
    if (name.contains(query)) score += 100;
    for (final String tk in query.split(' ')) {
      if (tk.length < 2) continue;
      if (name.contains(tk)) score += 10;
    }
    return score;
  }

  static List<MediaItem> topTies(List<MediaItem> items, String q) {
    int best = 0;
    for (final MediaItem it in items) {
      final int s = scoreOf(it, q);
      if (s > best) best = s;
    }
    if (best == 0) return <MediaItem>[];
    final List<MediaItem> ties =
        items.where((MediaItem it) => scoreOf(it, q) == best).toList();
    ties.sort((MediaItem a, MediaItem b) => b.modified.compareTo(a.modified));
    return ties;
  }
}

// ============================ جلسة الشات ============================

class ChatMsg {
  ChatMsg(this.text, this.mine, {this.system = false});
  final String text;
  final bool mine;
  final bool system;
}

class ChatSession extends ChangeNotifier {
  ChatSession._();
  static final ChatSession instance = ChatSession._();

  final List<ChatMsg> msgs = <ChatMsg>[];
  bool busy = false;
  bool offline = false;
  String? error;
  String? failed;
  List<MediaItem> pending = <MediaItem>[];

  void clearAll() {
    msgs.clear();
    error = null;
    failed = null;
    pending = <MediaItem>[];
    notifyListeners();
  }

  /// بيبعت الرسالة. بترجع false بس لو الرسالة فاضية أو في رسالة شغالة.
  Future<bool> send(String raw) async {
    final String text = raw.trim();
    if (text.isEmpty || busy) return false;
    // الرسالة بتظهر في الشات فورًا قبل أي شبكة، عشان أول إرسال ميتوهش.
    msgs.add(ChatMsg(text, true));
    busy = true;
    error = null;
    failed = null;
    offline = false;
    notifyListeners();
    final Timer guard = Timer(const Duration(seconds: 80), () {
      if (!busy) return;
      busy = false;
      error = 'المساعد خد وقت أطول من اللازم وماردّش. جرّب تاني.';
      failed = text;
      notifyListeners();
    });
    try {
      if (pending.isNotEmpty) {
        await _pickPending(text);
      } else {
        final JrCommand? cmd = JrCmds.parse(text);
        if (cmd != null) {
          final String reply = await _runCommand(cmd);
          msgs.add(ChatMsg(reply, false, system: true));
        } else {
          await _ask(text);
        }
      }
    } catch (e) {
      error = 'حصلت مشكلة وأنا بنفّذ الطلب: ${jrShort(e)}. جرّب تاني.';
      failed = text;
    } finally {
      guard.cancel();
      busy = false;
      notifyListeners();
    }
    return true;
  }

  /// بيحدّث حالة النت بس، من غير ما يعرض خطأ قبل ما المستخدم يبعت.
  Future<void> refreshOnline() async {
    final bool nowOffline = !await JrNet.online();
    if (nowOffline != offline) {
      offline = nowOffline;
      notifyListeners();
    }
  }

  /// «جرّب تاني»: بيبعت نفس الرسالة اللي فشلت من غير ما يكرّرها في الشات.
  Future<void> retry() async {
    if (busy) return;
    final String? t = failed;
    if (t == null) {
      error = null;
      notifyListeners();
      return;
    }
    busy = true;
    error = null;
    notifyListeners();
    final Timer guard = Timer(const Duration(seconds: 80), () {
      if (!busy) return;
      busy = false;
      error = 'المساعد خد وقت أطول من اللازم وماردّش. جرّب تاني.';
      notifyListeners();
    });
    try {
      final JrCommand? cmd = JrCmds.parse(t);
      if (cmd != null) {
        final String reply = await _runCommand(cmd);
        msgs.add(ChatMsg(reply, false, system: true));
        failed = null;
      } else {
        await _ask(t);
      }
    } catch (e) {
      error = 'حصلت مشكلة وأنا بنفّذ الطلب: ${jrShort(e)}. جرّب تاني.';
      failed = t;
    } finally {
      guard.cancel();
      busy = false;
      notifyListeners();
    }
  }

  Future<void> _ask(String text) async {
    if (AiChat.isIdentityQuestion(text)) {
      msgs.add(ChatMsg(AiChat.identityAnswer, false));
      error = null;
      failed = null;
      notifyListeners();
      return;
    }
    final List<Map<String, String>> history = msgs
        .map((ChatMsg m) => <String, String>{
              'role': m.mine ? 'user' : 'assistant',
              'content': m.text,
            })
        .toList();
    AiReply reply;
    try {
      reply = await AiChat.ask(history);
    } catch (e) {
      reply = AiReply(error: 'خطأ غير متوقع: ${jrShort(e)}');
    }
    final String? out = reply.text;
    if (out == null || out.trim().isEmpty) {
      error = 'المساعد مش قادر يرد — ${reply.error ?? "سبب غير معروف"}. جرّب تاني.';
      failed = text;
      offline = reply.offline;
    } else {
      msgs.add(ChatMsg(out, false));
      error = null;
      failed = null;
      offline = false;
    }
    notifyListeners();
  }

  Future<List<MediaItem>> _library() async {
    if (MediaIndex.all.value.isEmpty) {
      try {
        MediaIndex.all.value = await MediaScanner.scan();
      } catch (_) {}
    }
    return MediaIndex.all.value;
  }

  Future<String> _play(MediaItem item) async {
    final List<MediaItem> lib = await _library();
    final int saved = Store.instance.positionOf(item.path);
    final int at = (saved > 5000 && Store.instance.autoResume) ? saved : 0;
    await PlayerEngine.instance.open(
      item,
      queueItems: lib.isEmpty ? <MediaItem>[item] : lib,
      startAtMs: at,
    );
    if (PlayerEngine.instance.error != null) {
      return 'مش قادر يشغّل «${item.name}».';
    }
    return at > 0
        ? 'شغّلت «${item.name}» من حيث وقفت.'
        : 'شغّلت «${item.name}».';
  }

  Future<String> _resumeLast() async {
    final String? path = Store.instance.lastPath;
    if (path == null) return 'لسه ما شغّلتش حاجة.';
    final MediaItem? item = await itemFromPath(path);
    if (item == null) return 'الملف اللي كنت شغّله مش موجود على الجهاز.';
    return _play(item);
  }

  Future<void> _pickPending(String text) async {
    final List<MediaItem> choices = List<MediaItem>.from(pending);
    pending = <MediaItem>[];
    final String t = AiChat.normalize(text);
    MediaItem? chosen;
    final double? n = JrCmds.numOf(t);
    if (n != null && n >= 1 && n <= choices.length) {
      chosen = choices[n.round() - 1];
    } else {
      for (final MediaItem it in choices) {
        if (t.length > 1 && AiChat.normalize(it.name).contains(t)) {
          chosen = it;
          break;
        }
      }
    }
    if (chosen == null) {
      msgs.add(ChatMsg('تمام، لغيت الاختيار.', false, system: true));
      return;
    }
    msgs.add(ChatMsg(await _play(chosen), false, system: true));
  }

  Future<String> _runCommand(JrCommand c) async {
    final PlayerEngine p = PlayerEngine.instance;
    switch (c.kind) {
      case 'play':
        final List<MediaItem> lib = await _library();
        if (lib.isEmpty) {
          return 'مفيش ملفات في المكتبة لسه. اضغط تحديث في المكتبة الأول.';
        }
        final String q = c.query ?? '';
        final List<MediaItem> ties = JrSearch.topTies(lib, q);
        if (ties.isEmpty) {
          return 'مفيش ملف اسمه «$q» في مكتبتك.';
        }
        if (ties.length > 1) {
          pending = ties.take(5).toList();
          final StringBuffer b =
              StringBuffer('في أكتر من ملف قريب من «$q»، تقصد أنهي واحد؟');
          for (int i = 0; i < pending.length; i++) {
            b.write('\n${i + 1}. ${pending[i].name}');
          }
          return b.toString();
        }
        return _play(ties.first);

      case 'pause':
        if (p.current == null) return 'مفيش حاجة شغالة دلوقتي.';
        await p.pause();
        return 'وقفت التشغيل.';

      case 'resume':
        if (p.current == null) return _resumeLast();
        await p.resume();
        return 'كمّلت التشغيل.';

      case 'fwd':
        if (p.current == null) return 'مفيش حاجة شغالة دلوقتي.';
        await p.skip(c.amount ?? 10);
        return 'قدّمت ${c.amount ?? 10} ثانية.';

      case 'back':
        if (p.current == null) return 'مفيش حاجة شغالة دلوقتي.';
        await p.skip(-(c.amount ?? 10));
        return 'رجّعت ${c.amount ?? 10} ثانية.';

      case 'next':
        if (p.current == null) return 'مفيش حاجة شغالة دلوقتي.';
        if (p.queue.length < 2) return 'مفيش ملف تاني في القائمة.';
        await p.next(auto: false);
        return 'شغّلت اللي بعده: «${p.current?.name ?? ''}».';

      case 'prev':
        if (p.current == null) return 'مفيش حاجة شغالة دلوقتي.';
        if (p.queue.length < 2) return 'مفيش ملف قبل كده في القائمة.';
        await p.previous();
        return 'رجعت لـ «${p.current?.name ?? ''}».';

      case 'volup':
        await p.setVolume((p.volume + 0.2).clamp(0.0, 1.0).toDouble());
        return 'الصوت بقى ${(p.volume * 100).round()}%.';

      case 'voldown':
        await p.setVolume((p.volume - 0.2).clamp(0.0, 1.0).toDouble());
        return 'الصوت بقى ${(p.volume * 100).round()}%.';

      case 'mute':
        await p.setVolume(0);
        return 'كتمت الصوت.';

      case 'volset':
        final double v = ((c.amount ?? 100).toDouble() / 100).clamp(0.0, 1.0);
        await p.setVolume(v);
        return 'الصوت بقى ${(p.volume * 100).round()}%.';

      case 'speed':
        final double s = ((c.amount ?? 100).toDouble() / 100).clamp(0.5, 2.0);
        await p.setSpeed(s);
        return 'السرعة بقت ${s.toStringAsFixed(2)}×.';

      case 'last':
        return _resumeLast();
    }
    return 'مش فاهم الأمر ده.';
  }
}

// ============================ شاشة الشات ============================

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen>
    with SingleTickerProviderStateMixin {
  final ChatSession _s = ChatSession.instance;
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final SpeechToText _speech = SpeechToText();

  bool _listening = false;
  bool _speechReady = false;
  int _lastCount = 0;

  late final AnimationController _flow = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat();

  @override
  void initState() {
    super.initState();
    _s.addListener(_onSession);
    _lastCount = _s.msgs.length;
    _scrollDown();
    _s.refreshOnline();
  }

  @override
  void dispose() {
    _s.removeListener(_onSession);
    try {
      _speech.cancel();
    } catch (_) {}
    _flow.dispose();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onSession() {
    if (!mounted) return;
    setState(() {});
    if (_s.msgs.length != _lastCount) {
      _lastCount = _s.msgs.length;
      _scrollDown();
    }
  }

  void _scrollDown() {
    Future<void>.delayed(const Duration(milliseconds: 90), () {
      if (!mounted) return;
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent + 140,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send() async {
    final String text = _input.text.trim();
    if (text.isEmpty || _s.busy) return;
    final bool accepted = await _s.send(text);
    if (!accepted) return; // الكلام بيفضل في الخانة لو مفيش نت
    _input.clear();
    if (_listening) await _stopMic();
  }

  Future<void> _stopMic() async {
    try {
      await _speech.stop();
    } catch (_) {}
    if (mounted) setState(() => _listening = false);
  }

  Future<void> _toggleMic() async {
    if (_listening) {
      await _stopMic();
      return;
    }
    try {
      if (!_speechReady) {
        _speechReady = await _speech.initialize(
          onStatus: (String s) {
            if (!mounted) return;
            if (s == 'done' || s == 'notListening') {
              setState(() => _listening = false);
            }
          },
          onError: (SpeechRecognitionError e) {
            if (!mounted) return;
            setState(() => _listening = false);
          },
        );
      }
      if (!_speechReady) {
        jrToast(context, 'التعرف على الصوت مش متاح على الجهاز ده');
        return;
      }
      setState(() => _listening = true);
      await _speech.listen(
        onResult: (SpeechRecognitionResult r) {
          if (!mounted) return;
          final String heard = r.recognizedWords;
          setState(() {
            _input.text = heard;
            _input.selection =
                TextSelection.collapsed(offset: _input.text.length);
          });
          if (r.finalResult) setState(() => _listening = false);
        },
        listenOptions: SpeechListenOptions(
          localeId: 'ar_EG',
          listenFor: const Duration(seconds: 60),
          pauseFor: const Duration(seconds: 5),
          partialResults: true,
        ),
      );
    } catch (_) {
      if (mounted) setState(() => _listening = false);
      jrToast(context, 'مش قادر يفتح المايك');
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool empty = _s.msgs.isEmpty && !_s.busy && _s.error == null;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: JRBackground(
        child: SafeArea(
          child: Column(
            children: <Widget>[
              _chatHeader(),
              Expanded(child: empty ? _buildEmpty() : _buildList()),
              _inputBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chatHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: C.goldGrad,
              boxShadow: const <BoxShadow>[C.goldGlow],
            ),
            child: const Icon(Icons.auto_awesome_rounded,
                size: 20, color: C.bg),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const GoldText('مساعد JR', size: 16),
                Text(
                  _s.busy ? 'بيكتب...' : 'شات ذكي + يتحكم في المشغّل',
                  style: const TextStyle(fontSize: 10.5, color: C.muted),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'مسح المحادثة',
            onPressed: _s.busy ? null : _s.clearAll,
            icon: const Icon(Icons.delete_outline_rounded,
                size: 20, color: C.muted),
          ),
        ],
      ),
    );
  }

  Widget _buildList() {
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
      itemCount: _s.msgs.length + (_s.busy ? 1 : 0),
      itemBuilder: (BuildContext ctx, int i) {
        if (i >= _s.msgs.length) return const _TypingBubble();
        return _Bubble(msg: _s.msgs[i]);
      },
    );
  }

  Widget _buildEmpty() {
    final List<String> hints = <String>[
      'مين انت؟',
      'شغل فيديو',
      'كمّل اللي كنت بتسمعه',
    ];
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: C.goldGrad,
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: C.gold.withValues(alpha: 0.28),
                    blurRadius: 34,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: const Center(
                child: Text('JR',
                    style: TextStyle(
                        color: C.bg,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1)),
              ),
            ),
            const SizedBox(height: 18),
            const Text('اسأل أي حاجة',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            const Text(
              'اكتب سؤالك، أو قوله «شغل فيديو كذا» وهو يشغّله. المايك شغال كمان.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: C.muted, height: 1.7),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: hints
                  .map((String h) => _Chip(
                        label: h,
                        active: false,
                        onTap: () {
                          if (_s.busy) return;
                          _s.send(h);
                        },
                      ))
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _inputBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (_s.error != null) _errorRow(),
          _capsule(),
        ],
      ),
    );
  }

  Widget _errorRow() {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1210),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: C.danger.withValues(alpha: 0.55)),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            _s.offline ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
            size: 18,
            color: C.danger,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _s.error ?? '',
              style: const TextStyle(
                  fontSize: 11.5, color: C.goldLight, height: 1.5),
            ),
          ),
          TextButton(
            onPressed: _s.busy ? null : _s.retry,
            child: const Text(
              'جرّب تاني',
              style: TextStyle(
                  fontSize: 12, color: C.gold, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  Widget _capsule() {
    return AnimatedBuilder(
      animation: _flow,
      builder: (BuildContext ctx, Widget? child) {
        final double t = _flow.value;
        return Container(
          padding: const EdgeInsets.all(1.6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: LinearGradient(
              colors: const <Color>[
                C.goldDeep,
                C.gold,
                C.goldLight,
                C.gold,
                C.goldDeep,
              ],
              begin: Alignment(-1 + 2 * t, -1),
              end: Alignment(1 - 2 * t, 1),
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: C.gold.withValues(alpha: _listening ? 0.34 : 0.14),
                blurRadius: _listening ? 28 : 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: child,
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF0C0A08),
          borderRadius: BorderRadius.circular(29),
        ),
        padding: const EdgeInsets.fromLTRB(6, 5, 6, 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            _MicButton(listening: _listening, onTap: _toggleMic),
            const SizedBox(width: 2),
            Expanded(
              child: TextField(
                controller: _input,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (String _) => _send(),
                style: const TextStyle(fontSize: 14, height: 1.4),
                decoration: InputDecoration(
                  hintText: _listening ? 'بتسمعك...' : 'اكتب رسالتك...',
                  hintStyle: const TextStyle(color: C.muted, fontSize: 13),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 4),
            GestureDetector(
              onTap: _s.busy ? null : _send,
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: _s.busy ? null : C.goldGrad,
                  color: _s.busy ? C.surface2 : null,
                  boxShadow: _s.busy ? null : const <BoxShadow>[C.goldGlow],
                ),
                child: _s.busy
                    ? const Padding(
                        padding: EdgeInsets.all(11),
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: C.gold),
                      )
                    : const Icon(Icons.arrow_upward_rounded,
                        size: 22, color: C.bg),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MicButton extends StatelessWidget {
  const _MicButton({required this.listening, required this.onTap});
  final bool listening;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color:
              listening ? C.gold.withValues(alpha: 0.18) : Colors.transparent,
          border: Border.all(
            color: listening ? C.gold : C.surface2,
            width: 1.2,
          ),
        ),
        child: Icon(
          listening ? Icons.mic_rounded : Icons.mic_none_rounded,
          size: 21,
          color: listening ? C.gold : C.muted,
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.msg});
  final ChatMsg msg;

  @override
  Widget build(BuildContext context) {
    if (msg.system) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: C.gold.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: C.gold.withValues(alpha: 0.45)),
          ),
          child: Row(
            children: <Widget>[
              const Icon(Icons.check_circle_outline_rounded,
                  size: 16, color: C.gold),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  msg.text,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.6,
                    color: C.goldLight,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final bool mine = msg.mine;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: () {
          Clipboard.setData(ClipboardData(text: msg.text));
          jrToast(context, 'اتنسخ');
        },
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78,
          ),
          decoration: BoxDecoration(
            gradient: mine ? C.goldGrad : C.cardGrad,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(mine ? 18 : 4),
              bottomRight: Radius.circular(mine ? 4 : 18),
            ),
            border: mine
                ? null
                : Border.all(color: C.gold.withValues(alpha: 0.28)),
          ),
          child: Text(
            msg.text,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.65,
              color: mine ? C.bg : C.text,
              fontWeight: mine ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

class _TypingBubble extends StatefulWidget {
  const _TypingBubble();

  @override
  State<_TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<_TypingBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        decoration: BoxDecoration(
          color: C.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: C.gold.withValues(alpha: 0.25)),
        ),
        child: AnimatedBuilder(
          animation: _c,
          builder: (BuildContext ctx, Widget? w) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: List<Widget>.generate(3, (int i) {
                final double phase = (_c.value + i / 3.0) % 1.0;
                final double o = phase < 0.5 ? phase * 2 : (1 - phase) * 2;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2.5),
                  child: Opacity(
                    opacity: 0.25 + 0.75 * o,
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: C.gold,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                );
              }),
            );
          },
        ),
      ),
    );
  }
}