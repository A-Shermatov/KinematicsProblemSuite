// Сгенерировано из frontend/packages/shared/src/content/howItWorks.ts — не править вручную.
// Обновить: cd frontend && node scripts/gen-help-dart.mjs
// ignore_for_file: prefer_single_quotes

/// Раздел страницы «Как это работает».
class HelpSection {
  const HelpSection(this.id, this.icon, this.title, this.body);

  final String id;
  final String icon;
  final String title;
  final String body;
}

/// Страница «Как это работает» на одном языке.
class HelpPage {
  const HelpPage(this.title, this.intro, this.sections);

  final String title;
  final String intro;
  final List<HelpSection> sections;
}

const Map<String, HelpPage> helpPages = {
  "ru": HelpPage(
    "Как это работает",
    "Здесь коротко о том, как вводить ответ, что дают подсказки, как устроены классы, олимпиады и рейтинг.",
    [
      HelpSection(
        "answer",
        "✏️",
        "Как вводить ответ",
        "Ответ проверяется сразу, как только вы его отправите.\n\n**Числа**\n- Дробную часть можно отделять точкой или запятой: `12.5` и `12,5` — одно и то же.\n- Степень десяти пишите так: `1,2·10^3`, `1.2*10^3`, `1.2x10^3` или `1.2e3`. Знак умножения перед 10 нужен: `1,2 10^3` не засчитается.\n- Простую дробь можно ввести как есть, например `3/4`, но тогда без единиц.\n- Ответ засчитывается, если он отличается от верного не больше чем на 1%. Учитель может задать для своей задачи другую точность.\n\n**Единицы измерения**\n- Единицы можно не писать. Тогда ответ считается в единицах задачи: они показаны рядом с полем ответа.\n- Если пишете единицы, переводить ничего не нужно. Для ответа 20 м/с подойдут и `20`, и `20 м/с`, и `72 км/ч`, и `2000 см/с`.\n- Единицы можно писать русскими или латинскими буквами: `м/с` или `m/s`. Степень — `м/с^2` или `м/с²`, произведение — `Н·м` или `Н*м`.\n- Платформа понимает: м, км, дм, см, мм; кг, г, т; с, мс, мин, ч; Н, Дж, кДж, Вт, кВт, Гц, рад. Других единиц она не переводит: пишите их точно как в задаче или не пишите совсем.\n- Если единицы не подходят к задаче, например `20 м` вместо скорости, вы увидите «Неверная размерность ответа».\n\n**Текстовые ответы**\n- Большие и маленькие буквы не различаются, «ё» и «е» считаются одной буквой.\n- У задачи может быть несколько верных вариантов ответа.\n\nОтправлять можно не больше 10 ответов в минуту на одну задачу.",
      ),
      HelpSection(
        "hints",
        "💡",
        "Подсказки и очки",
        "За решённую задачу вы получаете очки. Их столько же, какова сложность задачи: задача сложности 800 приносит 800 очков.\n\n- У задачи может быть до трёх подсказок. Они открываются по одной, по очереди.\n- Каждая открытая подсказка снижает очки за эту задачу на 20%. Всего очки снижаются не больше чем на 60%.\n- После неверного ответа иногда можно открыть подсказку к этой ошибке, например «Похоже, перепутаны км/ч и м/с». Она снижает очки так же, как обычная.\n- Сколько очков задача принесёт сейчас, написано рядом с подсказками.\n- Очки за задачу засчитываются один раз, даже если решить её ещё раз.",
      ),
      HelpSection(
        "explanation",
        "📖",
        "Разбор решения",
        "Разбор — это полное решение задачи от её автора. Он есть не у всех задач.\n\n- Разбор открывается, когда вы решите задачу, или после трёх неверных попыток.\n- Разбор очки не снижает.\n- Если застряли, сначала попробуйте подсказку: разбор показывает решение целиком.",
      ),
      HelpSection(
        "teacher",
        "📝",
        "Проверка учителем и фото решения",
        "- К любой задаче можно приложить фото своего решения.\n- Некоторые задачи проверяет сам учитель. Пока он не проверил, у попытки статус «На проверке».\n- Учитель ставит оценку от 0 до 100. Задача считается решённой при оценке 50 и выше.\n- Если у задачи отметка «Ваш вариант», числа в условии у каждого ученика свои, и ответ у каждого тоже свой.",
      ),
      HelpSection(
        "classes",
        "🏫",
        "Классы и домашние задания",
        "**Для ученика**\n- Учитель даёт код класса из 8 символов или ссылку-приглашение. Код вводится в разделе «Классы».\n- Домашнее задание — это набор задач со сроком сдачи. Решайте задачи как обычно, отдельно сдавать ничего не нужно.\n- Если вы решили задачу ещё до того, как её задали, она тоже засчитывается.\n- Задачу можно решить и после срока, но учитель увидит отметку «Решено после срока».\n- Если к профилю подключён Telegram-бот, о новом задании придёт сообщение.\n- Выйти из класса можно самому, вернуться — по коду учителя.\n\n**Для учителя**\n- Создайте класс и поделитесь кодом или ссылкой. Новый код можно выпустить в любой момент: старый перестанет работать, а ученики останутся в классе.\n- Выдайте задание: выберите задачи и срок сдачи. По каждому ученику видно, что решено в срок, что после срока и что ждёт проверки.",
      ),
      HelpSection(
        "olympiads",
        "🏆",
        "Олимпиады",
        "- Зарегистрируйтесь на олимпиаду до начала или пока она идёт. Решать можно, пока не закончится общее время олимпиады.\n- К каждой задаче нужно отправить ответ и фото решения. Решение задачи можно отправлять снова: учитывается последняя отправка.\n- Своё решение фотографируйте сами. Если такое же фото уже прислал другой участник, отправку не примут.\n- Баллы за задачу ставит жюри. Пока жюри не проверило решение, в таблице стоит балл автопроверки, поэтому таблица во время олимпиады предварительная.\n- Выше тот, у кого больше баллов. При равных баллах выше тот, у кого меньше штраф — это сумма минут от начала олимпиады до последней отправки по каждой задаче с баллами.\n- За 1, 2 и 3 место дают дипломы I, II и III степени, если баллы больше нуля.\n- Разбор задач открывается через сутки после окончания олимпиады.\n- Если ваш рейтинг выше уровня олимпиады, вы участвуете вне конкурса: без места, диплома и изменения рейтинга.\n- Прошедшую олимпиаду можно решить виртуально: со своим таймером на то же время. Там только ответы, без фото, и на официальные места и рейтинг это не влияет.",
      ),
      HelpSection(
        "rating",
        "📈",
        "Рейтинг и звания",
        "**Рейтинг по задачам**\n- Ученики сравниваются по очкам за решённые задачи или по числу решённых задач. Можно выбрать неделю, месяц или всё время и отдельный предмет.\n- Школы и города соревнуются суммой очков своих учеников. Чтобы играть за свою школу, укажите её в профиле.\n\n**Рейтинг олимпиадника**\n- Он считается только по олимпиадам, как на Codeforces. Первая олимпиада начинается с рейтинга 1200.\n- Когда организатор публикует итоги олимпиады, рейтинг растёт или падает. Это зависит от вашего места и от силы соперников: обойти сильного соперника выгоднее, чем слабого.\n- От рейтинга зависит звание: 🌱 Новичок — до 1200, 📗 Ученик — от 1200, 🔬 Знаток — от 1400, 🎓 Эксперт — от 1600, ⭐ Кандидат в мастера — от 1900, 🏅 Мастер — от 2100, 🏆 Гроссмейстер — от 2400, 👑 Легенда — от 3000.",
      ),
    ],
  ),
  "en": HelpPage(
    "How it works",
    "A short guide to entering answers, using hints, and how classes, olympiads and ratings work.",
    [
      HelpSection(
        "answer",
        "✏️",
        "How to enter an answer",
        "Your answer is checked as soon as you send it.\n\n**Numbers**\n- Use a dot or a comma for decimals: `12.5` and `12,5` are the same.\n- Write powers of ten like this: `1,2·10^3`, `1.2*10^3`, `1.2x10^3` or `1.2e3`. The multiplication sign before 10 is required: `1,2 10^3` won't count.\n- A simple fraction such as `3/4` is fine, but without units.\n- An answer counts if it is within 1% of the correct one. A teacher can set a different precision for their task.\n\n**Units**\n- You can leave units out. Then the answer is taken in the task's units, which are shown next to the answer field.\n- If you do write units, you don't need to convert anything. For an answer of 20 m/s, `20`, `20 m/s`, `72 km/h` and `2000 cm/s` all count.\n- Units can be written in Latin or Russian letters: `m/s` or `м/с`. Powers: `m/s^2` or `m/s²`; products: `N·m` or `N*m`.\n- Donish understands: m, km, dm, cm, mm; kg, g, t; s, ms, min, h; N, J, kJ, W, kW, Hz, rad. It doesn't convert other units: write them exactly as in the task, or leave them out.\n- If the units don't fit the task, for example `20 m` for a speed, you'll be told that the dimension is wrong.\n\n**Text answers**\n- Capital and small letters are treated the same.\n- A task can have several correct answers.\n\nYou can send up to 10 answers a minute for one task.",
      ),
      HelpSection(
        "hints",
        "💡",
        "Hints and points",
        "A solved task gives you points equal to its difficulty: a task of difficulty 800 gives 800 points.\n\n- A task can have up to three hints. They open one at a time, in order.\n- Each hint you open takes 20% off the points for that task. Points never drop by more than 60% in total.\n- After a wrong answer you can sometimes open a hint about that mistake, for example, that km/h and m/s seem to be mixed up. It costs the same as a regular hint.\n- The points the task gives right now are shown next to the hints.\n- Points for a task count once, even if you solve it again.",
      ),
      HelpSection(
        "explanation",
        "📖",
        "Solution walkthrough",
        "A walkthrough is the full solution written by the task's author. Not every task has one.\n\n- It opens when you solve the task, or after three wrong attempts.\n- Opening it doesn't cost points.\n- If you're stuck, try a hint first: the walkthrough shows the whole solution.",
      ),
      HelpSection(
        "teacher",
        "📝",
        "Teacher review and solution photos",
        "- You can attach a photo of your solution to any task.\n- Some tasks are checked by the teacher. Until then the attempt shows \"Pending review\".\n- The teacher gives a grade from 0 to 100. The task counts as solved with a grade of 50 or more.\n- If a task is marked \"Your variant\", every student gets their own numbers in the problem and their own answer.",
      ),
      HelpSection(
        "classes",
        "🏫",
        "Classes and homework",
        "**For students**\n- Your teacher gives you an 8-character class code or an invite link. Enter the code in \"Classes\".\n- Homework is a set of tasks with a due date. Solve them as usual; there is nothing separate to hand in.\n- A task you solved before it was assigned counts too.\n- You can still solve a task after the due date, but your teacher will see \"Solved after the deadline\".\n- If the Telegram bot is linked to your profile, you'll get a message about new homework.\n- You can leave a class yourself and come back with the teacher's code.\n\n**For teachers**\n- Create a class and share the code or link. You can issue a new code at any time: the old one stops working and students stay in the class.\n- Assign homework: pick tasks and a due date. For each student you see what was solved on time, what was solved late and what is waiting for review.",
      ),
      HelpSection(
        "olympiads",
        "🏆",
        "Olympiads",
        "- Register before the olympiad starts or while it is running. You can solve tasks until the olympiad's common time window ends.\n- For each task, send an answer and a photo of your solution. You can resend a task: the last submission counts.\n- Take the photo of your own work. If another participant has already sent the same photo, your submission won't be accepted.\n- The jury grades each task. Until the jury has checked a solution, the table shows the automatic check score, so the table during the olympiad is preliminary.\n- More points ranks higher. With equal points, the lower penalty wins: the sum of minutes from the start to the last submission of each task that scored points.\n- Places 1, 2 and 3 get diplomas of I, II and III degree, if the score is above zero.\n- The olympiad's walkthrough opens one day after it ends.\n- If your rating is above the olympiad's level, you take part out of competition: no place, diploma or rating change.\n- You can take a past olympiad virtually, with your own timer of the same length. It's answers only, no photos, and it doesn't affect official places or rating.",
      ),
      HelpSection(
        "rating",
        "📈",
        "Rating and ranks",
        "**Task leaderboard**\n- Students are compared by points for solved tasks or by the number of solved tasks. You can pick a week, a month or all time, and a single subject.\n- Schools and cities compete with the total points of their students. To play for your school, add it to your profile.\n\n**Olympiad rating**\n- It is calculated from olympiads only, like on Codeforces. Your first olympiad starts from a rating of 1200.\n- When the organizer publishes the results, your rating goes up or down. It depends on your place and on how strong your opponents are: beating a strong opponent gives more than beating a weak one.\n- Your rank depends on your rating: 🌱 Newbie below 1200, 📗 Pupil from 1200, 🔬 Specialist from 1400, 🎓 Expert from 1600, ⭐ Candidate Master from 1900, 🏅 Master from 2100, 🏆 Grandmaster from 2400, 👑 Legend from 3000.",
      ),
    ],
  ),
  "tg": HelpPage(
    "Чӣ тавр кор мекунад",
    "Дар ин ҷо мухтасар: ҷавобро чӣ тавр ворид кардан, маслиҳатҳо чӣ медиҳанд ва синфҳо, олимпиадаҳо ва рейтинг чӣ тавр кор мекунанд.",
    [
      HelpSection(
        "answer",
        "✏️",
        "Ҷавобро чӣ тавр ворид кардан",
        "Ҷавоб баробари фиристодан санҷида мешавад.\n\n**Ададҳо**\n- Қисми касриро бо нуқта ё вергул ҷудо кардан мумкин аст: `12.5` ва `12,5` як хел аст.\n- Дараҷаи даҳро чунин нависед: `1,2·10^3`, `1.2*10^3`, `1.2x10^3` ё `1.2e3`. Аломати зарб пеш аз 10 лозим аст: `1,2 10^3` қабул намешавад.\n- Касри оддиро, масалан `3/4`, ҳамин тавр навиштан мумкин аст, вале бе воҳид.\n- Ҷавоб қабул мешавад, агар аз ҷавоби дуруст на бештар аз 1% фарқ кунад. Муаллим метавонад барои масъалаи худ дақиқии дигар гузорад.\n\n**Воҳидҳои ченак**\n- Воҳидро навиштан шарт нест. Он гоҳ ҷавоб бо воҳиди масъала ҳисоб мешавад: он дар назди майдони ҷавоб нишон дода шудааст.\n- Агар воҳид нависед, ягон чизро табдил додан лозим нест. Барои ҷавоби 20 м/с ҳам `20`, ҳам `20 м/с`, ҳам `72 км/ч` ва ҳам `2000 см/с` мувофиқ аст.\n- Воҳидҳоро бо ҳарфҳои русӣ ё лотинӣ навиштан мумкин: `м/с` ё `m/s`. Дараҷа — `м/с^2` ё `м/с²`, зарб — `Н·м` ё `Н*м`.\n- Платформа инҳоро мефаҳмад: м, км, дм, см, мм; кг, г, т; с, мс, мин, ч; Н, Дж, кДж, Вт, кВт, Гц, рад. Воҳидҳои дигарро табдил намедиҳад: онҳоро айнан мисли масъала нависед ё тамоман нанависед. Масалан, `км/соат` қабул намешавад — `км/ч` нависед.\n- Агар воҳид ба масъала мувофиқ набошад, масалан `20 м` ба ҷои суръат, паём мегиред, ки андозагирии ҷавоб нодуруст аст.\n\n**Ҷавобҳои матнӣ**\n- Ҳарфҳои калон ва хурд фарқ намекунанд.\n- Масъала метавонад якчанд ҷавоби дуруст дошта бошад.\n\nБарои як масъала дар як дақиқа то 10 ҷавоб фиристодан мумкин аст.",
      ),
      HelpSection(
        "hints",
        "💡",
        "Маслиҳатҳо ва хол",
        "Барои масъалаи ҳалшуда хол мегиред. Хол ба мураккабии масъала баробар аст: масъалаи мураккабиаш 800 — 800 хол.\n\n- Масъала метавонад то се маслиҳат дошта бошад. Онҳо як-як, бо навбат кушода мешаванд.\n- Ҳар маслиҳати кушодашуда холи ин масъаларо 20% кам мекунад. Хол дар маҷмӯъ на бештар аз 60% кам мешавад.\n- Баъди ҷавоби нодуруст баъзан маслиҳат ба ҳамин хато кушодан мумкин аст, масалан, ки км/ч ва м/с омехта шудаанд. Он холро мисли маслиҳати оддӣ кам мекунад.\n- Ҳоло масъала чанд хол медиҳад, дар назди маслиҳатҳо навишта шудааст.\n- Холи масъала як маротиба ҳисоб мешавад, ҳатто агар онро боз ҳал кунед.",
      ),
      HelpSection(
        "explanation",
        "📖",
        "Таҳлили ҳал",
        "Таҳлил — ҳалли пурраи масъала аз муаллифи он. Он на дар ҳамаи масъалаҳо ҳаст.\n\n- Таҳлил вақте кушода мешавад, ки масъаларо ҳал кунед ё баъди се кӯшиши нодуруст.\n- Таҳлил холро кам намекунад.\n- Агар монда бошед, аввал маслиҳатро санҷед: таҳлил ҳалро пурра нишон медиҳад.",
      ),
      HelpSection(
        "teacher",
        "📝",
        "Санҷиши муаллим ва акси ҳал",
        "- Ба ҳар масъала акси ҳалли худро замима кардан мумкин аст.\n- Баъзе масъалаҳоро худи муаллим месанҷад. То санҷиш ҳолати кӯшиш «Дар санҷиш» аст.\n- Муаллим аз 0 то 100 баҳо мегузорад. Бо баҳои 50 ва болотар масъала ҳалшуда ҳисоб мешавад.\n- Агар дар масъала аломати «Варианти шумо» бошад, ададҳои шарт барои ҳар хонанда гуногунанд ва ҷавоб ҳам гуногун аст.",
      ),
      HelpSection(
        "classes",
        "🏫",
        "Синфҳо ва вазифаҳои хонагӣ",
        "**Барои хонанда**\n- Муаллим рамзи 8-аломатаи синф ё истиноди даъват медиҳад. Рамз дар бахши «Синфҳо» ворид карда мешавад.\n- Вазифаи хонагӣ — маҷмӯи масъалаҳо бо мӯҳлати супоридан. Масъалаҳоро мисли одатӣ ҳал кунед, ҷудогона супоридан лозим нест.\n- Агар масъаларо пеш аз супориш ҳал карда бошед, он ҳам ҳисоб мешавад.\n- Масъаларо баъди мӯҳлат ҳам ҳал кардан мумкин, вале муаллим аломати «Баъди мӯҳлат ҳал шуд»-ро мебинад.\n- Агар Telegram-бот ба профил пайваст бошад, дар бораи вазифаи нав паём меояд.\n- Аз синф худатон баромада метавонед ва бо рамзи муаллим баргаштан мумкин.\n\n**Барои муаллим**\n- Синф созед ва рамз ё истинодро ба хонандагон диҳед. Рамзи навро ҳар вақт сохтан мумкин: рамзи кӯҳна кор намекунад, хонандагон дар синф мемонанд.\n- Вазифа диҳед: масъалаҳо ва мӯҳлатро интихоб кунед. Барои ҳар хонанда дида мешавад, ки чӣ дар мӯҳлат, чӣ баъди мӯҳлат ҳал шуд ва чӣ дар санҷиш аст.",
      ),
      HelpSection(
        "olympiads",
        "🏆",
        "Олимпиадаҳо",
        "- Пеш аз оғоз ё ҳангоми гузаштани олимпиада қайд шавед. То анҷоми вақти умумии олимпиада ҳал кардан мумкин аст.\n- Барои ҳар масъала ҷавоб ва акси ҳалро фиристед. Масъаларо аз нав фиристодан мумкин: фиристодани охирин ҳисоб мешавад.\n- Ҳалли худро худатон акс гиред. Агар ҳамин аксро иштирокчии дигар аллакай фиристода бошад, фиристодан қабул намешавад.\n- Холи масъаларо ҳакамон мегузоранд. То санҷиши ҳакамон дар ҷадвал холи санҷиши худкор аст, бинобар ин ҷадвал ҳангоми олимпиада пешакӣ аст.\n- Касе, ки холаш бештар аст, болотар меистад. Бо холи баробар касе болотар аст, ки ҷаримааш камтар: ин ҷамъи дақиқаҳо аз оғози олимпиада то фиристодани охирин барои ҳар масъалаи холдор аст.\n- Барои ҷойҳои 1, 2 ва 3 дипломи дараҷаи I, II ва III медиҳанд, агар хол аз сифр зиёд бошад.\n- Таҳлили масъалаҳо як шабонарӯз баъди анҷоми олимпиада кушода мешавад.\n- Агар рейтинги шумо аз сатҳи олимпиада баланд бошад, шумо берун аз озмун иштирок мекунед: бе ҷой, диплом ва тағйири рейтинг.\n- Олимпиадаи гузаштаро виртуалӣ ҳал кардан мумкин: бо таймери худ ба ҳамон вақт. Дар он танҳо ҷавобҳо, бе акс, ва он ба ҷойҳои расмӣ ва рейтинг таъсир намерасонад.",
      ),
      HelpSection(
        "rating",
        "📈",
        "Рейтинг ва унвонҳо",
        "**Рейтинг аз рӯи масъалаҳо**\n- Хонандагон аз рӯи холи масъалаҳои ҳалшуда ё шумораи масъалаҳои ҳалшуда муқоиса мешаванд. Ҳафта, моҳ ё тамоми вақт ва фанни алоҳидаро интихоб кардан мумкин.\n- Мактабҳо ва шаҳрҳо бо ҷамъи холи хонандагони худ рақобат мекунанд. Барои бозӣ кардан аз номи мактаби худ, онро дар профил нишон диҳед.\n\n**Рейтинги олимпиадчӣ**\n- Он танҳо аз рӯи олимпиадаҳо ҳисоб мешавад, мисли Codeforces. Олимпиадаи аввал аз рейтинги 1200 оғоз мешавад.\n- Вақте ташкилкунанда натиҷаҳоро нашр мекунад, рейтинг баланд ё паст мешавад. Ин аз ҷои шумо ва қувваи рақибон вобаста аст: аз рақиби қавӣ гузаштан аз рақиби заиф фоиданоктар аст.\n- Унвон аз рейтинг вобаста аст: 🌱 Навкор — то 1200, 📗 Шогирд — аз 1200, 🔬 Донишманд — аз 1400, 🎓 Коршинос — аз 1600, ⭐ Номзади устод — аз 1900, 🏅 Устод — аз 2100, 🏆 Гроссмейстер — аз 2400, 👑 Афсона — аз 3000.",
      ),
    ],
  ),
};
