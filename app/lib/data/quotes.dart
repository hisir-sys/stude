/// Lines shown on the dark focus screen. One is picked from the time of day,
/// so it changes every half minute without needing any state.
const _en = [
  "Come on, don't stop.",
  'Work harder. Future you is watching.',
  'One more page. Then one more.',
  "Boards don't care how tired you are. Keep going.",
  'Small steps, every single day.',
  "You didn't come this far to quit now.",
  'Focus. Everything else can wait.',
  'Discipline beats motivation.',
  "Stay with it. You're doing great.",
  'Phone down. Mind on.',
  'Hard now, easy on exam day.',
  'Every minute counts. Keep going.',
  "You are building something. Don't stop.",
  'Be proud of this hour.',
];

const _hi = [
  'चलो, रुकना मत।',
  'और मेहनत करो। भविष्य का तुम देख रहा है।',
  'एक पन्ना और। फिर एक और।',
  'बोर्ड को तुम्हारी थकान से फ़र्क नहीं पड़ता। लगे रहो।',
  'छोटे कदम, हर रोज़।',
  'इतनी दूर आए हो, अब मत छोड़ो।',
  'ध्यान लगाओ। बाकी सब इंतज़ार कर सकता है।',
  'अनुशासन, मोटिवेशन से बड़ा है।',
  'डटे रहो। तुम बहुत अच्छा कर रहे हो।',
  'फ़ोन नीचे, दिमाग़ चालू।',
  'अभी मुश्किल, परीक्षा के दिन आसान।',
  'हर मिनट मायने रखता है। चलते रहो।',
  'तुम कुछ बना रहे हो। रुकना मत।',
  'इस घंटे पर गर्व करो।',
];

String focusQuote(String lang, DateTime now) {
  final l = lang == 'hi' ? _hi : _en;
  return l[(now.millisecondsSinceEpoch ~/ 30000) % l.length];
}
