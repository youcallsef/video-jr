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
import 'package:receive_intent/receive_intent.dart' as ri;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await L10n.load();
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
      titleTextStyle: TextStyle(
          color: C.text,
          fontSize: 18,
          fontWeight: FontWeight.w800,
          fontFamily: 'Roboto'), // SHOT-HARNESS: headless renderer has no default font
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

// ============================ اللغة ============================

/// الواجهة بالعربي أو بالإنجليزي. العربي هو الافتراضي، والاختيار بيتحفظ.
class L10n {
  L10n._();

  static final ValueNotifier<bool> english = ValueNotifier<bool>(false);

  static bool get en => english.value;

  static Future<void> load() async {
    try {
      await Store.instance.init();
      english.value = Store.instance.lang == 'en';
    } catch (_) {
      english.value = false;
    }
  }

  static Future<void> setEnglish(bool v) async {
    english.value = v;
    try {
      await Store.instance.setLang(v ? 'en' : 'ar');
    } catch (_) {}
  }

  /// كل نص في الواجهة بالعربي، وبعده المقابل الإنجليزي.
  static const Map<String, String> table = <String, String>{
    'المكتبة': 'Library',
    'القوائم': 'Playlists',
    'المساعد': 'Assistant',
    'الإعدادات': 'Settings',
    'شغّال الآن': 'Playing',
    'متوقف': 'Paused',
    'مكتبتك': 'Your library',
    'كل الفيديو والصوت اللي على تليفونك': 'Every video and audio file on your phone',
    'التطبيق بيقرا ملفات mp4 و mp3 من ذاكرة الموبايل ويعرضها في بطاقات كبيرة، مع بحث وترتيب ومفضلة و«كمّل اللي بدأته».': 'The app reads the media files on your phone and shows them in cards, with search, sorting, favourites and resume where you left off.',
    'قوله «شغل فيديو كذا» وهو يشغّله': 'Say play that video and it starts it',
    'شات ذكي جوه التطبيق بيتحكم في المشغّل: تشغيل بالاسم، وقف، تقديم وترجيع، سرعة، صوت، والملف اللي بعده. وبيفهم بالمايك كمان.': 'A chat inside the app that drives the player: play by name, stop, seek, speed, volume and next file. It listens to your voice too.',
    'الشكل': 'Look',
    'أسود وذهبي، بتدرّج بيتحرك': 'Black and gold, with a moving gradient',
    'واجهة غامقة بتفاصيل ذهبية ناعمة، مشغّل بإيماءات، ترجمة بحجم ولون، وقوائم تشغيل.': 'Dark interface with soft gold details, gesture controls, subtitle size and colour, and playlists.',
    'تخطي': 'Skip',
    'ابدأ': 'Start',
    'التالي': 'Next',
    'فيديو': 'Video',
    'صوت': 'Audio',
    'أخرى': 'Other',
    'ملف من برّه التطبيق': 'File from another app',
    '0 م.ب': '0 MB',
    'الأحدث': 'Newest',
    'الاسم': 'Name',
    'الأكبر حجماً': 'Largest',
    'الأطول': 'Longest',
    'تكرار الملف': 'Repeat one',
    'تكرار الكل': 'Repeat all',
    'بدون تكرار': 'No repeat',
    'الصيغة دي مش مدعومة على الجهاز': 'This format is not supported on this device',
    'مش قادر يشغّل الملف ده': 'Cannot play this file',
    'حصل خطأ في التشغيل': 'Playback error',
    'كمّل من حيث وقفت': 'Resume where you stopped',
    'من البداية': 'From the start',
    'المفضلة': 'Favourites',
    'استبعاد الصغير': 'Hide small files',
    'مكتبتي': 'My library',
    'دوّر على فيديو أو أغنية...': 'Search for a video or a song...',
    'مفيش فيديوهات هنا': 'No videos here',
    'مفيش ملفات صوت هنا': 'No audio files here',
    'مفيش صيغ تانية هنا': 'No other formats here',
    'افتح التخزين الداخلي وشوف مجلدات الفيديو': 'Open internal storage and look in the video folders',
    'افتح التخزين الداخلي وشوف مجلدات الصوت': 'Open internal storage and look in the audio folders',
    'الصيغ القديمة زي avi و wmv و mpg بتظهر هنا': 'Older formats like avi, wmv and mpg show up here',
    'جرّب تشيل فلتر المفضلة': 'Try removing the favourites filter',
    'التخزين الداخلي': 'Internal storage',
    'من غير إذن الإشعارات مش هيظهر شريط التحكم في التشغيل برّه التطبيق. ': 'Without the notification permission the playback controls will not show outside the app. ',
    'تقدر تفتحه من إعدادات التطبيق في أي وقت.': 'You can turn it on from the app settings at any time.',
    'محتاج إذن الملفات': 'File permission needed',
    'الإذن مرفوض. افتح إعدادات التطبيق وفعّل «الصور والفيديو» و«الصوت»، وبعدها ارجع هنا.': 'Permission denied. Open the app settings, allow Photos and videos and Audio, then come back here.',
    'عشان التطبيق يلاقي الفيديوهات والأغاني على الموبايل.': 'So the app can find the videos and songs on your phone.',
    'افتح الإعدادات': 'Open settings',
    'اسمح بالوصول': 'Allow access',
    'كمّل اللي بدأته': 'Continue what you started',
    'لسه ما بدأتش': 'Nothing started yet',
    'تشغيل': 'Play',
    'شيله من المفضلة': 'Remove from favourites',
    'ضيفه للمفضلة': 'Add to favourites',
    'ضيفه لقائمة تشغيل': 'Add to a playlist',
    'إعادة تسمية': 'Rename',
    'تفاصيل الملف': 'File details',
    'حذف من الجهاز': 'Delete from device',
    'إلغاء': 'Cancel',
    'تمام': 'OK',
    'ضيفه لقائمة': 'Add to a playlist',
    'مفيش قوائم لسه — اعمل واحدة من هنا': 'No playlists yet. Make one here.',
    'قائمة جديدة': 'New playlist',
    'اسم القائمة': 'Playlist name',
    'الاسم الجديد': 'New name',
    'غيّر': 'Change',
    'الاسم اتغيّر': 'Name changed',
    'مش قادر يغيّر الاسم': 'Cannot change the name',
    'حذف الملف؟': 'Delete the file?',
    'احذف': 'Delete',
    'اتحذف': 'Deleted',
    'مش قادر يمسح الملف': 'Cannot delete the file',
    'النوع': 'Type',
    'فيديو mp4': 'Video mp4',
    'صوت mp3': 'Audio mp3',
    'الحجم': 'Size',
    'آخر تعديل': 'Last modified',
    'المدة': 'Duration',
    'لسه ما اتشغّلش': 'Not played yet',
    'المسار': 'Path',
    'الملف ده مش mp4 ولا mp3': 'This file is neither mp4 nor mp3',
    'مش قادر يقرا الملف': 'Cannot read the file',
    'مجلد': 'Folder',
    'التخزين': 'Storage',
    'فلتر في المجلد ده...': 'Filter this folder...',
    'ذاكرة الجهاز': 'Device storage',
    'التنزيلات': 'Downloads',
    'الأفلام': 'Movies',
    'الموسيقى': 'Music',
    'واتساب': 'WhatsApp',
    'المجلد فاضي': 'This folder is empty',
    'الملف فاضي أو صيغته مش مفهومة': 'The file is empty or its format is not understood',
    'مش قادر يقرا ملف الترجمة': 'Cannot read the subtitle file',
    'ملف صوتي': 'Audio file',
    'ترجمة': 'Subtitles',
    'وقف التشغيل': 'Stop playback',
    'التبديل لملف تاني': 'Switch to another file',
    'الملفات اللي بعدها': 'Up next',
    'تقديم ٣٠ ثانية': 'Forward 30 seconds',
    'ترجيع ٣٠ ثانية': 'Back 30 seconds',
    'من الأول': 'From the beginning',
    'سرعة التشغيل': 'Playback speed',
    'تحميل ملف ترجمة': 'Load a subtitle file',
    'شكل الترجمة': 'Subtitle look',
    'إغلاق الترجمة': 'Turn subtitles off',
    'مستوى الصوت': 'Volume',
    'خروج من الشاشة الكاملة': 'Exit fullscreen',
    'شاشة كاملة': 'Fullscreen',
    'الترجمة اتشالت': 'Subtitles removed',
    'الملفات اللي في القائمة': 'Files in the queue',
    'مفيش ملفات تانية في القائمة': 'No other files in the queue',
    'تصفح مجلدات الفيديو والصوت': 'Browse video and audio folders',
    'خلفية: شغالة': 'Background: on',
    'خلفية: مقفولة': 'Background: off',
    'خروج': 'Exit',
    'التشغيل في الخلفية اتفعّل — الصوت هيكمّل والشاشة مقفولة.': 'Background playback is on. The sound keeps going with the screen off.',
    'التشغيل في الخلفية اتقفل — التشغيل هيقف لما تقفل الشاشة.': 'Background playback is off. Playback stops when the screen locks.',
    'تم': 'Done',
    'إنشاء': 'Create',
    'القوائم والمفضلة': 'Playlists and favourites',
    'دوس على القلب في أي ملف يتحفظ هنا': 'Tap the heart on any file and it lands here',
    'اعمل قائمة وسمّيها زي ما تحب': 'Make a playlist and name it whatever you like',
    'قائمة': 'Playlist',
    'القائمة فاضية — دوس + عشان تضيف ملفات': 'This playlist is empty. Tap + to add files.',
    'يسألك قبل ما يبدأ لو فيه موضع محفوظ': 'Asks you before starting when a saved position exists',
    'شغّل اللي بعده تلقائي': 'Play the next file automatically',
    'لما الملف يخلص ينتقل للي بعده': 'Moves on to the next file when one ends',
    'سرعة التشغيل الافتراضية': 'Default playback speed',
    'لو الملف صوته واطي، ارفع صوت الموبايل نفسه — التطبيق بيشتغل لأقصى مستوى من غير تشويه.': 'If a file sounds quiet, raise the phone volume itself. The app plays at full level without distorting.',
    'حجم خط الترجمة': 'Subtitle text size',
    'لون الترجمة': 'Subtitle colour',
    'استبعاد الملفات الصغيرة': 'Hide small files',
    'حد الحجم': 'Size limit',
    'مسح مواضع التوقف': 'Clear resume positions',
    'بيرجّع كل الملفات للبداية': 'Sends every file back to the start',
    'اتمسحت': 'Cleared',
    'مشغّل فيديو وصوت — mp4 و mp3': 'Video and audio player',
    'المساعد خد وقت أطول من اللازم وماردّش. جرّب تاني.': 'The assistant took too long to answer. Try again.',
    'مفيش حاجة شغالة دلوقتي.': 'Nothing is playing right now.',
    'وقفت التشغيل.': 'Stopped.',
    'حصلت مشكلة في الاتصال': 'There was a connection problem',
    'مفيش نت دلوقتي. جرّب تاني.': 'No connection right now. Try again.',
    'مش قادر أرد دلوقتي. جرّب تاني.': 'Cannot answer right now. Try again.',
    'لسه ما شغّلتش حاجة.': 'You have not played anything yet.',
    'الملف اللي كنت شغّله مش موجود على الجهاز.': 'The file you played is no longer on the device.',
    'تمام، لغيت الاختيار.': 'Fine, choice cancelled.',
    'مفيش ملفات في المكتبة لسه. اضغط تحديث في المكتبة الأول.': 'There are no files in the library yet. Refresh the library first.',
    'كمّلت التشغيل.': 'Playing again.',
    'مفيش ملف تاني في القائمة.': 'No other file in the queue.',
    'مفيش ملف قبل كده في القائمة.': 'No earlier file in the queue.',
    'كتمت الصوت.': 'Muted.',
    'مش فاهم الأمر ده.': 'I did not get that command.',
    'التعرف على الصوت مش متاح على الجهاز ده': 'Voice input is not available on this device',
    'مش قادر يفتح المايك': 'Cannot open the microphone',
    'مساعد JR': 'JR assistant',
    'بيكتب...': 'Typing...',
    'شات ذكي + يتحكم في المشغّل': 'Smart chat that also drives the player',
    'مسح المحادثة': 'Clear the chat',
    'مين انت؟': 'Who are you?',
    'شغل فيديو': 'Play a video',
    'كمّل اللي كنت بتسمعه': 'Resume what you were listening to',
    'اسأل أي حاجة': 'Ask me anything',
    'اكتب سؤالك، أو قوله «شغل فيديو كذا» وهو يشغّله. المايك شغال كمان.': 'Type your question, or say play that video and it starts it. The mic works too.',
    'جرّب تاني': 'Try again',
    'بتسمعك...': 'Listening...',
    'اكتب رسالتك...': 'Type your message...',
    'التشغيل': 'Playback',
    'الصوت': 'Audio',
    'الترجمة': 'Subtitles',
    'اتنسخ': 'Copied',
    'اللغة': 'Language',
    'واجهة إنجليزية': 'English interface',
    'بتتحول الواجهة كلها للإنجليزي وتفضل كده بعد ما تقفل التطبيق': 'Switches the whole interface to English and keeps it after you close the app',
    'أنا مشغل فيديو JR المتطور.': 'I am the Video JR player.',
    'أهلاً بيك 👋 أنا مساعد JR. قولي عايز تشغّل إيه وأنا أشغّله، أو اسألني أي حاجة.': 'Hey there 👋 I am the JR assistant. Tell me what to play and I will start it, or ask me anything.',
    'أهلاً يا صاحبي 😄 عامل إيه؟ عندك ملف عايز تشغّله ولا نسأل في حاجة؟': 'Hey 😄 how are you doing? Got a file to play, or just here to chat?',
    'نوّرت 👋 أنا هنا لو عايز تشغّل فيديو أو أغنية، أو لو حابب نتكلم.': 'Welcome 👋 I am here if you want to play a video or a song, or just to talk.',
    'أنا تمام الحمد لله 😄 وانت عامل إيه؟ قولي محتاج إيه وأنا معاك.': 'All good here 😄 how about you? Tell me what you need.',
    'كله تمام، شغال ومستنيك. تحب تشغّل حاجة من مكتبتك؟': 'All good, ready when you are. Want to play something from your library?',
    'العفو يا صاحبي 🙂 أي حاجة تانية أنا هنا.': 'Any time 🙂 I am here if you need anything else.',
    'ولا يهمك، تحت أمرك في أي وقت.': 'No worries, anytime.',
    'سلام يا صاحبي 👋 لو رجعت أنا هنا.': 'See you 👋 I am here when you come back.',
    'مع السلامة، تصبح على خير 🙂': 'Goodbye, good night 🙂',
    'تمام 👌 تحب نعمل إيه دلوقتي؟': 'Alright 👌 what shall we do now?',
    'ماشي، قولي وأنا معاك.': 'Okay, tell me and I am with you.',
    'وقفت عند {}': 'Stopped at {}',
    '{} ملف فيديو وصوت على الجهاز': '{} video and audio files on this device',
    '{} ك.ب': '{} KB',
    '{} م.ب': '{} MB',
    '{} ج.ب': '{} GB',
    'اتضاف لقائمة "{}"': 'Added to the playlist "{}"',
    'هيتحذف "{}" من ذاكرة الموبايل نهائيًا، ومش هينفع نرجّعه.': '"{}" will be deleted from the phone for good and cannot be brought back.',
    'الصيغة دي مش مدعومة على الجهاز — «{}». جرّب تحوّلها لـ mp4.': 'This format is not supported on this device: "{}". Try converting it to mp4.',
    'مش قادر يشغّل «{}» — يمكن الملف تالف أو اتحرك من مكانه.': 'Cannot play "{}". The file may be damaged or moved.',
    'اتحمّل {} سطر ترجمة': 'Loaded {} subtitle lines',
    'تكرار: {}': 'Repeat: {}',
    'المفضلة ({})': 'Favourites ({})',
    'قوائم التشغيل ({})': 'Playlists ({})',
    '{} ملف': '{} files',
    'يخفي مقاطع أقل من {} ك.ب': 'Hides clips under {} KB',
    'حصلت مشكلة وأنا بنفّذ الطلب: {}. جرّب تاني.': 'Something went wrong while doing that: {}. Try again.',
    'مش قادر يشغّل «{}».': 'Cannot play "{}".',
    'شغّلت «{}» من حيث وقفت.': 'Playing "{}" from where you stopped.',
    'شغّلت «{}».': 'Playing "{}".',
    'مفيش ملف اسمه «{}» في مكتبتك.': 'No file named "{}" in your library.',
    'في أكتر من ملف قريب من «{}»، تقصد أنهي واحد؟': 'More than one file matches "{}". Which one did you mean?',
    'قدّمت {} ثانية.': 'Skipped forward {} seconds.',
    'رجّعت {} ثانية.': 'Skipped back {} seconds.',
    'شغّلت اللي بعده: «{}».': 'Playing the next one: "{}".',
    'رجعت لـ «{}».': 'Back to "{}".',
    'الصوت بقى {}%.': 'Volume is now {}%.',
    'السرعة بقت {}×.': 'Speed is now {}x.',
  };
}

/// نص الواجهة: العربي زي ما هو، والإنجليزي من الجدول.
String tr(String ar) {
  if (!L10n.en) return ar;
  return L10n.table[ar] ?? ar;
}

/// نفس الحكاية بس لنص فيه متغيرات: المتغيرات بتتحط مكان {} بالترتيب.
String trf(String ar, List<Object> args) {
  String out = L10n.en ? (L10n.table[ar] ?? ar) : ar;
  for (int i = 0; i < args.length; i++) {
    out = out.replaceFirst('{}', '${args[i]}');
  }
  return out;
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
    return ValueListenableBuilder<bool>(
      valueListenable: L10n.english,
      builder: (BuildContext ctx, bool en, Widget? _) {
        return MaterialApp(
          title: 'Video JR',
          debugShowCheckedModeBanner: false,
          theme: jrTheme(),
          locale: Locale(en ? 'en' : 'ar'),
          supportedLocales: <Locale>[Locale('ar'), Locale('en')],
          localizationsDelegates: <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (BuildContext context, Widget? child) {
            return Directionality(
              textDirection: en ? TextDirection.ltr : TextDirection.rtl,
              child: child ?? SizedBox.shrink(),
            );
          },
          // من غير const: عشان تغيير اللغة يعيد بناء الشجرة كلها فورًا
          home: _Bootstrap(),
        );
      },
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
    // من غير const: تغيير اللغة لازم يعيد بناء الشاشات كلها عشان
    // كل النصوص تتغيّر مرة واحدة من غير ما المستخدم يدوس تاني.
    final List<Widget> screens = <Widget>[
      LibraryScreen(),
      PlaylistsScreen(),
      ChatScreen(),
      SettingsScreen(),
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
      _NavItem(tr('المكتبة'), Icons.video_library_rounded),
      _NavItem(tr('القوائم'), Icons.queue_music_rounded),
      _NavItem(tr('المساعد'), Icons.auto_awesome_rounded),
      _NavItem(tr('الإعدادات'), Icons.tune_rounded),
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
                          p.isPlaying ? tr('شغّال الآن') : tr('متوقف'),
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
  _WelcomeSlide({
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

  static List<_WelcomeSlide> _slides = <_WelcomeSlide>[
    _WelcomeSlide(
      icon: Icons.video_library_rounded,
      badge: tr('مكتبتك'),
      title: tr('كل الفيديو والصوت اللي على تليفونك'),
      body:
          tr('التطبيق بيقرا ملفات mp4 و mp3 من ذاكرة الموبايل ويعرضها في بطاقات كبيرة، مع بحث وترتيب ومفضلة و«كمّل اللي بدأته».'),
    ),
    _WelcomeSlide(
      icon: Icons.auto_awesome_rounded,
      badge: tr('المساعد'),
      title: tr('قوله «شغل فيديو كذا» وهو يشغّله'),
      body:
          tr('شات ذكي جوه التطبيق بيتحكم في المشغّل: تشغيل بالاسم، وقف، تقديم وترجيع، سرعة، صوت، والملف اللي بعده. وبيفهم بالمايك كمان.'),
    ),
    _WelcomeSlide(
      icon: Icons.diamond_rounded,
      badge: tr('الشكل'),
      title: tr('أسود وذهبي، بتدرّج بيتحرك'),
      body:
          tr('واجهة غامقة بتفاصيل ذهبية ناعمة، مشغّل بإيماءات، ترجمة بحجم ولون، وقوائم تشغيل.'),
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
                      child: Text(tr('تخطي'),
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
                  label: _isLast ? tr('ابدأ') : tr('التالي'),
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
      return Scaffold(
        backgroundColor: C.bg,
        body: Center(
          child: CircularProgressIndicator(color: C.gold, strokeWidth: 2.4),
        ),
      );
    }
    if (Store.instance.onboarded) return RootShell();
    return WelcomeScreen();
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

// ==================== الصيغ والتبويبات ====================

/// كل صيغة بتقع في تبويب واحد بس: فيديو، صوت، أو «أخرى».
enum MediaKind { video, audio, other }

/// قوائم الصيغ اللي المكتبة بتقراها، وكل صيغة في تبويب واحد.
class MediaFormats {
  MediaFormats._();

  /// تبويب «فيديو»
  static const Set<String> videoExt = <String>{
    'mp4',
    'm4v',
    'mov',
    'mkv',
    'webm',
    '3gp',
    'ts',
    'flv',
    'f4v',
  };

  /// تبويب «صوت»
  static const Set<String> audioExt = <String>{
    'mp3',
    'm4a',
    'aac',
    'wav',
    'flac',
    'ogg',
    'opus',
    'amr',
    'mka',
  };

  /// تبويب «أخرى»: صيغ ميديا معروفة بس المشغل مش دايمًا بيعرفها.
  static const Set<String> otherExt = <String>{
    'avi',
    'wmv',
    'rmvb',
    'divx',
    'vob',
    'mpg',
    'mpeg',
    '3g2',
    'oga',
    'wma',
  };

  /// اللي بيتعامل كفيديو لما يتفتح من برّه التطبيق.
  static const Set<String> playableVideoExt = <String>{
    ...videoExt,
    ...otherExt,
  };

  static const Set<String> allExt = <String>{
    ...videoExt,
    ...audioExt,
    ...otherExt,
  };

  /// الامتداد بحروف صغيرة، من غير النقطة.
  static String extOf(String path) {
    String p = path;
    final int q = p.indexOf('?');
    if (q >= 0) p = p.substring(0, q);
    final int cut = p.lastIndexOf('/');
    if (cut >= 0) p = p.substring(cut + 1);
    final int dot = p.lastIndexOf('.');
    if (dot < 0 || dot == p.length - 1) return '';
    return p.substring(dot + 1).toLowerCase();
  }

  static bool isMediaPath(String path) => allExt.contains(extOf(path));

  /// التبويب اللي الملف بيتعرض فيه. أي امتداد مش معروف بيروح «أخرى».
  static MediaKind kindOfPath(String path) {
    final String e = extOf(path);
    if (videoExt.contains(e)) return MediaKind.video;
    if (audioExt.contains(e)) return MediaKind.audio;
    return MediaKind.other;
  }

  static MediaKind kindOf(MediaItem item) {
    final String e = extOf(item.path);
    if (e.isNotEmpty) {
      if (videoExt.contains(e)) return MediaKind.video;
      if (audioExt.contains(e)) return MediaKind.audio;
      if (otherExt.contains(e)) return MediaKind.other;
    }
    return item.isVideo ? MediaKind.video : MediaKind.audio;
  }

  static bool isOther(MediaItem item) => kindOf(item) == MediaKind.other;

  static String labelOf(MediaKind k) {
    switch (k) {
      case MediaKind.video:
        return tr('فيديو');
      case MediaKind.audio:
        return tr('صوت');
      case MediaKind.other:
        return tr('أخرى');
    }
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

  /// التبويب اللي الملف بيتعرض فيه: فيديو / صوت / أخرى.
  MediaKind get kind => MediaFormats.kindOf(this);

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

  static const Set<String> _videoExt = MediaFormats.playableVideoExt;
  static const Set<String> _audioExt = MediaFormats.audioExt;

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
      name: name.isEmpty ? tr('ملف من برّه التطبيق') : name,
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

  String get lang => _p?.getString('lang') ?? 'ar';
  Future<void> setLang(String v) async {
    await _p?.setString('lang', v);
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
  if (bytes <= 0) return tr('0 م.ب');
  final double mb = bytes / (1024 * 1024);
  if (mb < 1) {
    return trf('{} ك.ب', <Object>[(bytes / 1024).round()]);
  }
  if (mb < 1024) {
    return trf('{} م.ب', <Object>[mb.toStringAsFixed(mb < 10 ? 1 : 0)]);
  }
  return trf('{} ج.ب', <Object>[(mb / 1024).toStringAsFixed(2)]);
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

  /// SHOT-HARNESS ONLY: when set, scan() returns these items instead of
  /// walking the filesystem (the harness box has no Android storage).
  static List<MediaItem>? shotOverride;

  static Future<List<MediaItem>> scan({int limit = 4000}) async {
    if (shotOverride != null) return List<MediaItem>.from(shotOverride!);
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
              if (!MediaFormats.isMediaPath(p)) continue;
              final bool video =
                  MediaFormats.kindOfPath(p) != MediaKind.audio;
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

List<String> get sortLabels => <String>[
      tr('الأحدث'),
      tr('الاسم'),
      tr('الأكبر حجماً'),
      tr('الأطول'),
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

  /// الملف اتفتح بصيغة المشغل مش بيعرفها (avi و wmv وغيرهم).
  bool unsupported = false;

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
        return tr('تكرار الملف');
      case 2:
        return tr('تكرار الكل');
      default:
        return tr('بدون تكرار');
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
    unsupported = false;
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
      unsupported = MediaFormats.kindOf(item) == MediaKind.other;
      error = unsupported
          ? tr('الصيغة دي مش مدعومة على الجهاز')
          : tr('مش قادر يشغّل الملف ده');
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
      error = tr('مش قادر يشغّل الملف ده');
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
      error = tr('حصل خطأ في التشغيل');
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
  int _tab = 0;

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

  /// الفلاتر العامة (مفضلة / استبعاد الصغير / بحث / ترتيب) قبل تقسيم التبويبات.
  List<MediaItem> get _filtered {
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

  /// تبويبات المكتبة: فيديو / صوت / أخرى — كل نوع في قايمة لوحده.
  static List<String> get _tabLabels =>
      <String>[tr('فيديو'), tr('صوت'), tr('أخرى')];

  MediaKind get _tabKind => MediaKind.values[_tab];

  List<MediaItem> _inTab(List<MediaItem> base, MediaKind k) => base
      .where((MediaItem e) => MediaFormats.kindOf(e) == k)
      .toList();

  List<MediaItem> get _visible => _inTab(_filtered, _tabKind);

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
                  Text(trf('وقفت عند {}', <Object>[fmtDuration(Duration(milliseconds: saved))]),
                      style: const TextStyle(fontSize: 13, color: C.goldLight)),
                  const SizedBox(height: 18),
                  _PillButton(
                    label: tr('كمّل من حيث وقفت'),
                    filled: true,
                    icon: Icons.play_arrow_rounded,
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _start(item, q, saved);
                    },
                  ),
                  const SizedBox(height: 10),
                  _PillButton(
                    label: tr('من البداية'),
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
    final List<MediaItem> base = _filtered;
    final List<MediaItem> items = _inTab(base, _tabKind);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: JRBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: <Widget>[
              _header(),
              _searchBar(),
              _tabsBar(base),
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: <Widget>[
                    _Chip(
                      label: tr('المفضلة'),
                      active: _favOnly,
                      onTap: () => setState(() => _favOnly = !_favOnly),
                    ),
                    const SizedBox(width: 8),
                    _Chip(
                      label: tr('استبعاد الصغير'),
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
                GoldText(tr('مكتبتي'), size: 20),
                const SizedBox(height: 2),
                Text(trf('{} ملف فيديو وصوت على الجهاز', <Object>[_all.length]),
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
                decoration: InputDecoration(
                  hintText: tr('دوّر على فيديو أو أغنية...'),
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

  /// شريط التبويبات: كل تبويب فيه اسمه وعدد ملفاته.
  Widget _tabsBar(List<MediaItem> base) {
    const List<IconData> icons = <IconData>[
      Icons.movie_creation_rounded,
      Icons.audiotrack_rounded,
      Icons.layers_rounded,
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Container(
        height: 46,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          gradient: C.cardGrad,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: C.gold.withValues(alpha: 0.22)),
        ),
        child: Row(
          children: List<Widget>.generate(3, (int i) {
            final MediaKind k = MediaKind.values[i];
            final bool active = i == _tab;
            final int n = _inTab(base, k).length;
            return Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _tab = i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: active ? C.goldGrad : null,
                    borderRadius: BorderRadius.circular(26),
                    boxShadow: active ? const <BoxShadow>[C.goldGlow] : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(icons[i],
                          size: 15, color: active ? C.bg : C.goldLight),
                      const SizedBox(width: 5),
                      Text(
                        _tabLabels[i],
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: active ? C.bg : C.goldLight,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: active
                              ? C.bg.withValues(alpha: 0.18)
                              : C.gold.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '$n',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: active ? C.bg : C.goldLight,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  /// عنوان فاضي لكل تبويب لوحده.
  String _emptyTitle() {
    switch (_tabKind) {
      case MediaKind.video:
        return tr('مفيش فيديوهات هنا');
      case MediaKind.audio:
        return tr('مفيش ملفات صوت هنا');
      case MediaKind.other:
        return tr('مفيش صيغ تانية هنا');
    }
  }

  String _emptyHint() {
    switch (_tabKind) {
      case MediaKind.video:
        return tr('افتح التخزين الداخلي وشوف مجلدات الفيديو');
      case MediaKind.audio:
        return tr('افتح التخزين الداخلي وشوف مجلدات الصوت');
      case MediaKind.other:
        return tr('الصيغ القديمة زي avi و wmv و mpg بتظهر هنا');
    }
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
              Text(_emptyTitle(),
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(
                _favOnly ? tr('جرّب تشيل فلتر المفضلة') : _emptyHint(),
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 12.5, color: C.muted, height: 1.6),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: 200,
                child: _PillButton(
                  label: tr('التخزين الداخلي'),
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
    final bool withResume =
        _last != null && _query.isEmpty && MediaFormats.kindOf(_last!) == _tabKind;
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
            // تبويب الصوت بالطول: سطر لكل ملف. الفيديو و«أخرى» كروت زي ما هي.
            sliver: _tabKind == MediaKind.audio
                ? SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (BuildContext ctx, int i) {
                        final MediaItem item = items[i];
                        return _AudioRow(
                          item: item,
                          onTap: () => _openItem(item),
                          onMenu: () => _actions(item),
                          favourite:
                              Store.instance.favourites.contains(item.path),
                          savedMs: Store.instance.positionOf(item.path),
                        );
                      },
                      childCount: items.length,
                    ),
                  )
                : SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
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
                          favourite:
                              Store.instance.favourites.contains(item.path),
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
      SnackBar(
        content: Text(
          tr('من غير إذن الإشعارات مش هيظهر شريط التحكم في التشغيل برّه التطبيق. ') +
          tr('تقدر تفتحه من إعدادات التطبيق في أي وقت.'),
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
            Text(tr('محتاج إذن الملفات'),
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(
              blocked
                  ? tr('الإذن مرفوض. افتح إعدادات التطبيق وفعّل «الصور والفيديو» و«الصوت»، وبعدها ارجع هنا.')
                  : tr('عشان التطبيق يلاقي الفيديوهات والأغاني على الموبايل.'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: C.muted, height: 1.6),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 200,
              child: _PillButton(
                label: blocked ? tr('افتح الإعدادات') : tr('اسمح بالوصول'),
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
                    Text(tr('كمّل اللي بدأته'),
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
                          ? trf('وقفت عند {}', <Object>[fmtDuration(Duration(milliseconds: saved))])
                          : tr('لسه ما بدأتش'),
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

  /// قناة صغيرة في MainActivity بتعمل الصورة من الفيديو نفسه
  /// (MediaMetadataRetriever) من غير أي حزمة خارجية.
  static const MethodChannel _channel = MethodChannel('cim.video.jr/thumbs');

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
        final String? out =
            await _channel.invokeMethod<String>('frame', <String, dynamic>{
          'path': item.path,
          'outPath': target,
          'timeMs': ms,
          'maxWidth': 512,
          'quality': 72,
        });
        if (out == null || out.isEmpty) continue;
        final File made = File(out);
        if (!await made.exists()) continue;
        if (await made.length() <= 256) continue;
        _done[key] = made.path;
        return made.path;
      } on MissingPluginException {
        break;
      } on PlatformException {
        continue;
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
      if (MediaFormats.kindOf(it) == MediaKind.other) continue;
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
    // الصيغ اللي المشغل مش بيعرفها مش بنحاول نقرا مدتها،
    // عشان المكتبة متتعلقش ورا ملفات مش هتشتغل أصلًا.
    if (MediaFormats.kindOf(item) == MediaKind.other) return 0;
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
                            item.isVideo ? tr('فيديو') : tr('صوت'),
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

/// صف الصوت في تبويب «صوت»: سطر واحد مضغوط لكل ملف،
/// مش كارت كبير زي تبويب الفيديو.
class _AudioRow extends StatelessWidget {
  const _AudioRow({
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(9, 8, 4, 8),
            decoration: BoxDecoration(
              gradient: C.cardGrad,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: C.gold.withValues(alpha: favourite ? 0.60 : 0.18),
                width: favourite ? 1.3 : 1.0,
              ),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    gradient: const LinearGradient(
                      colors: <Color>[Color(0xFF7A5510), C.gold, C.goldLight],
                      begin: Alignment.bottomRight,
                      end: Alignment.topLeft,
                    ),
                  ),
                  child: Icon(
                    item.kind == MediaKind.other
                        ? Icons.layers_rounded
                        : Icons.audiotrack_rounded,
                    size: 21,
                    color: C.bg,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              item.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (favourite)
                            const Padding(
                              padding: EdgeInsets.only(left: 4),
                              child: Icon(Icons.favorite_rounded,
                                  size: 13, color: C.gold),
                            ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: <Widget>[
                          Text(
                            fmtDuration(Duration(milliseconds: dur)),
                            style: const TextStyle(
                                fontSize: 10.5, color: C.goldLight),
                          ),
                          const SizedBox(width: 6),
                          Text('•',
                              style: TextStyle(
                                  fontSize: 10.5,
                                  color: C.muted.withValues(alpha: 0.7))),
                          const SizedBox(width: 6),
                          Text(fmtSize(item.size),
                              style: const TextStyle(
                                  fontSize: 10.5, color: C.muted)),
                        ],
                      ),
                      if (prog > 0) ...<Widget>[
                        const SizedBox(height: 5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: LinearProgressIndicator(
                            value: prog,
                            minHeight: 2.5,
                            backgroundColor: C.surface2,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                                C.gold),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  onPressed: onMenu,
                  icon: const Icon(Icons.more_vert_rounded,
                      size: 18, color: C.goldLight),
                ),
              ],
            ),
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
              label: tr('تشغيل'),
              onTap: () => Navigator.of(ctx).pop('play'),
            ),
            _SheetAction(
              icon: fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              label: fav ? tr('شيله من المفضلة') : tr('ضيفه للمفضلة'),
              onTap: () => Navigator.of(ctx).pop('fav'),
            ),
            _SheetAction(
              icon: Icons.playlist_add_rounded,
              label: tr('ضيفه لقائمة تشغيل'),
              onTap: () => Navigator.of(ctx).pop('playlist'),
            ),
            _SheetAction(
              icon: Icons.drive_file_rename_outline_rounded,
              label: tr('إعادة تسمية'),
              onTap: () => Navigator.of(ctx).pop('rename'),
            ),
            _SheetAction(
              icon: Icons.info_outline_rounded,
              label: tr('تفاصيل الملف'),
              onTap: () => Navigator.of(ctx).pop('details'),
            ),
            const Divider(height: 1, color: C.surface2),
            _SheetAction(
              icon: Icons.delete_outline_rounded,
              label: tr('حذف من الجهاز'),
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
          child: Text(tr('إلغاء'), style: TextStyle(color: C.muted)),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(c.text.trim()),
          child: Text(tr('تمام'),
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
            Padding(
              padding: EdgeInsets.fromLTRB(18, 12, 18, 6),
              child: Text(tr('ضيفه لقائمة'),
                  style:
                      TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            ),
            if (lists.isEmpty)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                child: Text(tr('مفيش قوائم لسه — اعمل واحدة من هنا'),
                    style: TextStyle(fontSize: 12.5, color: C.muted)),
              ),
            ...lists.map((Playlist pl) => _SheetAction(
                  icon: Icons.queue_music_rounded,
                  label: pl.name,
                  onTap: () => Navigator.of(ctx).pop(pl.name),
                )),
            _SheetAction(
              icon: Icons.add_rounded,
              label: tr('قائمة جديدة'),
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
    final String? name = await askName(context, tr('قائمة جديدة'), tr('اسم القائمة'));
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
  jrToast(context, trf('اتضاف لقائمة "{}"', <Object>[target]));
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
      title: Text(tr('إعادة تسمية'), style: TextStyle(fontSize: 16)),
      content: TextField(
        controller: c,
        autofocus: true,
        decoration: InputDecoration(
          hintText: tr('الاسم الجديد'),
          hintStyle: TextStyle(color: C.muted),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(tr('إلغاء'), style: TextStyle(color: C.muted)),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(c.text.trim()),
          child: Text(tr('غيّر'),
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
    if (context.mounted) jrToast(context, tr('الاسم اتغيّر'));
  } catch (_) {
    if (context.mounted) jrToast(context, tr('مش قادر يغيّر الاسم'));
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
      title: Text(tr('حذف الملف؟'), style: TextStyle(fontSize: 16)),
      content: Text(
        trf('هيتحذف "{}" من ذاكرة الموبايل نهائيًا، ومش هينفع نرجّعه.', <Object>[item.name]),
        style: const TextStyle(fontSize: 13, height: 1.6),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(tr('إلغاء'), style: TextStyle(color: C.muted)),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(tr('احذف'),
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
    if (context.mounted) jrToast(context, tr('اتحذف'));
  } catch (_) {
    if (context.mounted) jrToast(context, tr('مش قادر يمسح الملف'));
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
      title: Text(tr('تفاصيل الملف'), style: TextStyle(fontSize: 16)),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            detailRow(tr('الاسم'), item.name),
            detailRow(tr('النوع'), item.isVideo ? tr('فيديو mp4') : tr('صوت mp3')),
            detailRow(tr('الحجم'), fmtSize(size)),
            detailRow(tr('آخر تعديل'),
                '${mod.year}/${two(mod.month)}/${two(mod.day)}  ${two(mod.hour)}:${two(mod.minute)}'),
            detailRow(
                tr('المدة'),
                item.durationMs > 0
                    ? fmtDuration(Duration(milliseconds: item.durationMs))
                    : tr('لسه ما اتشغّلش')),
            detailRow(tr('المسار'), item.path),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(tr('تمام'), style: TextStyle(color: C.gold)),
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
      jrToast(context, tr('الملف ده مش mp4 ولا mp3'));
      return;
    }
    final MediaItem? item = await itemFromPath(e.path);
    if (!mounted) return;
    if (item == null) {
      jrToast(context, tr('مش قادر يقرا الملف'));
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
    if (e is Directory) return tr('مجلد');
    final String low = e.path.toLowerCase();
    if (low.endsWith('.mp4')) return tr('فيديو');
    if (low.endsWith('.mp3')) return tr('صوت');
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
        title: Text(crumbs.isEmpty ? tr('التخزين') : crumbs.last,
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
                        decoration: InputDecoration(
                          hintText: tr('فلتر في المجلد ده...'),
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
                    label: tr('ذاكرة الجهاز'),
                    active: false,
                    onTap: () => _go('/storage/emulated/0'),
                  ),
                  const SizedBox(width: 8),
                  _Chip(
                    label: tr('التنزيلات'),
                    active: false,
                    onTap: () => _go('/storage/emulated/0/Download'),
                  ),
                  const SizedBox(width: 8),
                  _Chip(
                    label: tr('الأفلام'),
                    active: false,
                    onTap: () => _go('/storage/emulated/0/Movies'),
                  ),
                  const SizedBox(width: 8),
                  _Chip(
                    label: tr('الموسيقى'),
                    active: false,
                    onTap: () => _go('/storage/emulated/0/Music'),
                  ),
                  const SizedBox(width: 8),
                  _Chip(
                    label: tr('واتساب'),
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
                      ? Center(
                          child: Text(tr('المجلد فاضي'),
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
    final String msg = _p.unsupported
        ? trf('الصيغة دي مش مدعومة على الجهاز — «{}». جرّب تحوّلها لـ mp4.',
            <Object>[name])
        : trf('مش قادر يشغّل «{}» — يمكن الملف تالف أو اتحرك من مكانه.',
            <Object>[name]);
    messenger?.showSnackBar(
      SnackBar(
        content: Text(msg),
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
        _toast(tr('الملف فاضي أو صيغته مش مفهومة'));
      } else {
        _toast(trf('اتحمّل {} سطر ترجمة', <Object>[cues.length]));
      }
    } catch (e) {
      _toast(tr('مش قادر يقرا ملف الترجمة'));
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
              item.isVideo ? tr('فيديو') : tr('ملف صوتي'),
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
            tooltip: tr('ترجمة'),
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
              _menuItem('stop', Icons.stop_circle_outlined, tr('وقف التشغيل')),
              _menuItem(
                  'switch', Icons.swap_horiz_rounded, tr('التبديل لملف تاني')),
              _menuItem('queue', Icons.queue_music_rounded, tr('الملفات اللي بعدها')),
              const PopupMenuDivider(),
              _menuItem('fwd', Icons.forward_30_rounded, tr('تقديم ٣٠ ثانية')),
              _menuItem('rew', Icons.replay_30_rounded, tr('ترجيع ٣٠ ثانية')),
              _menuItem('start', Icons.restart_alt_rounded, tr('من الأول')),
              const PopupMenuDivider(),
              _menuItem('speed', Icons.speed_rounded, tr('سرعة التشغيل')),
              _menuItem(
                  'repeat', Icons.repeat_rounded, trf('تكرار: {}', <Object>[_p.repeatLabel])),
              _menuItem('sub', Icons.subtitles_rounded, tr('تحميل ملف ترجمة')),
              if (_cues.isNotEmpty)
                _menuItem(
                    'substyle', Icons.format_size_rounded, tr('شكل الترجمة')),
              if (_cues.isNotEmpty)
                _menuItem(
                    'suboff', Icons.subtitles_off_rounded, tr('إغلاق الترجمة')),
              const PopupMenuDivider(),
              _menuItem('volume', Icons.volume_up_rounded, tr('مستوى الصوت')),
              if (item.isVideo)
                _menuItem(
                  'full',
                  Icons.fullscreen_rounded,
                  _fullscreen ? tr('خروج من الشاشة الكاملة') : tr('شاشة كاملة'),
                ),
              _menuItem('details', Icons.info_outline_rounded, tr('تفاصيل الملف')),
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
        _toast(tr('الترجمة اتشالت'));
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
              Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(tr('الملفات اللي في القائمة'),
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              ),
              if (q.isEmpty)
                Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(tr('مفيش ملفات تانية في القائمة'),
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
                  label: tr('تصفح مجلدات الفيديو والصوت'),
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
                    Text(tr('مستوى الصوت'),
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
                label: _bg ? tr('خلفية: شغالة') : tr('خلفية: مقفولة'),
                active: _bg,
                onTap: _toggleBackground,
              ),
              if (item.isVideo)
                _MiniChip(
                  label: _fullscreen ? tr('خروج') : tr('شاشة كاملة'),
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
        ? tr('التشغيل في الخلفية اتفعّل — الصوت هيكمّل والشاشة مقفولة.')
        : tr('التشغيل في الخلفية اتقفل — التشغيل هيقف لما تقفل الشاشة.'));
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
              Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Text(tr('سرعة التشغيل'),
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
                    Text(tr('شكل الترجمة'),
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 16),
                    Row(
                      children: <Widget>[
                        Text(tr('الحجم'),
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
                      label: tr('تم'),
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
    // مقاس ثابت 40×40: IconButton الافتراضي في Material 3 بيحجز 48 نقطة
    // لكل زر، فصف التحكم في المشغّل كان بيطلع برّه الشاشة على الموبايلات
    // الضيقة (360 نقطة). الستة أزرار + زر التشغيل بيدخلوا من 334 نقطة وطالع.
    return SizedBox(
      width: 40,
      height: 40,
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Center(
            child: Icon(icon,
                size: size, color: active ? C.accent : Colors.white),
          ),
        ),
      ),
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
        title: Text(tr('قائمة جديدة'), style: TextStyle(fontSize: 16)),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: InputDecoration(
            hintText: tr('اسم القائمة'),
            hintStyle: TextStyle(color: C.muted),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(tr('إلغاء'), style: TextStyle(color: C.muted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(c.text.trim()),
            child: Text(tr('إنشاء'), style: TextStyle(color: C.accent)),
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
        title: Text(tr('القوائم والمفضلة')),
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
          _SectionTitle(trf('المفضلة ({})', <Object>[_favs.length])),
          if (_favs.isEmpty)
            _EmptyLine(tr('دوس على القلب في أي ملف يتحفظ هنا'))
          else
            _PathList(paths: _favs, onChanged: _reload),
          const SizedBox(height: 18),
          _SectionTitle(trf('قوائم التشغيل ({})', <Object>[_lists.length])),
          if (_lists.isEmpty)
            _EmptyLine(tr('اعمل قائمة وسمّيها زي ما تحب'))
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
                    subtitle: Text(trf('{} ملف', <Object>[pl.paths.length]),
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
        : Playlist(name: tr('قائمة'), paths: <String>[]);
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
          ? Center(
              child: Text(tr('القائمة فاضية — دوس + عشان تضيف ملفات'),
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
      appBar: AppBar(title: Text(tr('الإعدادات'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 30),
        children: <Widget>[
          _SectionTitle(tr('اللغة')),
          _Card(children: <Widget>[
            _SwitchRow(
              title: tr('واجهة إنجليزية'),
              subtitle: tr('بتتحول الواجهة كلها للإنجليزي وتفضل كده بعد ما تقفل التطبيق'),
              value: L10n.en,
              onChanged: (bool v) async {
                await L10n.setEnglish(v);
                setState(() {});
              },
            ),
          ]),
          const SizedBox(height: 18),
          _SectionTitle(tr('التشغيل')),
          _Card(children: <Widget>[
            _SwitchRow(
              title: tr('كمّل من حيث وقفت'),
              subtitle: tr('يسألك قبل ما يبدأ لو فيه موضع محفوظ'),
              value: s.autoResume,
              onChanged: (bool v) async {
                await s.setAutoResume(v);
                setState(() {});
              },
            ),
            _SwitchRow(
              title: tr('شغّل اللي بعده تلقائي'),
              subtitle: tr('لما الملف يخلص ينتقل للي بعده'),
              value: s.autoNext,
              onChanged: (bool v) async {
                await s.setAutoNext(v);
                setState(() {});
              },
            ),
            _SliderRow(
              title: tr('سرعة التشغيل الافتراضية'),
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
          _SectionTitle(tr('الصوت')),
          _Card(children: <Widget>[
            _SliderRow(
              title: tr('مستوى الصوت'),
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
            Padding(
              padding: EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: Text(
                tr('لو الملف صوته واطي، ارفع صوت الموبايل نفسه — التطبيق بيشتغل لأقصى مستوى من غير تشويه.'),
                style: TextStyle(fontSize: 11.5, color: C.muted, height: 1.6),
              ),
            ),
          ]),
          const SizedBox(height: 18),
          _SectionTitle(tr('الترجمة')),
          _Card(children: <Widget>[
            _SliderRow(
              title: tr('حجم خط الترجمة'),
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
                  Text(tr('لون الترجمة'),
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
          _SectionTitle(tr('المكتبة')),
          _Card(children: <Widget>[
            _SwitchRow(
              title: tr('استبعاد الملفات الصغيرة'),
              subtitle: trf('يخفي مقاطع أقل من {} ك.ب', <Object>[s.smallLimitKb]),
              value: s.hideSmall,
              onChanged: (bool v) async {
                await s.setHideSmall(v);
                setState(() {});
              },
            ),
            _SliderRow(
              title: tr('حد الحجم'),
              value: s.smallLimitKb.toDouble(),
              min: 100,
              max: 3000,
              divisions: 29,
              label: trf('{} ك.ب', <Object>[s.smallLimitKb]),
              onChanged: (double v) async {
                await s.setSmallLimitKb(v.round());
                setState(() {});
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('مسح مواضع التوقف'),
                  style: TextStyle(fontSize: 13.5)),
              subtitle: Text(tr('بيرجّع كل الملفات للبداية'),
                  style: TextStyle(fontSize: 11.5, color: C.muted)),
              trailing: const Icon(Icons.delete_outline_rounded,
                  size: 20, color: C.danger),
              onTap: () async {
                await Store.instance.prefs?.remove('positions');
                await Store.instance.prefs?.remove('history');
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(tr('اتمسحت'))),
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
                Text(tr('مشغّل فيديو وصوت — mp4 و mp3'),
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
  static String get identityAnswer => tr('أنا مشغل فيديو JR المتطور.');

  static const String _systemAr =
      'انت المساعد الذكي اللي جوه تطبيق «مشغل فيديو JR المتطور»، تطبيق أندرويد لتشغيل الفيديو والصوت. '
      'اتكلم بالعربي المصري بشكل طبيعي وودود، زي صاحب بيكلم صاحبه، وباختصار. '
      'لو المستخدم سلّم عليك، ردّ التحية بجملة قصيرة واسأله عن حاله. '
      'لو بيدردش أو بيسأل سؤال عام، رد عليه عادي وسيب الكلام يمشي طبيعي. '
      'لو السؤال تقني، اشرح الخطوات بالترتيب. '
      'لو طلب منك تشغيل فيديو أو أغنية، قوله إن التطبيق هيشغّلها على طول. '
      'لو المستخدم سألك مين انت أو عن اسمك، قوله إنك «مشغل فيديو JR المتطور». '
      'متعملش تعريف بنفسك ومتقولش اسمك في أي رد تاني.';

  static const String _systemEn =
      'You are the assistant inside Video JR, an Android app that plays video and audio. '
      'Talk naturally and in a friendly way, briefly. '
      'If the user greets you, greet back in one short line and ask how they are. '
      'If they chat or ask a general question, answer normally and keep the conversation going. '
      'If the question is technical, explain the steps in order. '
      'If they ask you to play a video or a song, tell them the app will start it. '
      'If the user asks who you are, say you are Video JR. '
      'Do not introduce yourself or repeat your name in any other reply.';

  static String get _system => L10n.en ? _systemEn : _systemAr;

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

/// كلام عادي بيتقال من غير نت: تحية، دردشة خفيفة، شكر، سلام.
/// ده اللي بيخلي الشات شات عادي، مش شاشة أخطاء.
class JrTalk {
  JrTalk._();

  static const List<String> _greet = <String>[
    'سلام',
    'السلام عليكم',
    'سلام عليكم',
    'اهلا',
    'اهلين',
    'هلا',
    'هاي',
    'مرحبا',
    'hi',
    'hello',
    'hey',
    'صباح الخير',
    'صباح الفل',
    'مساء الخير',
    'مساء الفل',
    'نورت',
    'وحشتني',
  ];

  static const List<String> _how = <String>[
    'ازيك',
    'ازايك',
    'اخبارك',
    'اخبار حضرتك',
    'عامل ايه',
    'عامله ايه',
    'كيفك',
    'كيف حالك',
    'انت كويس',
    'انت عامل ايه',
  ];

  static const List<String> _thanks = <String>[
    'شكرا',
    'شكرن',
    'تسلم',
    'تسلم ايدك',
    'ربنا يكرمك',
    'thanks',
    'thank you',
    'thx',
  ];

  static const List<String> _bye = <String>[
    'باي',
    'bye',
    'good night',
    'تصبح علي خير',
    'تصبح علي خير',
    'مع السلامه',
    'مع السلامة',
    'اشوفك بعدين',
  ];

  static const List<String> _ok = <String>[
    'تمام',
    'ماشي',
    'كويس',
    'الحمد لله',
    'اوك',
    'ok',
    'okay',
  ];

  static const List<String> _greetReplies = <String>[
    'أهلاً بيك 👋 أنا مساعد JR. قولي عايز تشغّل إيه وأنا أشغّله، أو اسألني أي حاجة.',
    'أهلاً يا صاحبي 😄 عامل إيه؟ عندك ملف عايز تشغّله ولا نسأل في حاجة؟',
    'نوّرت 👋 أنا هنا لو عايز تشغّل فيديو أو أغنية، أو لو حابب نتكلم.',
  ];

  static const List<String> _howReplies = <String>[
    'أنا تمام الحمد لله 😄 وانت عامل إيه؟ قولي محتاج إيه وأنا معاك.',
    'كله تمام، شغال ومستنيك. تحب تشغّل حاجة من مكتبتك؟',
  ];

  static const List<String> _thanksReplies = <String>[
    'العفو يا صاحبي 🙂 أي حاجة تانية أنا هنا.',
    'ولا يهمك، تحت أمرك في أي وقت.',
  ];

  static const List<String> _byeReplies = <String>[
    'سلام يا صاحبي 👋 لو رجعت أنا هنا.',
    'مع السلامة، تصبح على خير 🙂',
  ];

  static const List<String> _okReplies = <String>[
    'تمام 👌 تحب نعمل إيه دلوقتي؟',
    'ماشي، قولي وأنا معاك.',
  ];

  static bool _has(List<String> words, String t) =>
      words.any((String w) => t.contains(w));

  static bool _isStopWord(String w) =>
      w == 'وقف' ||
      w == 'اوقف' ||
      w == 'أوقف' ||
      w == 'اقف' ||
      w == 'بطل' ||
      w == 'اسكت' ||
      w == 'كفايه' ||
      w == 'كفاية' ||
      w == 'stop' ||
      w == 'pause';

  /// «وقف» / «stop»: لازم توقف التشغيل على طول، ومش تتفسر كلام عادي.
  static bool isStop(String raw) {
    final String t = AiChat.normalize(raw);
    if (t.isEmpty) return false;
    final List<String> w = t.split(' ');
    if (w.isEmpty) return false;
    if (_isStopWord(w.first)) return true;
    if (w.length <= 3 && w.any(_isStopWord)) return true;
    return false;
  }

  static String _pick(List<String> list) {
    if (list.length == 1) return tr(list.first);
    final int i = math.Random().nextInt(list.length);
    return tr(list[i]);
  }

  /// رد محلي جاهز، أو null لو الرسالة محتاجة المساعد الأونلاين.
  static String? replyFor(String raw) {
    final String t = AiChat.normalize(raw);
    if (t.isEmpty || t.length > 70) return null;
    if (_has(_bye, t)) return _pick(_byeReplies);
    if (_has(_how, t)) return _pick(_howReplies);
    if (_has(_greet, t)) return _pick(_greetReplies);
    if (_has(_thanks, t)) return _pick(_thanksReplies);
    if (_ok.contains(t)) return _pick(_okReplies);
    return null;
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

  /// «وقف» / «stop» من أي مكان في الجملة القصيرة.
  static bool isStop(String raw) => JrTalk.isStop(raw);

  static const List<String> _playWords = <String>[
    'شغل',
    'شغلي',
    'شغللي',
    'شغلها',
    'تشغيل',
    'شغلوه',
    'تشغل',
    'هتشغل',
    'play',
    'افتح',
    'سمعني',
    'سمعنى',
    'تسمعني',
    'تسمعنى',
    'ابدا',
  ];

  /// محاولة تانية بعد التحليل الصارم: بيدوّر على فعل التشغيل ككلمة لوحدها
  /// في أي مكان في الجملة («عايز تسمعني أغنية كذا»)، ويطلّع اسم الملف منها.
  /// بترجع null لو الرسالة مش طلب تشغيل.
  static JrCommand? loose(String raw) {
    final String t = digits(AiChat.normalize(raw));
    if (t.isEmpty || t.length > 90) return null;
    if (isStop(t)) return null;
    final List<String> words = t.split(' ');
    int at = -1;
    for (int i = 0; i < words.length; i++) {
      if (_playWords.contains(words[i])) {
        at = i;
        break;
      }
    }
    if (at < 0) return null;
    if (t.contains('الصوت') || t.contains('السرعه')) return null;
    String q = words.skip(at + 1).join(' ').trim();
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

  /// آخر أمر تشغيل: اشتغل فعلًا ولا لأ (من غير ما نقرا نص الرد).
  bool _played = false;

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
      error = tr('المساعد خد وقت أطول من اللازم وماردّش. جرّب تاني.');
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
          // «وقف» والتحية والدردشة الخفيفة بيتنفذوا محليًا على طول.
          final String? local = await _local(text);
          if (local != null) {
            msgs.add(ChatMsg(local, false, system: true));
          } else {
            await _ask(text);
          }
        }
      }
    } catch (e) {
      error = trf('حصلت مشكلة وأنا بنفّذ الطلب: {}. جرّب تاني.', <Object>[jrShort(e)]);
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
      error = tr('المساعد خد وقت أطول من اللازم وماردّش. جرّب تاني.');
      notifyListeners();
    });
    try {
      final JrCommand? cmd = JrCmds.parse(t);
      if (cmd != null) {
        final String reply = await _runCommand(cmd);
        msgs.add(ChatMsg(reply, false, system: true));
        failed = null;
      } else {
        final String? local = await _local(t);
        if (local != null) {
          msgs.add(ChatMsg(local, false, system: true));
          failed = null;
        } else {
          await _ask(t);
        }
      }
    } catch (e) {
      error = trf('حصلت مشكلة وأنا بنفّذ الطلب: {}. جرّب تاني.', <Object>[jrShort(e)]);
      failed = t;
    } finally {
      guard.cancel();
      busy = false;
      notifyListeners();
    }
  }

  /// أوامر محلية من غير نت: «وقف» بتوقف التشغيل فورًا،
  /// والتحية والدردشة الخفيفة بيرد عليها بنفسه.
  Future<String?> _local(String text) async {
    if (JrTalk.isStop(text)) {
      final PlayerEngine p = PlayerEngine.instance;
      if (p.current == null) return tr('مفيش حاجة شغالة دلوقتي.');
      await p.pause();
      return tr('وقفت التشغيل.');
    }
    return JrTalk.replyFor(text);
  }

  /// آخر كام دور بس بيتحفظوا في السياق، عشان الشات يفضل طبيعي
  /// والطلب ميكبرش لدرجة تبطّئ الرد.
  static const int _historyLimit = 12;

  Future<void> _ask(String text) async {
    if (AiChat.isIdentityQuestion(text)) {
      msgs.add(ChatMsg(AiChat.identityAnswer, false));
      error = null;
      failed = null;
      notifyListeners();
      return;
    }
    final List<ChatMsg> said =
        msgs.where((ChatMsg m) => !m.system).toList();
    final int from = said.length > _historyLimit
        ? said.length - _historyLimit
        : 0;
    final List<Map<String, String>> history = said
        .skip(from)
        .map((ChatMsg m) => <String, String>{
              'role': m.mine ? 'user' : 'assistant',
              'content': m.text,
            })
        .toList();
    AiReply reply;
    try {
      reply = await AiChat.ask(history);
    } catch (e) {
      reply = AiReply(error: tr('حصلت مشكلة في الاتصال'));
    }
    final String? out = reply.text;
    if (out == null || out.trim().isEmpty) {
      // الرد فشل: لو الرسالة كانت طلب تشغيل، بننفّذه محليًا
      // بدل ما نعرض خطأ، ولو مش طلب تشغيل بنقول سطر قصير بس.
      final JrCommand? loose = JrCmds.loose(text);
      if (loose != null) {
        _played = false;
        final String act = await _runCommand(loose);
        msgs.add(ChatMsg(act, false, system: true));
        error = null;
        failed = null;
        offline = false;
        notifyListeners();
        return;
      }
      error = reply.offline
          ? tr('مفيش نت دلوقتي. جرّب تاني.')
          : tr('مش قادر أرد دلوقتي. جرّب تاني.');
      failed = text;
      offline = reply.offline;
    } else {
      msgs.add(ChatMsg(out, false));
      error = null;
      failed = null;
      offline = false;
      // الرد ظهر، ولو الطلب كان تشغيل ملف بننفّذه كمان.
      final JrCommand? loose = JrCmds.loose(text);
      if (loose != null) {
        _played = false;
        final String act = await _runCommand(loose);
        if (_played) msgs.add(ChatMsg(act, false, system: true));
      }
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
      return trf('مش قادر يشغّل «{}».', <Object>[item.name]);
    }
    return at > 0
        ? trf('شغّلت «{}» من حيث وقفت.', <Object>[item.name])
        : trf('شغّلت «{}».', <Object>[item.name]);
  }

  Future<String> _resumeLast() async {
    final String? path = Store.instance.lastPath;
    if (path == null) return tr('لسه ما شغّلتش حاجة.');
    final MediaItem? item = await itemFromPath(path);
    if (item == null) return tr('الملف اللي كنت شغّله مش موجود على الجهاز.');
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
      msgs.add(ChatMsg(tr('تمام، لغيت الاختيار.'), false, system: true));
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
          return tr('مفيش ملفات في المكتبة لسه. اضغط تحديث في المكتبة الأول.');
        }
        final String q = c.query ?? '';
        final List<MediaItem> ties = JrSearch.topTies(lib, q);
        if (ties.isEmpty) {
          _played = false;
          return trf('مفيش ملف اسمه «{}» في مكتبتك.', <Object>[q]);
        }
        if (ties.length > 1) {
          pending = ties.take(5).toList();
          final StringBuffer b =
              StringBuffer(trf('في أكتر من ملف قريب من «{}»، تقصد أنهي واحد؟', <Object>[q]));
          for (int i = 0; i < pending.length; i++) {
            b.write('\n${i + 1}. ${pending[i].name}');
          }
          return b.toString();
        }
        final String done = await _play(ties.first);
        _played = PlayerEngine.instance.error == null;
        return done;

      case 'pause':
        if (p.current == null) return tr('مفيش حاجة شغالة دلوقتي.');
        await p.pause();
        return tr('وقفت التشغيل.');

      case 'resume':
        if (p.current == null) return _resumeLast();
        await p.resume();
        return tr('كمّلت التشغيل.');

      case 'fwd':
        if (p.current == null) return tr('مفيش حاجة شغالة دلوقتي.');
        await p.skip(c.amount ?? 10);
        return trf('قدّمت {} ثانية.', <Object>[c.amount ?? 10]);

      case 'back':
        if (p.current == null) return tr('مفيش حاجة شغالة دلوقتي.');
        await p.skip(-(c.amount ?? 10));
        return trf('رجّعت {} ثانية.', <Object>[c.amount ?? 10]);

      case 'next':
        if (p.current == null) return tr('مفيش حاجة شغالة دلوقتي.');
        if (p.queue.length < 2) return tr('مفيش ملف تاني في القائمة.');
        await p.next(auto: false);
        return trf('شغّلت اللي بعده: «{}».', <Object>[p.current?.name ?? '']);

      case 'prev':
        if (p.current == null) return tr('مفيش حاجة شغالة دلوقتي.');
        if (p.queue.length < 2) return tr('مفيش ملف قبل كده في القائمة.');
        await p.previous();
        return trf('رجعت لـ «{}».', <Object>[p.current?.name ?? '']);

      case 'volup':
        await p.setVolume((p.volume + 0.2).clamp(0.0, 1.0).toDouble());
        return trf('الصوت بقى {}%.', <Object>[(p.volume * 100).round()]);

      case 'voldown':
        await p.setVolume((p.volume - 0.2).clamp(0.0, 1.0).toDouble());
        return trf('الصوت بقى {}%.', <Object>[(p.volume * 100).round()]);

      case 'mute':
        await p.setVolume(0);
        return tr('كتمت الصوت.');

      case 'volset':
        final double v = ((c.amount ?? 100).toDouble() / 100).clamp(0.0, 1.0);
        await p.setVolume(v);
        return trf('الصوت بقى {}%.', <Object>[(p.volume * 100).round()]);

      case 'speed':
        final double s = ((c.amount ?? 100).toDouble() / 100).clamp(0.5, 2.0);
        await p.setSpeed(s);
        return trf('السرعة بقت {}×.', <Object>[s.toStringAsFixed(2)]);

      case 'last':
        return _resumeLast();
    }
    return tr('مش فاهم الأمر ده.');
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
    if (_s.error != null) {
      // الرد فشل: الرسالة بترجع الخانة عشان يبعتها تاني بضغطة.
      _input.text = text;
      _input.selection = TextSelection.collapsed(offset: _input.text.length);
    }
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
        jrToast(context, tr('التعرف على الصوت مش متاح على الجهاز ده'));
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
      jrToast(context, tr('مش قادر يفتح المايك'));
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
                GoldText(tr('مساعد JR'), size: 16),
                Text(
                  _s.busy ? tr('بيكتب...') : tr('شات ذكي + يتحكم في المشغّل'),
                  style: const TextStyle(fontSize: 10.5, color: C.muted),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: tr('مسح المحادثة'),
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
      tr('مين انت؟'),
      tr('شغل فيديو'),
      tr('كمّل اللي كنت بتسمعه'),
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
            Text(tr('اسأل أي حاجة'),
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(
              tr('اكتب سؤالك، أو قوله «شغل فيديو كذا» وهو يشغّله. المايك شغال كمان.'),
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
            child: Text(
              tr('جرّب تاني'),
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
                  hintText: _listening ? tr('بتسمعك...') : tr('اكتب رسالتك...'),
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
          jrToast(context, tr('اتنسخ'));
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