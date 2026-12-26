/// Catégories installées au premier lancement : « français | arabe | anglais ».
/// Une ligne « # » ouvre un domaine. Tout est ensuite modifiable dans l'application.
const seedCategories = '''
#Humour et divertissement|فكاهة وترفيه|Humour and entertainment
Humour tunisien|فكاهة تونسية|Tunisian humour
Humour maghrébin|فكاهة مغاربية|Maghreb humour
Humour international|فكاهة عالمية|International humour
Sketchs courts|سكاتشات قصيرة|Short sketches
Vie quotidienne|الحياة اليومية|Daily life
Famille|العائلة|Family
Travail|الخدمة|Work
Usine|المصنع|Factory
Atelier|الورشة|Workshop
Mécanicien|الميكانيكي|Mechanic
Client et vendeur|الحريف والبائع|Customer and seller
École|المدرسة|School
Administration|الإدارة|Administration
Transport|النقل|Transport
Voisins|الجيران|Neighbours
Situations inattendues|مواقف غير متوقعة|Unexpected situations
Dialogues comiques|حوارات مضحكة|Funny dialogues
Personnages fictifs récurrents|شخصيات خيالية متكررة|Recurring fictional characters
Parodies originales autorisées|محاكاة ساخرة أصلية|Original permitted parodies
Animations humoristiques|رسوم متحركة فكاهية|Funny animations
#Conseils et motivation|نصائح وتحفيز|Advice and motivation
Conseils de vie|نصائح حياتية|Life advice
Motivation|التحفيز|Motivation
Discipline|الانضباط|Discipline
Organisation|التنظيم|Organisation
Productivité|الإنتاجية|Productivity
Développement personnel|تطوير الذات|Personal development
Communication|التواصل|Communication
Résolution de problèmes|حل المشاكل|Problem solving
Conseils professionnels|نصائح مهنية|Career advice
Conseils financiers généraux sourcés|نصائح مالية عامة موثقة|Sourced general money advice
Entrepreneuriat|ريادة الأعمال|Entrepreneurship
#Formation et éducation|تكوين وتعليم|Training and education
Français|اللغة الفرنسية|French
Anglais|اللغة الإنجليزية|English
Arabe|اللغة العربية|Arabic
Mathématiques|الرياضيات|Mathematics
Informatique|الإعلامية|Computing
Intelligence artificielle|الذكاء الاصطناعي|Artificial intelligence
Programmation|البرمجة|Programming
Électronique|الإلكترونيك|Electronics
Électricité|الكهرباء|Electricity
Automatisme|الأتمتة|Automation
Maintenance industrielle|الصيانة الصناعية|Industrial maintenance
Pneumatique|النظم الهوائية|Pneumatics
Hydraulique|الهيدروليك|Hydraulics
Mécanique|الميكانيك|Mechanics
Métrologie|القياس|Metrology
Qualité|الجودة|Quality
Sécurité industrielle|السلامة الصناعية|Industrial safety
Gestion de production|إدارة الإنتاج|Production management
ERP|نظام تخطيط الموارد|ERP
RFID|تقنية RFID|RFID
Raspberry Pi|راسبيري باي|Raspberry Pi
Automates industriels|المتحكمات الصناعية|Industrial PLCs
Capteurs|الحساسات|Sensors
Lecture de schémas|قراءة المخططات|Reading schematics
Diagnostic de pannes|تشخيص الأعطال|Fault finding
Formation technique courte|تكوين تقني قصير|Short technical training
#Automobile et agriculture|سيارات وفلاحة|Automotive and agriculture
Diagnostic automobile|تشخيص السيارات|Car diagnostics
Pannes courantes|الأعطال الشائعة|Common breakdowns
Entretien|الصيانة الدورية|Maintenance
Mécanique automobile|ميكانيك السيارات|Car mechanics
Électricité automobile|كهرباء السيارات|Car electrics
Tracteurs|الجرارات|Tractors
Machines agricoles|الآلات الفلاحية|Farm machinery
Agriculture|الفلاحة|Agriculture
Irrigation|الري|Irrigation
Conseils saisonniers|نصائح موسمية|Seasonal advice
Présentation de pièces|تقديم قطع الغيار|Parts presentation
Explications techniques|شروحات تقنية|Technical explanations
Formation professionnelle|التكوين المهني|Vocational training
#Science et curiosité|علوم وفضول|Science and curiosity
Découvertes|اكتشافات|Discoveries
Inventions|اختراعات|Inventions
Sciences|العلوم|Science
Physique|الفيزياء|Physics
Astronomie|علم الفلك|Astronomy
Nature|الطبيعة|Nature
Animaux|الحيوانات|Animals
Histoire|التاريخ|History
Géographie|الجغرافيا|Geography
Culture|الثقافة|Culture
Questions surprenantes|أسئلة مدهشة|Surprising questions
Vrai ou faux|صحيح أم خطأ|True or false
Quiz|مسابقات|Quiz
Énigmes|ألغاز|Riddles
Comparaisons|مقارنات|Comparisons
Mythes et réalités|خرافات وحقائق|Myths and facts
#Émotions et nostalgie|مشاعر وحنين|Emotions and nostalgia
Tunisie ancienne|تونس زمان|Old Tunisia
École des années 80 et 90|مدرسة الثمانينات والتسعينات|School in the 80s and 90s
Cantine scolaire|المطعم المدرسي|School canteen
Souvenirs d'enfance|ذكريات الطفولة|Childhood memories
Vie au village|حياة الريف|Village life
Anciens métiers|المهن القديمة|Old trades
Solidarité|التضامن|Solidarity
Amitié|الصداقة|Friendship
Histoires humaines|قصص إنسانية|Human stories
Histoires fictives|قصص خيالية|Fictional stories
Messages positifs|رسائل إيجابية|Positive messages
#Commerce et publicité|تجارة وإشهار|Business and advertising
Présentation de produits|تقديم المنتجات|Product presentation
Publicité locale|إشهار محلي|Local advertising
Commerce de détail|تجارة التفصيل|Retail
Vente en gros|البيع بالجملة|Wholesale
Petits projets|المشاريع الصغرى|Small projects
Idées entrepreneuriales|أفكار مشاريع|Business ideas
Artisanat|الصناعات التقليدية|Crafts
Électroménager|الأجهزة المنزلية|Home appliances
Téléphones|الهواتف|Phones
Matériel informatique|المعدات الإعلامية|Computer hardware
Outils|الأدوات|Tools
Quincaillerie|الخردوات|Hardware store
Bois|الخشب|Wood
Composants électroniques|المكونات الإلكترونية|Electronic components
Produits agricoles|المنتجات الفلاحية|Farm products
Services professionnels|الخدمات المهنية|Professional services
Marketing digital|التسويق الرقمي|Digital marketing
#Autres catégories|أصناف أخرى|Other categories
Cuisine|الطبخ|Cooking
Recettes économiques|وصفات اقتصادية|Budget recipes
Tourisme|السياحة|Tourism
Décoration|الديكور|Decoration
Immobilier|العقارات|Real estate
Sport|الرياضة|Sport
Santé et prévention générale sourcée|الصحة والوقاية العامة الموثقة|Sourced general health and prevention
Mode|الموضة|Fashion
Musique originale|موسيقى أصلية|Original music
Personnages animés|شخصيات متحركة|Animated characters
Histoires courtes|قصص قصيرة|Short stories
Actualités vérifiées|أخبار موثوقة|Verified news
Événements saisonniers|مناسبات موسمية|Seasonal events
Ramadhan|رمضان|Ramadan
Rentrée scolaire|العودة المدرسية|Back to school
Vacances|العطلة|Holidays
Fêtes|الأعياد|Celebrations
Contenus pour enfants adaptés à leur âge|محتوى أطفال مناسب لأعمارهم|Age-appropriate children's content
''';
