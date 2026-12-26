/// Modèles hors ligne. {t} = sujet, {a} = angle.
/// Les textes entre crochets sont à compléter par l'auteur : l'application
/// n'invente jamais un fait qu'elle ne connaît pas.
library;

enum Strategy {
  humor,
  surprise,
  curiosity,
  learning,
  emotion,
  nostalgia,
  storytelling,
  transformation,
  comparison,
  question,
  problemSolving,
}

/// Familles de scénario : le fil des scènes dépend de la famille.
enum Family { comic, learn, story }

extension StrategyInfo on Strategy {
  Family get family => switch (this) {
    Strategy.humor || Strategy.surprise => Family.comic,
    Strategy.emotion ||
    Strategy.nostalgia ||
    Strategy.storytelling ||
    Strategy.transformation => Family.story,
    _ => Family.learn,
  };

  /// A priori de partage et d'émotion : des hypothèses, pas des mesures.
  (double share, double emotion) get prior => switch (this) {
    Strategy.humor => (0.85, 0.80),
    Strategy.surprise => (0.75, 0.75),
    Strategy.curiosity => (0.65, 0.55),
    Strategy.learning => (0.70, 0.35),
    Strategy.emotion => (0.75, 0.90),
    Strategy.nostalgia => (0.80, 0.90),
    Strategy.storytelling => (0.60, 0.75),
    Strategy.transformation => (0.65, 0.65),
    Strategy.comparison => (0.65, 0.45),
    Strategy.question => (0.55, 0.45),
    Strategy.problemSolving => (0.70, 0.40),
  };
}

typedef IdeaTemplate = ({
  Strategy strategy,
  String title,
  String hook,
  String summary,
});

IdeaTemplate _t(Strategy s, String title, String hook, String summary) =>
    (strategy: s, title: title, hook: hook, summary: summary);

final ideaTemplates = <String, List<IdeaTemplate>>{
  'tn': [
    _t(
      Strategy.humor,
      'كي يقولولك {t} ساهلة {a}',
      'قالّي ساهلة برشا!',
      'واحد يقول اللي {t} ساهلة، والثاني يكتشف الحقيقة وحدة وحدة.',
    ),
    _t(
      Strategy.humor,
      'اللي يخدم واللي يعطي تعليمات: {t} {a}',
      'واحد يخدم، وعشرة يفسّرولو!',
      'حوار مضحك بين اللي يعمل واللي يتفرّج ويوجّه في {t}.',
    ),
    _t(
      Strategy.surprise,
      'ما كنتش نتصوّر {t} هكّا {a}',
      'استنّى للآخر، باش تتفاجئ!',
      'نبداو بوضعية عادية في {t} ونوفاو بنهاية ما يستنّاها حد.',
    ),
    _t(
      Strategy.curiosity,
      'علاش {t} تصير هكّا؟ {a}',
      'عمرك سألت روحك علاش؟',
      'سؤال بسيط على {t} وجواب واضح في أقل من دقيقة.',
    ),
    _t(
      Strategy.learning,
      'تعلّم حاجة على {t} في 30 ثانية {a}',
      '30 ثانية وتفهمها!',
      'معلومة وحدة عملية على {t} بمثال من الواقع.',
    ),
    _t(
      Strategy.emotion,
      'كلمة شكر لكل واحد في {t} {a}',
      'هاذا اللي ما يشكروه حد…',
      'تحية لناس تتعب في صمت في {t}.',
    ),
    _t(
      Strategy.nostalgia,
      'تتفكّر {t} متاع زمان؟ {a}',
      'كان تتفكّر هاذي، راك كبرت معانا!',
      'رجعة لذكريات {t} وسؤال للجمهور على ذكرياتهم.',
    ),
    _t(
      Strategy.storytelling,
      'حكاية صغيرة على {t} {a}',
      'نهارتها، كل شي تبدّل.',
      'حكاية خيالية قصيرة على {t} فيها بداية وعقدة وعبرة.',
    ),
    _t(
      Strategy.transformation,
      'قبل وبعد: {t} {a}',
      'شوف الفرق بعينيك!',
      'نورّيو الحالة قبل، شنوّة عملنا، والنتيجة الحقيقية بعد.',
    ),
    _t(
      Strategy.comparison,
      'المبتدئ والمحترف في {t} {a}',
      'إنت شكون فيهم؟',
      'مقارنة خفيفة بين طريقتين في {t} والفرق اللي يعمل النتيجة.',
    ),
    _t(
      Strategy.question,
      'شنوّة تعمل كان صارتلك في {t}؟ {a}',
      'شنوّة تعمل في بلاصتي؟',
      'وضعية حقيقية في {t} وخيارين، والجمهور يعطي رايو.',
    ),
    _t(
      Strategy.problemSolving,
      'غلطة في {t} تنجّم تتفاداها {a}',
      'الغلطة هاذي تتعاود كل يوم!',
      'المشكلة في {t}، سببها، والحل خطوة بخطوة.',
    ),
  ],
  'ar': [
    _t(
      Strategy.humor,
      'عندما يقولون إن {t} أمر سهل {a}',
      'قالوا إنه سهل جدا!',
      'شخص يقول إن {t} أمر سهل وآخر يكتشف الحقيقة تدريجيا.',
    ),
    _t(
      Strategy.humor,
      'من يعمل ومن يعطي التعليمات: {t} {a}',
      'واحد يعمل وعشرة يشرحون!',
      'حوار طريف بين من ينجز ومن يكتفي بالتوجيه في {t}.',
    ),
    _t(
      Strategy.surprise,
      'لم أتوقع هذا من {t} {a}',
      'النهاية غير متوقعة!',
      'موقف عادي حول {t} ينتهي بمفاجأة.',
    ),
    _t(
      Strategy.curiosity,
      'لماذا يحدث هذا في {t}؟ {a}',
      'هل سألت نفسك لماذا؟',
      'سؤال بسيط حول {t} وجواب واضح في أقل من دقيقة.',
    ),
    _t(
      Strategy.learning,
      'معلومة عن {t} في 30 ثانية {a}',
      '30 ثانية وتفهمها!',
      'معلومة عملية واحدة عن {t} مع مثال واقعي.',
    ),
    _t(
      Strategy.emotion,
      'شكرا لكل من يعمل في {t} {a}',
      'هؤلاء لا يشكرهم أحد…',
      'تحية لمن يجتهدون في صمت في {t}.',
    ),
    _t(
      Strategy.nostalgia,
      'هل تتذكر {t} في الماضي؟ {a}',
      'إن تذكرت هذا فأنت من جيلنا!',
      'عودة إلى ذكريات {t} وسؤال للجمهور عن ذكرياته.',
    ),
    _t(
      Strategy.storytelling,
      'قصة قصيرة عن {t} {a}',
      'في ذلك اليوم تغير كل شيء.',
      'قصة خيالية قصيرة عن {t} لها بداية وعقدة وعبرة.',
    ),
    _t(
      Strategy.transformation,
      'قبل وبعد: {t} {a}',
      'لاحظ الفرق بنفسك!',
      'الحالة قبل، ثم ما فعلناه، ثم النتيجة الحقيقية.',
    ),
    _t(
      Strategy.comparison,
      'المبتدئ والمحترف في {t} {a}',
      'أيهما أنت؟',
      'مقارنة بين طريقتين في {t} والفرق الذي يصنع النتيجة.',
    ),
    _t(
      Strategy.question,
      'ماذا تفعل لو حدث لك هذا في {t}؟ {a}',
      'ماذا كنت ستفعل مكاني؟',
      'موقف واقعي في {t} وخياران، والجمهور يبدي رأيه.',
    ),
    _t(
      Strategy.problemSolving,
      'خطأ في {t} يمكنك تجنبه {a}',
      'هذا الخطأ يتكرر كل يوم!',
      'المشكلة في {t} وسببها والحل خطوة بخطوة.',
    ),
  ],
  'fr': [
    _t(
      Strategy.humor,
      '{t} : « c\'est facile », qu\'ils disaient {a}',
      'On m\'a dit : c\'est facile !',
      'Quelqu\'un affirme que tout est simple, un autre découvre la réalité. Sujet : {t}.',
    ),
    _t(
      Strategy.humor,
      '{t} : celui qui fait et celui qui explique {a}',
      'Un qui travaille, dix qui expliquent !',
      'Dialogue drôle entre celui qui agit et celui qui commente. Sujet : {t}.',
    ),
    _t(
      Strategy.surprise,
      '{t} : je ne m\'attendais pas à ça {a}',
      'Regarde la fin…',
      'Une situation banale qui se termine par un retournement. Sujet : {t}.',
    ),
    _t(
      Strategy.curiosity,
      '{t} : pourquoi ça se passe comme ça ? {a}',
      'Tu t\'es déjà demandé pourquoi ?',
      'Une question simple et une réponse claire en moins d\'une minute. Sujet : {t}.',
    ),
    _t(
      Strategy.learning,
      '{t} : une chose à savoir en 30 secondes {a}',
      '30 secondes pour comprendre !',
      'Une seule information pratique avec un exemple concret. Sujet : {t}.',
    ),
    _t(
      Strategy.emotion,
      '{t} : merci à ceux qu\'on ne voit pas {a}',
      'Personne ne leur dit merci…',
      'Un hommage à ceux qui travaillent en silence. Sujet : {t}.',
    ),
    _t(
      Strategy.nostalgia,
      '{t} : tu te souviens d\'avant ? {a}',
      'Si tu te souviens de ça, on a grandi ensemble !',
      'Un retour aux souvenirs, puis une question au public. Sujet : {t}.',
    ),
    _t(
      Strategy.storytelling,
      '{t} : une petite histoire {a}',
      'Ce jour-là, tout a changé.',
      'Une courte fiction avec un début, un problème et une leçon. Sujet : {t}.',
    ),
    _t(
      Strategy.transformation,
      '{t} : avant / après {a}',
      'Regarde la différence !',
      'La situation de départ, ce qui a été fait, le vrai résultat. Sujet : {t}.',
    ),
    _t(
      Strategy.comparison,
      '{t} : débutant contre expert {a}',
      'Tu es lequel des deux ?',
      'Deux façons de faire et le détail qui change le résultat. Sujet : {t}.',
    ),
    _t(
      Strategy.question,
      '{t} : tu ferais quoi à ma place ? {a}',
      'Tu ferais quoi à ma place ?',
      'Une situation réelle, deux choix, et le public donne son avis. Sujet : {t}.',
    ),
    _t(
      Strategy.problemSolving,
      '{t} : l\'erreur à éviter {a}',
      'Cette erreur revient tous les jours !',
      'Le problème, sa cause et la solution pas à pas. Sujet : {t}.',
    ),
  ],
  'en': [
    _t(
      Strategy.humor,
      '{t}: "it\'s easy", they said {a}',
      'They told me it was easy!',
      'Someone claims it is simple, someone else finds out the truth. Topic: {t}.',
    ),
    _t(
      Strategy.humor,
      '{t}: the doer and the explainer {a}',
      'One works, ten explain!',
      'A funny dialogue between the one who acts and the one who comments. Topic: {t}.',
    ),
    _t(
      Strategy.surprise,
      '{t}: I did not expect that {a}',
      'Wait for the end…',
      'An ordinary situation with a twist at the end. Topic: {t}.',
    ),
    _t(
      Strategy.curiosity,
      '{t}: why does it work that way? {a}',
      'Ever wondered why?',
      'A simple question and a clear answer in under a minute. Topic: {t}.',
    ),
    _t(
      Strategy.learning,
      '{t}: one thing to know in 30 seconds {a}',
      '30 seconds to get it!',
      'One practical fact with a concrete example. Topic: {t}.',
    ),
    _t(
      Strategy.emotion,
      '{t}: thanks to the people we never see {a}',
      'Nobody ever thanks them…',
      'A tribute to people who work quietly. Topic: {t}.',
    ),
    _t(
      Strategy.nostalgia,
      '{t}: remember how it was? {a}',
      'If you remember this, we grew up together!',
      'A trip back to old memories, then a question to viewers. Topic: {t}.',
    ),
    _t(
      Strategy.storytelling,
      '{t}: a short story {a}',
      'That day, everything changed.',
      'A short fiction with a start, a problem and a lesson. Topic: {t}.',
    ),
    _t(
      Strategy.transformation,
      '{t}: before / after {a}',
      'Look at the difference!',
      'The starting point, what was done, the real result. Topic: {t}.',
    ),
    _t(
      Strategy.comparison,
      '{t}: beginner versus expert {a}',
      'Which one are you?',
      'Two ways of doing it and the detail that changes the result. Topic: {t}.',
    ),
    _t(
      Strategy.question,
      '{t}: what would you do? {a}',
      'What would you do in my place?',
      'A real situation, two choices, and viewers give their opinion. Topic: {t}.',
    ),
    _t(
      Strategy.problemSolving,
      '{t}: the mistake to avoid {a}',
      'This mistake happens every day!',
      'The problem, its cause and the fix step by step. Topic: {t}.',
    ),
  ],
};

/// Le premier angle est vide : l'idée générale passe d'abord.
const ideaAngles = <String, List<String>>{
  'tn': [
    '',
    'في الخدمة',
    'في الدار',
    'للمبتدئين',
    'نهار الاثنين الصباح',
    'مع العايلة',
    'مع الصحاب',
    'في آخر الشهر',
    'في الصيف',
  ],
  'ar': [
    '',
    'في العمل',
    'في المنزل',
    'للمبتدئين',
    'صباح يوم الاثنين',
    'مع العائلة',
    'مع الأصدقاء',
    'في آخر الشهر',
    'في الصيف',
  ],
  'fr': [
    '',
    '(au travail)',
    '(à la maison)',
    '(pour débutants)',
    '(le lundi matin)',
    '(en famille)',
    '(entre amis)',
    '(en fin de mois)',
    '(en été)',
  ],
  'en': [
    '',
    '(at work)',
    '(at home)',
    '(for beginners)',
    '(on Monday morning)',
    '(with family)',
    '(with friends)',
    '(at the end of the month)',
    '(in summer)',
  ],
};

/// Répliques du milieu de la vidéo. Deux versions par famille permettent de
/// régénérer une scène sans connexion.
const middleLines = <String, Map<Family, List<List<String>>>>{
  'tn': {
    Family.comic: [
      ['في الأول، كل شي باهي…', 'كل شي تحت السيطرة، قالّك!'],
      ['آما كي تقرّب، تفهم الحكاية.', 'وهنا بدات المشاكل…'],
      [
        '«ما تخافش، خمسة دقايق وتوفى!»',
        '«ساهلة، أنا في بلاصتك نعملها بعينيا مسكّرين!»',
      ],
      ['وهو يغزرلك ويسكت…', 'سكات كبير… والكل يغزرو لبعضهم.'],
    ],
    Family.learn: [
      ['المشكلة هي: [اكتب المشكلة]', 'برشا ناس يغلطو في: [اكتب الغلطة]'],
      ['السبب: [اكتب السبب ومصدرو]', 'علاش؟ على خاطر [اكتب السبب ومصدرو]'],
      ['الحل: [اكتب الخطوة]', 'أعمل هكّا: [اكتب الخطوة]'],
      ['مثال: [اكتب مثال حقيقي]', 'جرّبها على: [اكتب مثال حقيقي]'],
    ],
    Family.story: [
      ['الحكاية بدات هكّا: [اكتب البداية]', 'كان يا مكان: [اكتب البداية]'],
      ['ومن بعد صار: [اكتب الحدث]', 'وفجأة: [اكتب الحدث]'],
      ['في اللحظة هاذيكا حسّيت: [اكتب الإحساس]', 'وقتها فهمت: [اكتب الإحساس]'],
      ['والنتيجة: [اكتب النهاية]', 'وفي الآخر: [اكتب النهاية]'],
    ],
  },
  'ar': {
    Family.comic: [
      ['في البداية كل شيء بخير…', 'كل شيء تحت السيطرة!'],
      ['لكن عندما تقترب تفهم القصة.', 'وهنا بدأت المشاكل…'],
      ['«لا تقلق، خمس دقائق وننتهي!»', '«سهلة، أفعلها وعيناي مغمضتان!»'],
      ['ثم ينظر إليك بصمت…', 'صمت طويل… والجميع يتبادل النظرات.'],
    ],
    Family.learn: [
      ['المشكلة هي: [اكتب المشكلة]', 'كثيرون يخطئون في: [اكتب الخطأ]'],
      ['السبب: [اكتب السبب ومصدره]', 'لماذا؟ لأن [اكتب السبب ومصدره]'],
      ['الحل: [اكتب الخطوة]', 'افعل هذا: [اكتب الخطوة]'],
      ['مثال: [اكتب مثالا حقيقيا]', 'جربها على: [اكتب مثالا حقيقيا]'],
    ],
    Family.story: [
      ['بدأت القصة هكذا: [اكتب البداية]', 'في البداية: [اكتب البداية]'],
      ['ثم حدث هذا: [اكتب الحدث]', 'وفجأة: [اكتب الحدث]'],
      ['في تلك اللحظة شعرت: [اكتب الشعور]', 'عندها فهمت: [اكتب الشعور]'],
      ['والنتيجة: [اكتب النهاية]', 'وفي النهاية: [اكتب النهاية]'],
    ],
  },
  'fr': {
    Family.comic: [
      ['Au début, tout va bien…', 'Tout est sous contrôle, paraît-il !'],
      ['Mais de près, on comprend.', 'Et là, les problèmes commencent…'],
      [
        '« T\'inquiète, cinq minutes et c\'est fini ! »',
        '« Facile, je le fais les yeux fermés ! »',
      ],
      [
        'Et là, il te regarde sans rien dire…',
        'Grand silence… tout le monde se regarde.',
      ],
    ],
    Family.learn: [
      [
        'Le problème : [écris le problème]',
        'Beaucoup se trompent sur : [écris l\'erreur]',
      ],
      [
        'La cause : [écris la cause et sa source]',
        'Pourquoi ? Parce que [écris la cause et sa source]',
      ],
      ['La solution : [écris l\'étape]', 'Fais plutôt ceci : [écris l\'étape]'],
      [
        'Exemple : [écris un exemple réel]',
        'Essaie avec : [écris un exemple réel]',
      ],
    ],
    Family.story: [
      [
        'Tout a commencé ainsi : [écris le début]',
        'Au départ : [écris le début]',
      ],
      [
        'Puis il s\'est passé ceci : [écris l\'événement]',
        'Et soudain : [écris l\'événement]',
      ],
      [
        'À ce moment, j\'ai ressenti : [écris l\'émotion]',
        'C\'est là que j\'ai compris : [écris l\'émotion]',
      ],
      ['Résultat : [écris la fin]', 'Et finalement : [écris la fin]'],
    ],
  },
  'en': {
    Family.comic: [
      [
        'At first, everything is fine…',
        'Everything is under control, they say!',
      ],
      ['Then you look closer.', 'And that is where trouble starts…'],
      [
        '"Don\'t worry, five minutes and it\'s done!"',
        '"Easy, I could do it with my eyes closed!"',
      ],
      [
        'And then he just stares at you…',
        'Long silence… everyone looks at each other.',
      ],
    ],
    Family.learn: [
      [
        'The problem: [write the problem]',
        'Many people get this wrong: [write the mistake]',
      ],
      [
        'The cause: [write the cause and its source]',
        'Why? Because [write the cause and its source]',
      ],
      ['The fix: [write the step]', 'Do this instead: [write the step]'],
      [
        'Example: [write a real example]',
        'Try it with: [write a real example]',
      ],
    ],
    Family.story: [
      [
        'It started like this: [write the beginning]',
        'At the beginning: [write the beginning]',
      ],
      [
        'Then this happened: [write the event]',
        'And suddenly: [write the event]',
      ],
      [
        'In that moment I felt: [write the emotion]',
        'That is when I understood: [write the emotion]',
      ],
      ['The result: [write the ending]', 'And in the end: [write the ending]'],
    ],
  },
};

/// Questions finales naturelles, sans demander de « likes ».
const closingLines = <String, List<String>>{
  'tn': ['وإنت، صارتلك قبل؟', 'شنوّة رايك إنت؟', 'شكون في بالك وإنت تتفرّج؟'],
  'ar': ['وأنت، هل حدث لك هذا؟', 'ما رأيك أنت؟', 'من تذكرت وأنت تشاهد؟'],
  'fr': [
    'Et toi, ça t\'est déjà arrivé ?',
    'Tu en penses quoi ?',
    'Tu penses à qui en regardant ça ?',
  ],
  'en': [
    'Has this ever happened to you?',
    'What do you think?',
    'Who does this remind you of?',
  ],
};
