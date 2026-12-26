import 'dart:convert';

Map<String, dynamic> _decode(String json) =>
    (jsonDecode(json) as Map).cast<String, dynamic>();

/// Indications de réalisation d'une scène.
class SceneDirection {
  const SceneDirection({
    this.visual = '',
    this.setting = '',
    this.camera = '',
    this.movement = '',
    this.lighting = '',
    this.expression = '',
    this.speaker = '',
    this.sfx = '',
    this.imagePrompt = '',
    this.videoPrompt = '',
    this.audioPrompt = '',
  });

  final String visual;
  final String setting;
  final String camera;
  final String movement;
  final String lighting;
  final String expression;
  final String speaker;
  final String sfx;
  final String imagePrompt;
  final String videoPrompt;
  final String audioPrompt;

  static const fields = [
    'visual',
    'setting',
    'camera',
    'movement',
    'lighting',
    'expression',
    'speaker',
    'sfx',
    'imagePrompt',
    'videoPrompt',
    'audioPrompt',
  ];

  factory SceneDirection.fromMap(Map<String, dynamic> m) {
    String s(String k) => m[k]?.toString() ?? '';
    return SceneDirection(
      visual: s('visual'),
      setting: s('setting'),
      camera: s('camera'),
      movement: s('movement'),
      lighting: s('lighting'),
      expression: s('expression'),
      speaker: s('speaker'),
      sfx: s('sfx'),
      imagePrompt: s('imagePrompt'),
      videoPrompt: s('videoPrompt'),
      audioPrompt: s('audioPrompt'),
    );
  }

  factory SceneDirection.parse(String json) =>
      SceneDirection.fromMap(_decode(json));

  Map<String, String> toMap() => {
    'visual': visual,
    'setting': setting,
    'camera': camera,
    'movement': movement,
    'lighting': lighting,
    'expression': expression,
    'speaker': speaker,
    'sfx': sfx,
    'imagePrompt': imagePrompt,
    'videoPrompt': videoPrompt,
    'audioPrompt': audioPrompt,
  };

  String encode() => jsonEncode(toMap());
}

enum Motion { none, zoomIn, zoomOut, panLeft, panRight }

/// Transition d'entrée, jouée depuis la dernière image de la scène précédente.
enum SceneTransition { cut, fade, slideLeft, wipeUp, circle }

/// Réglages de montage d'une scène.
class SceneEdit {
  const SceneEdit({
    this.motion = Motion.zoomIn,
    this.transition = SceneTransition.cut,
    this.brightness = 0,
    this.contrast = 1,
    this.saturation = 1,
    this.zoom = 1,
    this.rotation = 0,
    this.trimStartMs = 0,
    this.keepAudio = false,
    this.voiceVolume = 1,
  });

  final Motion motion;
  final SceneTransition transition;
  final double brightness;
  final double contrast;
  final double saturation;

  /// Recadrage : 1 = image entière en couverture, 2 = moitié centrale.
  final double zoom;

  /// Quarts de tour horaires, de 0 à 3.
  final int rotation;

  /// Début de l'extrait dans la vidéo source.
  final int trimStartMs;

  /// Garder le son de la vidéo source.
  final bool keepAudio;
  final double voiceVolume;

  factory SceneEdit.parse(String json) {
    final m = _decode(json);
    double d(String k, double fallback) =>
        (m[k] as num?)?.toDouble() ?? fallback;
    return SceneEdit(
      motion: Motion.values.asNameMap()[m['motion']] ?? Motion.zoomIn,
      transition:
          SceneTransition.values.asNameMap()[m['transition']] ??
          SceneTransition.cut,
      brightness: d('brightness', 0),
      contrast: d('contrast', 1),
      saturation: d('saturation', 1),
      zoom: d('zoom', 1),
      rotation: (m['rotation'] as num?)?.toInt() ?? 0,
      trimStartMs: (m['trimStartMs'] as num?)?.toInt() ?? 0,
      keepAudio: m['keepAudio'] == true,
      voiceVolume: d('voiceVolume', 1),
    );
  }

  SceneEdit copyWith({
    Motion? motion,
    SceneTransition? transition,
    double? brightness,
    double? contrast,
    double? saturation,
    double? zoom,
    int? rotation,
    int? trimStartMs,
    bool? keepAudio,
    double? voiceVolume,
  }) => SceneEdit(
    motion: motion ?? this.motion,
    transition: transition ?? this.transition,
    brightness: brightness ?? this.brightness,
    contrast: contrast ?? this.contrast,
    saturation: saturation ?? this.saturation,
    zoom: zoom ?? this.zoom,
    rotation: rotation ?? this.rotation,
    trimStartMs: trimStartMs ?? this.trimStartMs,
    keepAudio: keepAudio ?? this.keepAudio,
    voiceVolume: voiceVolume ?? this.voiceVolume,
  );

  String encode() => jsonEncode({
    'motion': motion.name,
    'transition': transition.name,
    'brightness': brightness,
    'contrast': contrast,
    'saturation': saturation,
    'zoom': zoom,
    'rotation': rotation,
    'trimStartMs': trimStartMs,
    'keepAudio': keepAudio,
    'voiceVolume': voiceVolume,
  });
}

enum VideoFormat {
  vertical720('9:16 720p', 720, 1280),
  vertical1080('9:16 1080p', 1080, 1920),
  square('1:1', 1080, 1080),
  landscape('16:9', 1920, 1080);

  const VideoFormat(this.label, this.width, this.height);
  final String label;
  final int width;
  final int height;
}

enum CaptionPosition { top, middle, bottom }

enum MusicBed { none, comic, motivation, nostalgia }

/// Réglages communs à toute la vidéo.
class MontageSettings {
  const MontageSettings({
    this.format = VideoFormat.vertical720,
    this.fps = 30,
    this.captionSize = 1,
    this.captionPosition = CaptionPosition.bottom,
    this.captionColor = 0xFFFFFFFF,
    this.highlightColor = 0xFFFFD23F,
    this.activeWord = true,
    this.captionBox = false,
    this.watermark = '',
    this.music = MusicBed.none,
    this.musicAssetId,
    this.musicVolume = 0.25,
  });

  final VideoFormat format;
  final int fps;
  final double captionSize;
  final CaptionPosition captionPosition;
  final int captionColor;
  final int highlightColor;

  /// Colorer le mot en cours.
  final bool activeWord;
  final bool captionBox;
  final String watermark;
  final MusicBed music;

  /// Musique importée ; elle remplace [music].
  final String? musicAssetId;
  final double musicVolume;

  factory MontageSettings.parse(String json) {
    final m = _decode(json);
    const d = MontageSettings();
    return MontageSettings(
      format: VideoFormat.values.asNameMap()[m['format']] ?? d.format,
      fps: (m['fps'] as num?)?.toInt() ?? d.fps,
      captionSize: (m['captionSize'] as num?)?.toDouble() ?? d.captionSize,
      captionPosition:
          CaptionPosition.values.asNameMap()[m['captionPosition']] ??
          d.captionPosition,
      captionColor: (m['captionColor'] as num?)?.toInt() ?? d.captionColor,
      highlightColor:
          (m['highlightColor'] as num?)?.toInt() ?? d.highlightColor,
      activeWord: m['activeWord'] as bool? ?? d.activeWord,
      captionBox: m['captionBox'] as bool? ?? d.captionBox,
      watermark: m['watermark'] as String? ?? '',
      music: MusicBed.values.asNameMap()[m['music']] ?? d.music,
      musicAssetId: m['musicAssetId'] as String?,
      musicVolume: (m['musicVolume'] as num?)?.toDouble() ?? d.musicVolume,
    );
  }

  MontageSettings copyWith({
    VideoFormat? format,
    int? fps,
    double? captionSize,
    CaptionPosition? captionPosition,
    int? captionColor,
    int? highlightColor,
    bool? activeWord,
    bool? captionBox,
    String? watermark,
    MusicBed? music,
    String? Function()? musicAssetId,
    double? musicVolume,
  }) => MontageSettings(
    format: format ?? this.format,
    fps: fps ?? this.fps,
    captionSize: captionSize ?? this.captionSize,
    captionPosition: captionPosition ?? this.captionPosition,
    captionColor: captionColor ?? this.captionColor,
    highlightColor: highlightColor ?? this.highlightColor,
    activeWord: activeWord ?? this.activeWord,
    captionBox: captionBox ?? this.captionBox,
    watermark: watermark ?? this.watermark,
    music: music ?? this.music,
    musicAssetId: musicAssetId == null ? this.musicAssetId : musicAssetId(),
    musicVolume: musicVolume ?? this.musicVolume,
  );

  String encode() => jsonEncode({
    'format': format.name,
    'fps': fps,
    'captionSize': captionSize,
    'captionPosition': captionPosition.name,
    'captionColor': captionColor,
    'highlightColor': highlightColor,
    'activeWord': activeWord,
    'captionBox': captionBox,
    'watermark': watermark,
    'music': music.name,
    'musicAssetId': musicAssetId,
    'musicVolume': musicVolume,
  });
}
