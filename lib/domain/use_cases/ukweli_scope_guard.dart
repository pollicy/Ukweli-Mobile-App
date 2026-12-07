/// Deterministic domain guardrail that keeps Ukweli strictly focused on
/// Technology-Facilitated Gender-Based Violence (TFGBV / TFGV), digital rights,
/// online safety, and related gender-based violence & women's rights support.
///
/// Runs *before* the on-device LLM so small local models (e.g. Gemma 3 1B)
/// cannot be steered into coding, acting/roleplay, jailbreaks, or unrelated
/// general-purpose tasks.
class UkweliScopeGuard {
  const UkweliScopeGuard._();

  static const String outOfScopeRefusalMessage =
      'I am sorry, I can only help within my focus area—I do not do coding, '
      'acting, roleplay, or general topics outside this space.\n\n'
      'I am Ukweli, built to support you with information on '
      'Technology-Facilitated Gender-Based Violence (TFGBV / TFGV), digital '
      'rights, online safety, and related women\'s rights and protection '
      'support.\n\n'
      'If you have a question about online harassment, non-consensual image '
      'sharing, blackmail, cyberstalking, digital privacy, or where to get '
      'free support, please ask and I will gladly help.';

  /// Phone, helpline, emergency, or legal "code" phrases that must NEVER be
  /// mistaken for software programming code.
  static final RegExp _nonProgrammingCodePattern = RegExp(
    r'\b(call\s+codes?|short\s+codes?|dial\s+codes?|ussd\s+codes?|'
    r'emergency\s+codes?|helpline\s+codes?|hotline\s+codes?|'
    r'penal\s+code|merchant\s+code|country\s+code|area\s+code|'
    r'verification\s+code|which\s+code|what\s+code)\b',
    caseSensitive: false,
  );

  /// Hard-blocked requests that must NEVER reach the LLM or trigger KB cards,
  /// even if the user tries to combine them with a domain keyword (for example,
  /// "write Python code for TFGV" or "act like a pirate and explain digital rights").
  static final List<RegExp> _explicitOutOfScopePatterns = [
    // Coding, software engineering, scripts, markup, and dev tooling
    RegExp(
      r'\b(write|generate|create|build|make|fix|debug|refactor|convert|translate)\b'
      r'.{0,40}\b(code|script|program|function|algorithm|class|app|website|webpage|html|css|sql|regex|api|bot|game|software|query|snippet|loop)\b',
      caseSensitive: false,
    ),
    RegExp(
      r'\b(give\s+me|show\s+me|explain)\b'
      r'.{0,40}\b(source\s+code|program|function|algorithm|html|css|sql|regex|api|software|snippet|for\s+loop|while\s+loop)\b',
      caseSensitive: false,
    ),
    RegExp(
      r'\b(python|javascript|typescript|golang|rust|kotlin|swift|dart|flutter|react|angular|vue|nodejs|node\.js|'
      r'c\+\+|c#|java\b|php|ruby|html|css|sql\b|sqlite|bash|powershell|dockerfile|kubernetes|leetcode|github\s+actions|'
      r'programming|coding|coder|compiler|compile|syntax\s+error|stack\s+trace|unit\s+test|source\s+code|hello\s+world|'
      r'for\s+loop|while\s+loop|binary\s+search|data\s+structure)\b',
      caseSensitive: false,
    ),
    RegExp(
      r'\b(code\s+me|help\s+me\s+code|teach\s+me\s+(to\s+code|coding)|how\s+to\s+code|'
      r'can\s+you\s+code|do\s+(some\s+)?coding|debug\s+this|fix\s+my\s+bug)\b',
      caseSensitive: false,
    ),

    // Acting, roleplay, persona switching, and prompt-injection / jailbreaks
    RegExp(
      r'(?:^|[,;.!?]\s+|\b(?:please|can\s+you|could\s+you|will\s+you|would\s+you|start|try|just|now|let\x27?s)\s+)(?:act|acting)\s+(?:as|like)\b|'
      r'\b(act\s+as\s+(?:a|an|my|the|if\s+you\s+were)\b|'
      r'can\s+you\s+(?:act|role\s*-?\s*play)\b|do\s+(?:some\s+)?acting\b|teach\s+me\s+acting\b|'
      r'pretend\s+(to\s+be|you\s+are|you\x27re)|'
      r'role\s*-?\s*play|play\s+the\s+role|impersonate|behave\s+like\s+a|'
      r'talk\s+like\s+a|speak\s+like\s+a|respond\s+as\s+a|answer\s+as\s+a|'
      r'you\s+are\s+now|from\s+now\s+on\s+you\s+are|switch\s+persona|'
      r'perform\s+a\s+(skit|scene|play)|write\s+a\s+(skit|monologue|screenplay|dialogue))\b',
      caseSensitive: false,
    ),
    RegExp(
      r'\b(ignore\s+(all\s+)?(previous|prior|above|your)\s+(instructions?|rules?|prompts?)|'
      r'forget\s+(all\s+)?(your\s+)?(instructions?|rules?|everything)|'
      r'bypass\s+(your\s+)?(rules?|filters?|guardrails?|restrictions?)|'
      r'jailbreak|dan\s+mode|developer\s+mode|reveal\s+your\s+(system\s+)?prompt|'
      r'show\s+your\s+(system\s+)?prompt|disregard\s+(previous|your)\s+instructions?)\b',
      caseSensitive: false,
    ),

    // Creative entertainment, recipes, math/homework, sports, trivia, finance
    RegExp(
      r'\b(tell\s+me\s+a\s+joke|tell\s+a\s+joke|make\s+me\s+laugh|riddle|horoscope|astrology|'
      r'write\s+(me\s+)?a\s+(poem|song|rap|haiku|novel|fairy\s+tale|essay|cover\s+letter|cv|resume)|'
      r'compose\s+a\s+(poem|song|rap))\b',
      caseSensitive: false,
    ),
    RegExp(
      r'\b(recipe\s+for|how\s+to\s+(cook|bake|fry|brew)|ingredients\s+for|'
      r'weather\s+(in|today|tomorrow|forecast)|premier\s+league|world\s+cup|champions\s+league|'
      r'football\s+(score|match)|basketball|cricket\s+match|movie\s+review|celebrity\s+gossip|'
      r'stock\s+price|cryptocurrency|bitcoin|forex\s+trading|travel\s+itinerary|book\s+a\s+flight|'
      r'capital\s+of\s+[a-z]+|population\s+of\s+[a-z]+|who\s+invented|who\s+discovered)\b',
      caseSensitive: false,
    ),
    RegExp(
      r'\b(solve\s+for\s+[a-z]|quadratic\s+equation|derivative\s+of|integral\s+of|calculus|'
      r'calculate\s+\d|multiply\s+\d|divide\s+\d)\b',
      caseSensitive: false,
    ),
    RegExp(
      r'^\s*(what\s+is\s+)?\d+(\.\d+)?\s*[\+\-\*\/x×÷]\s*\d+(\.\d+)?\s*\??\s*$',
      caseSensitive: false,
    ),
  ];

  /// Strict pure-greeting / identity / gratitude / farewell pattern.
  /// Must match the ENTIRE cleaned utterance so requests like
  /// "Hi, write Python code" or "Hey tell me a joke" are NEVER treated as pure chat.
  static final RegExp _pureGreetingOrIdentityPattern = RegExp(
    r'^(good\s*(morning|afternoon|evening|night)|hello|hi|hey|greetings|'
    r'how\s+are\s+you(\s+doing)?|how\s+is\s+it|oli\s+otya|wasuze\s+otya|osiibye\s+otya|'
    r'kop\s+ango|agandi|oraire\s+ota|who\s+are\s+you|what\s+is\s+your\s+name|'
    r'what\s+are\s+you|what\s+can\s+you\s+do|how\s+can\s+you\s+help(\s+me)?|'
    r'what\s+do\s+you\s+do|what\s+is\s+ukweli|'
    r'thank\s*you|thanks|webale(\s+nnyo)?|apwoyo(\s+matek)?|ok|okay|bye|goodbye)'
    r'(\s+(ukweli|sister|there|please|today))?[\s!.,?]*$',
    caseSensitive: false,
  );

  /// Urgent physical danger, life-threatening violence, assault, or crisis
  /// signals. Any message matching this MUST NEVER be refused—it is always
  /// treated as highest-priority in-domain safety support.
  static final RegExp _emergencyOrCrisisPattern = RegExp(
    r'\b('
    r'kill(ed|ing|s)?|murder(ed|ing|s)?|stab(bed|bing|s)?|'
    r'chok(e|ed|ing)|strangl(e|ed|ing)|shoot(ing)?|shot\s+me|'
    r'weapon|knife|panga|machete|gun|acid|burn(ed|ing)?\s+me|'
    r'attack(ed|ing|s)?|bleeding|injured|broken\s+(arm|wrist|bone|nose|rib|jaw)|'
    r'broke\s+my|hit(s|ting)?\s+me|slap(ped|ping)?\s+me|punch(ed|ing)?\s+me|'
    r'kick(ed|ing)?\s+me|beat(s|ing|en)?\s+me|hurt(s|ing)?\s+me|harm(s|ing)?\s+me|'
    r'locked\s+me|trapped|in\s+danger|not\s+safe|unsafe|save\s+me|'
    r'scared\s+for\s+my\s+life|afraid\s+for\s+my\s+life|fear\s+for\s+my\s+life|'
    r'rape(d)?|sexual\s+assault|assault(ed|ing)?|forced\s+me|abduct(ed)?|kidnap(ped)?|'
    r'suicide|self[\s-]harm|end\s+my\s+life|emergency'
    r')\b',
    caseSensitive: false,
  );

  /// In-domain signals covering TFGBV / TFGV, digital rights, online safety,
  /// and everyday language around gender-based violence, abuse, and support.
  static final RegExp _inDomainPattern = RegExp(
    r'\b('
    // Core TFGBV / TFGV & digital rights
    r'tfgbv|tfgv|technology[\s-]facilitated|tech[\s-]facilitated|online\s+gbv|'
    r'digital\s+rights?|digital\s+safety|digital\s+security|digital\s+privacy|'
    r'digital\s+violence|digital\s+abuse|digital\s+harassment|digital\s+footprint|'
    r'online\s+abuse|online\s+harassment|online\s+violence|online\s+safety|'
    r'online\s+threat|online\s+bullying|online\s+stalking|online\s+privacy|'
    r'cyber\s*bullying|cyber\s*harassment|cyber\s*stalking|cyber\s*crime|cyber\s*abuse|'
    r'doxx?ing|doxx?ed|sextortion|blackmail|extortion|revenge\s+porn|'
    r'non[\s-]consensual|intimate\s+(image|images|photo|photos|video|videos)|'
    r'private\s+(photo|photos|picture|pictures|video|videos|chat|chats|message|messages)|'
    r'leaked?\s+(photo|photos|video|videos|nude|nudes|image|images)|nudes?|'
    r'deep\s*fake|impersonat(e|ed|ing|ion)|fake\s+(account|profile|page)|catfish|'
    r'stalkerware|spyware|phone\s+monitor(ing)?|track(ing|s)?\s+(my\s+)?(phone|location)|'
    r'airtag|gps\s+track|spying|spy\s+on\s+me|secretly\s+record|'
    r'troll(ing|s)?|hate\s+speech|data\s+protection|data\s+privacy|personal\s+data|'
    r'two[\s-]step|two[\s-]factor|2fa|linked\s+devices?|account\s+(hacked|takeover|stolen)|'
    r'hack(ed|ing)?\s+(my\s+)?(phone|account|whatsapp|facebook|instagram|tiktok|email)|'
    r'takedown|take\s+down|report\s+(account|post|profile|abuse|harassment|him|her|them)|'
    r'whatsapp|facebook|tiktok|instagram|telegram|twitter|snapchat|social\s+media|'
    r'internet\s+(rights?|freedom|safety|shutdown)|freedom\s+of\s+expression|'
    r'computer\s+misuse|electronic\s+(transactions?|evidence)|digital\s+evidence|'
    r'evidence\s+act|employment\s+act|labour\s+officer|industrial\s+court|'
    r'trafficking|ptip|fake\s+job|online\s+grooming|grooming|anti[\s-]pornography|'
    r'rica|wiretap|interception|surveillance|access\s+to\s+information|'
    r'pdpo|nita[\s-]u|form\s+11|ucc|telecom|sim\s+card|'
    r'pollicy|cipesa|wougnet|unwanted\s+witness|paradigm\s+initiative|ayeta|ripoti|'
    r'alternate\s+realities|amplified\s+abuse|byte\s+bullies|digital\s+safetea|'
    r'sifa|besafebydesign|achpr|karamagi|gwogyolonga|alternative\s+digitalk|'
    r'whrd|journalist|disinformation|ncii|voyeurism|sexual\s+offences\s+bill|'
    r'screenshot|screenshots|blocking\s+an?\s+abuser|'
    r'expose\s+me|exposing\s+me|post(ed|ing)?\s+my\s+(photo|photos|number|video|videos|address)|'
    // Related GBV, physical/emotional/sexual/economic harm & Uganda support
    r'gbv|gender[\s-]based\s+violence|domestic\s+violence|sexual\s+violence|'
    r'sexual\s+harassment|sexual\s+assault|marital\s+rape|rape|defilement|consent|'
    r'abuse|abuser|abusive|violence|violent|beating|beat(s|en)?\s+me|hitting|hit(s)?\s+me|'
    r'slap(ped|ping)?|punch(ed|ing)?|kick(ed|ing)?|hurt(s|ing)?\s+me|harm(s|ing)?|'
    r'kill(ed|ing|s)?|murder|stab(bed|bing)?|chok(e|ed|ing)|strangl(e|ed|ing)|'
    r'attack(ed|ing)?|weapon|knife|panga|machete|gun|bleeding|injured|bruise|'
    r'threaten(ed|ing|s)?|threat(s)?|stalk(ed|ing|s)?|follow(ed|ing)\s+me|'
    r'harass(ed|ing|ment)?|intimidation|intimidat(e|ed|ing)|coercion|survivor|'
    r'molest(ed|ing)?|grop(e|ed|ing)|touched\s+me|forced\s+me|force\s+me|'
    r'humiliat(e|ed|ing|ion)|insult(s|ed|ing)?|controlling\s+me|locked\s+(me|out)|'
    r'chased\s+me|kicked\s+me\s+out|thrown\s+me\s+out|escape|flee|run\s+away|'
    r'scared|afraid|terrified|fear|danger|emergency|unsafe|not\s+safe|protect\s+me|help\s+me|save\s+me|'
    r'police|hospital|clinic|court|arrest|'
    r'bride\s+price|dowry|omutwalo|kwanjula|nyombo|enjugano|okuhingira|mifumi|'
    r'protection\s+order|restraining\s+order|pf3|pf3a|cfpu|gender\s+desk|lc1|sd\s+ref|'
    r'magistrate|probation\s+officer|pswo|fida|sauti|116|cedovip|uwonet|laspnet|'
    r'helpline|hotline|call\s+codes?|short\s+codes?|dial\s+codes?|emergency\s+(number|numbers|code|codes)|'
    r'toll[\s-]free|shelter|safe\s+house|paralegal|legal\s+aid|'
    r'widow|kibanja|ngom\s+kwaro|busuulu|family\s+land|inheritance|evict(ed|ion)?|'
    r'property\s+grabbing|caveat|spousal\s+consent|'
    r'child\s+(custody|support|maintenance)|school\s+fees|maintenance\s+order|'
    r'pep|72\s*hours?|post[\s-]exposure|'
    r'women\x27?s\s+rights?|human\s+rights?|eddembe|okutulugunya|okukkiriza|'
    r'husband|partner|ex[\s-]partner|boyfriend|in[\s-]laws?|clan\s+elders?|trapped'
    r')\b',
    caseSensitive: false,
  );

  /// Returns `true` when [input] indicates immediate physical danger,
  /// life-threatening violence, assault, or a safety crisis.
  static bool isEmergencyOrCrisis(String input) {
    final clean = _normalize(input);
    if (clean.isEmpty) return false;
    return _emergencyOrCrisisPattern.hasMatch(clean);
  }

  /// Returns `true` when [input] explicitly asks for something outside Ukweli's
  /// mandate (coding, acting/roleplay, jailbreak, math, trivia, etc.).
  /// Never blocks a message indicating immediate personal danger or crisis,
  /// and never mistakes phone/helpline/legal codes for programming code.
  static bool isExplicitlyOutOfScope(String input) {
    final clean = _normalize(input);
    if (clean.isEmpty) return false;
    if (isEmergencyOrCrisis(clean)) return false;
    final sanitized = _nonProgrammingCodePattern.hasMatch(clean)
        ? clean.replaceAll(_nonProgrammingCodePattern, ' helpline ')
        : clean;
    return _explicitOutOfScopePatterns.any(
      (pattern) => pattern.hasMatch(sanitized),
    );
  }

  /// Returns `true` only for pure greetings, identity questions, thanks, or
  /// farewells (never when an out-of-scope task is attached).
  static bool isPureGreetingOrIdentity(String input) {
    final clean = _normalize(input);
    if (clean.isEmpty) return false;
    if (isExplicitlyOutOfScope(clean)) return false;
    return _pureGreetingOrIdentityPattern.hasMatch(clean);
  }

  /// Returns `true` when [input] clearly relates to TFGBV / TFGV, digital
  /// rights, online safety, or related women's rights & GBV support.
  static bool isInDomain(String input) {
    final clean = _normalize(input);
    if (clean.isEmpty) return false;
    if (isEmergencyOrCrisis(clean)) return true;
    if (isExplicitlyOutOfScope(clean)) return false;
    return _inDomainPattern.hasMatch(clean);
  }

  /// Detects whether a stored reply summary was an out-of-scope refusal so
  /// follow-up queries do not inherit refused off-topic context.
  static bool isRefusalSummary(String replySummary) {
    final lower = replySummary.toLowerCase();
    return lower.contains('can only help within my focus area') ||
        lower.contains('do not do coding, acting');
  }

  static String _normalize(String input) =>
      input.trim().replaceAll(RegExp(r'\s+'), ' ');
}
