class ProfanityFilter {
  /// Exact whole-word matches (avoids false positives like "class" or "hell").
  static const Set<String> _exactBannedWords = {
    // --- ENGLISH ---
    'anal', 'anus', 'arse', 'arsehole', 'ass', 'asshat', 'asshole',
    'bastard', 'bitch', 'bitches', 'bitching', 'bitchy', 'blowjob',
    'bollocks', 'boner', 'boob', 'boobs', 'bullshit', 'buttplug',
    'clit', 'clitoris', 'cock', 'cocksucker', 'coon', 'crap', 'cum',
    'cumming', 'cumshot', 'cunt', 'cunts', 'damn', 'dick', 'dickhead',
    'dildo', 'dipshit', 'douche', 'douchebag', 'dumbass', 'dyke',
    'fag', 'faggot', 'fags', 'felch', 'fellate', 'fellatio', 'fuck',
    'fucked', 'fucker', 'fuckers', 'fuckface', 'fucking', 'fuckoff',
    'fucks', 'fucktard', 'goddamn', 'handjob', 'hardcore', 'hoe',
    'homo', 'hooker', 'horny', 'incest', 'jackass', 'jerkoff', 'jizz',
    'kike', 'knob', 'slut', 'sluts', 'slutty', 'milf', 'moron',
    'motherfucker', 'motherfucking', 'muff', 'nazi', 'negro', 'nigga',
    'nigger', 'niggers', 'nob', 'numbnuts', 'nutsack', 'orgasm',
    'paedophile', 'pedophile', 'penis', 'piss', 'pissed', 'pissing',
    'porn', 'porno', 'pornography', 'prick', 'pube', 'pubes', 'pussy',
    'pussies', 'queef', 'rape', 'raped', 'rapist', 'retard', 'retarded',
    'rimjob', 'scrotum', 'semen', 'sex', 'sexy', 'shag', 'shit',
    'shithead', 'shithole', 'shits', 'shitted', 'shitting', 'shitty',
    'skank', 'smegma', 'snatch', 'sonofabitch', 'spic', 'spunk',
    'stripper', 'suck', 'sucks', 'tit', 'tits', 'titties', 'tosser',
    'tranny', 'turd', 'twat', 'vagina', 'viagra', 'vulva', 'wank',
    'wanker', 'wetback', 'whore', 'whores', 'wtf',

    // --- RUSSIAN (Cyrillic) ---
    'бля', 'блядь', 'блять', 'блядина', 'блядский', 'блядун', 'бляха',
    'сука', 'суки', 'сучка', 'сучара', 'сучий',
    'хуй', 'хуи', 'хуя', 'хуем', 'хуе', 'хуйня', 'хуевый', 'хуёвый',
    'хуесос', 'хуила', 'хуило', 'нахуй', 'похуй', 'охуеть', 'ахуеть',
    'пизда', 'пиздец', 'пизды', 'пизду', 'пиздой', 'пиздабол',
    'пиздюк', 'пиздить', 'спиздить', 'распиздяй',
    'ебать', 'ебал', 'ебала', 'ебало', 'ебаный', 'ёбаный', 'ебанат',
    'еблан', 'ебля', 'ебучий', 'выебать', 'заебал', 'заебись',
    'наебать', 'поебать', 'проебать', 'уебок', 'уёбок', 'долбоеб',
    'долбоёб', 'мозгоеб',
    'пидор', 'пидорас', 'пидар', 'пидарас', 'пидрила', 'педик',
    'мудак', 'мудила', 'мудазвон', 'мудень',
    'гандон', 'гондон', 'шлюха', 'шлюхи', 'шлюшка', 'шалава',
    'проститутка', 'курва', 'мразь', 'гнида', 'тварь', 'ублюдок',
    'выблядок', 'дебил', 'даун', 'имбецил', 'кретин', 'лох', 'чмо',
    'чмошник', 'залупа', 'конча', 'дрочить', 'дрочер', 'очко',
    'жопа', 'срать', 'обосраться', 'говно', 'дерьмо', 'ссать',

    // --- RUSSIAN (Translit) ---
    'blya', 'blyad', 'blyat', 'suka', 'suchka', 'hui', 'huy', 'khui',
    'khuy', 'huinya', 'nahui', 'nahuy', 'pohui', 'pohuy', 'ohuet',
    'ahuet', 'pizda', 'pizdec', 'pizdets', 'pizdyuk', 'ebat', 'ebal',
    'ebaniy', 'eblan', 'zaebal', 'zaebis', 'naebat', 'uebok',
    'dolboeb', 'pidor', 'pidoras', 'pidar', 'pidaras', 'pedik',
    'mudak', 'mudila', 'gandon', 'gondon', 'shlyuha', 'shalava',
    'mraz', 'ublyudok', 'debil', 'chmo', 'zalupa', 'govno',

    // --- UZBEK (Latin) ---
    'jalab', 'jalap', 'qotoq', 'qutoq', 'qo\'toq', 'am', 'aming',
    'sikay', 'sikish', 'sikaman', 'sikib', 'siktir', 'sikilgan',
    'dalbayob', 'dalboyob', 'haromi', 'xaromi', 'pidaraz',
    'kot', 'ko\'t', 'kut', 'koting', 'ko\'ting', 'eshak', 'xayvon',
    'hayvon', 'cho\'chqa', 'chochqa', 'it', 'iflos', 'maraz',
    'yiban', 'yban', 'yibanat', 'ambashara', 'amxor', 'qanjig',
    'qanjiq', 'fohisha', 'foxisha', 'dayus', 'besoqol', 'hezalak',
    'xezalak', 'so\'tak', 'sotak', 'ahmoq', 'axmoq', 'tentak',
    'jinni', 'mol', 'tovuqmiya', 'kaltafahm', 'yaramas', 'lanati',
    'la\'nati', 'padarlanat', 'padarla\'nat', 'enangni', 'onangni',
    'singlingni', 'opangni', 'og\'zingga', 'ogzingga',

    // --- UZBEK (Cyrillic) ---
    'жалаб', 'жалап', 'қўтоқ', 'қутоқ', 'ам', 'сикай', 'сикиш',
    'сикаман', 'сикиб', 'сиктир', 'далбаёб', 'ҳароми', 'хароми',
    'кўт', 'кут', 'ифлос', 'мараз', 'йибан', 'қанжиқ', 'фоҳиша',
    'даюс', 'ҳезалак', 'хезалак', 'сўтак', 'аҳмоқ', 'ахмоқ',
    'тентак', 'жинни', 'ярамас', 'лаънати', 'падалаънат',
  };

  /// Root prefixes for heavily inflected words (catches variations/endings).
  /// Keep prefixes specific enough to avoid false positives.
  static const List<String> _bannedPrefixes = [
    // English
    'motherfuck', 'cocksuck', 'bullshit', 'asshole', 'dickhead',
    // Russian
    'бляд', 'хуе', 'хуё', 'хуй', 'пизд', 'ебан', 'ёбан', 'ебат',
    'ебл', 'заеб', 'наеб', 'выеб', 'проеб', 'уеб', 'уёб', 'долбоеб',
    'долбоёб', 'пидор', 'пидар', 'муда', 'шлюх',
    // Uzbek
    'qotoq', 'qutoq', 'sikish', 'sikib', 'sikay', 'siktir',
    'dalbayob', 'dalboyob', 'jalab', 'haromi', 'xaromi', 'hezalak',
    'қўтоқ', 'қутоқ', 'сикиш', 'сикай', 'сиктир', 'далбаёб', 'жалаб',
  ];

  /// Normalizes text: lowercases, unifies apostrophes, replaces leetspeak,
  /// and collapses 3+ repeated characters (e.g., "fuuuck" -> "fuck").
  static String _normalize(String input) {
    final lower = input
        .toLowerCase()
        .replaceAll('‘', "'")
        .replaceAll('’', "'")
        .replaceAll('`', "'");

    final leetFixed = lower
        .replaceAll('@', 'a')
        .replaceAll('4', 'a')
        .replaceAll('3', 'e')
        .replaceAll('1', 'i')
        .replaceAll('!', 'i')
        .replaceAll('0', 'o')
        .replaceAll('\$', 's')
        .replaceAll('5', 's')
        .replaceAll('7', 't');

    return leetFixed.replaceAllMapped(
      RegExp(r'(.)\1{2,}'),
      (match) => match.group(1)!,
    );
  }

  static bool _isBannedWord(String normalizedWord) {
    if (normalizedWord.isEmpty) return false;
    if (_exactBannedWords.contains(normalizedWord)) return true;

    // Strip apostrophes for Uzbek words like "ko't" / "qo'toq"
    final stripped = normalizedWord.replaceAll("'", '');
    if (_exactBannedWords.contains(stripped)) return true;

    for (final prefix in _bannedPrefixes) {
      if (stripped.startsWith(prefix)) return true;
    }
    return false;
  }

  /// Returns `true` if [text] contains any banned word.
  static bool hasBadWords(String text) {
    if (text.trim().isEmpty) return false;

    final normalized = _normalize(text);
    final words = normalized.split(RegExp(r"[^\p{L}']+", unicode: true));

    for (final word in words) {
      if (_isBannedWord(word)) return true;
    }
    return false;
  }

  /// Returns unique bad words found in [text].
  static List<String> findBadWords(String text) {
    if (text.trim().isEmpty) return const [];

    final normalized = _normalize(text);
    final words = normalized.split(RegExp(r"[^\p{L}']+", unicode: true));

    return words.where(_isBannedWord).toSet().toList();
  }

  /// Replaces matched bad words with asterisks (e.g., "shit" -> "****").
  static String censor(String text) {
    return text.replaceAllMapped(
      RegExp(r"[\p{L}'@431!0\$57]+", unicode: true),
      (match) {
        final raw = match.group(0)!;
        final normalized = _normalize(raw);
        if (_isBannedWord(normalized)) {
          return '*' * raw.length;
        }
        return raw;
      },
    );
  }
}
