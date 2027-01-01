/// Data + scoring for the Kagoshima roleplay street game.
///
/// Pure Dart (no Flutter imports) so dialogue integrity, scoring and
/// speech fuzzy-matching can be unit-tested without widgets.
library;

class RoleplayLocation {
  const RoleplayLocation({
    required this.id,
    required this.nameJa,
    required this.nameVi,
    required this.sign,
    required this.x,
    required this.y,
    required this.colorValue,
  });

  final String id;
  final String nameJa;
  final String nameVi;

  /// Short Japanese sign painted on the building.
  final String sign;

  /// Position on the street scene, 0..1 fractions.
  final double x;
  final double y;
  final int colorValue;
}

class ReplyChoice {
  const ReplyChoice({
    required this.ja,
    required this.reading,
    required this.vi,
    required this.points,
    required this.feedbackVi,
    required this.keywords,
  });

  final String ja;
  final String reading;
  final String vi;

  /// 10 = polite/correct, 5 = understandable but casual, 0 = wrong/rude.
  final int points;
  final String feedbackVi;

  /// Core phrases used to fuzzy-match microphone speech recognition.
  final List<String> keywords;
}

class DialogueStep {
  const DialogueStep({
    required this.npcJa,
    required this.npcReading,
    required this.npcVi,
    required this.choices,
  });

  final String npcJa;
  final String npcReading;
  final String npcVi;
  final List<ReplyChoice> choices;
}

class RoleplayCharacter {
  const RoleplayCharacter({
    required this.id,
    required this.locationId,
    required this.name,
    required this.roleVi,
    required this.face,
    required this.questVi,
    required this.level,
    required this.steps,
    required this.doneVi,
  });

  final String id;
  final String locationId;
  final String name;
  final String roleVi;

  /// Emoji face shown on the street and in dialogue.
  final String face;
  final String questVi;
  final String level;
  final List<DialogueStep> steps;
  final String doneVi;

  int get maxPoints => steps.fold(
        0,
        (sum, s) =>
            sum +
            s.choices.map((c) => c.points).reduce((a, b) => a > b ? a : b),
      );
}

/// A playable city in the roleplay world. Future cities plug in by adding
/// their own locations/characters and flipping [unlocked] to true.
class RoleplayCity {
  const RoleplayCity({
    required this.id,
    required this.nameJa,
    required this.nameVi,
    required this.unlocked,
    required this.noteVi,
  });

  final String id;
  final String nameJa;
  final String nameVi;
  final bool unlocked;
  final String noteVi;
}

/// Kagoshima first (where the user lives); Dazaifu, Hakata, Fukuyama and
/// Hiroshima are places he has lived and will open in later updates.
const List<RoleplayCity> roleplayCities = [
  RoleplayCity(
    id: 'kagoshima',
    nameJa: '鹿児島',
    nameVi: 'Kagoshima',
    unlocked: true,
    noteVi: 'Đang mở',
  ),
  RoleplayCity(
    id: 'dazaifu',
    nameJa: '太宰府',
    nameVi: 'Dazaifu',
    unlocked: true,
    noteVi: 'Đang mở',
  ),
  RoleplayCity(
    id: 'hakata',
    nameJa: '博多',
    nameVi: 'Hakata',
    unlocked: false,
    noteVi: 'Sắp ra mắt',
  ),
  RoleplayCity(
    id: 'fukuyama',
    nameJa: '福山',
    nameVi: 'Fukuyama',
    unlocked: false,
    noteVi: 'Sắp ra mắt',
  ),
  RoleplayCity(
    id: 'hiroshima',
    nameJa: '広島',
    nameVi: 'Hiroshima',
    unlocked: false,
    noteVi: 'Sắp ra mắt',
  ),
];

const List<RoleplayLocation> kagoshimaLocations = [
  RoleplayLocation(
    id: 'station',
    nameJa: '鹿児島中央駅',
    nameVi: 'Ga Kagoshima-Chuo',
    sign: '駅',
    x: 0.08,
    y: 0.30,
    colorValue: 0xFF3D5368,
  ),
  RoleplayLocation(
    id: 'tenmonkan',
    nameJa: '天文館',
    nameVi: 'Phố Tenmonkan',
    sign: '天文館',
    x: 0.32,
    y: 0.18,
    colorValue: 0xFF963D43,
  ),
  RoleplayLocation(
    id: 'combini',
    nameJa: 'コンビニ',
    nameVi: 'Cửa hàng tiện lợi',
    // Brand sign (was コンビニ twice: vertical board + top sign).
    sign: 'MINAMI マート',
    x: 0.55,
    y: 0.34,
    colorValue: 0xFF1E7A5A,
  ),
  RoleplayLocation(
    id: 'ramen',
    nameJa: 'ラーメン屋',
    nameVi: 'Quán ramen',
    sign: 'ラーメン',
    x: 0.76,
    y: 0.16,
    colorValue: 0xFFB56B35,
  ),
  RoleplayLocation(
    id: 'postoffice',
    nameJa: '郵便局',
    nameVi: 'Bưu điện',
    sign: '郵便局',
    x: 0.94,
    y: 0.18,
    colorValue: 0xFFC0392B,
  ),
  RoleplayLocation(
    id: 'supermarket',
    nameJa: 'スーパー',
    nameVi: 'Siêu thị',
    sign: 'スーパー',
    x: 0.97,
    y: 0.34,
    colorValue: 0xFF2E7D32,
  ),
  RoleplayLocation(
    id: 'vending',
    nameJa: '自動販売機',
    nameVi: 'Máy bán nước tự động',
    sign: '自販機',
    x: 0.99,
    y: 0.20,
    colorValue: 0xFF1565C0,
  ),
  RoleplayLocation(
    id: 'shiyakusho',
    nameJa: '市役所',
    nameVi: 'Ủy ban thành phố',
    sign: '市役所',
    x: 0.90,
    y: 0.36,
    colorValue: 0xFF476A78,
  ),
];

const List<RoleplayCharacter> kagoshimaCharacters = [
  RoleplayCharacter(
    id: 'combini-staff',
    locationId: 'combini',
    name: 'Yuki',
    roleVi: 'Nhân viên combini',
    face: '🧑‍💼',
    questVi: 'Mua onigiri và thanh toán',
    level: 'N5',
    doneVi: 'Bạn đã mua xong onigiri ở combini!',
    steps: [
      DialogueStep(
        npcJa: 'いらっしゃいませ！何をお探しですか？',
        npcReading: 'irasshaimase! nani o osagashi desu ka?',
        npcVi: 'Xin chào quý khách! Bạn đang tìm gì ạ?',
        choices: [
          ReplyChoice(
            ja: 'すみません、おにぎりはどこですか？',
            reading: 'sumimasen, onigiri wa doko desu ka?',
            vi: 'Xin lỗi, onigiri ở đâu ạ?',
            points: 10,
            feedbackVi:
                'Rất lịch sự! Mở đầu bằng すみません khi hỏi nhân viên là chuẩn.',
            keywords: ['おにぎりはどこ', 'おにぎり'],
          ),
          ReplyChoice(
            ja: 'おにぎり、どこ？',
            reading: 'onigiri, doko?',
            vi: 'Onigiri đâu?',
            points: 5,
            feedbackVi:
                'Hiểu được nhưng hơi cụt. Thêm すみません và ですか sẽ lịch sự hơn.',
            keywords: ['おにぎりどこ'],
          ),
          ReplyChoice(
            ja: 'おにぎりをください、今すぐ！',
            reading: 'onigiri o kudasai, ima sugu!',
            vi: 'Cho tôi onigiri, ngay lập tức!',
            points: 0,
            feedbackVi:
                '今すぐ (ngay lập tức) nghe như ra lệnh, dễ làm nhân viên khó xử.',
            keywords: ['今すぐ'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: 'おにぎりはあちらです。温めますか？',
        npcReading: 'onigiri wa achira desu. atatamemasu ka?',
        npcVi: 'Onigiri ở phía kia ạ. Bạn có hâm nóng không?',
        choices: [
          ReplyChoice(
            ja: 'はい、お願いします。',
            reading: 'hai, onegai shimasu.',
            vi: 'Vâng, nhờ bạn hâm giúp.',
            points: 10,
            feedbackVi: 'お願いします là câu cửa miệng lịch sự khi nhờ việc.',
            keywords: ['お願いします', '温めて'],
          ),
          ReplyChoice(
            ja: 'うん、温めて。',
            reading: 'un, atatamete.',
            vi: 'Ừ, hâm đi.',
            points: 5,
            feedbackVi:
                'うん chỉ dùng với bạn bè thân. Với nhân viên nên nói はい.',
            keywords: ['うん'],
          ),
          ReplyChoice(
            ja: 'いらない。',
            reading: 'iranai.',
            vi: 'Không cần.',
            points: 0,
            feedbackVi:
                'いらない nói trống không nghe cộc. Hãy nói 大丈夫です (không sao ạ).',
            keywords: ['いらない'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: '合計150円です。袋はご利用ですか？',
        npcReading: 'goukei hyaku gojuu en desu. fukuro wa goriyou desu ka?',
        npcVi: 'Tổng cộng 150 yên ạ. Bạn có dùng túi không?',
        choices: [
          ReplyChoice(
            ja: '袋は大丈夫です。カードで払います。',
            reading: 'fukuro wa daijoubu desu. kaado de haraimasu.',
            vi: 'Túi thì không cần ạ. Tôi trả bằng thẻ.',
            points: 10,
            feedbackVi: '大丈夫です là cách từ chối nhẹ nhàng rất hay dùng ở Nhật.',
            keywords: ['大丈夫', 'カードで払'],
          ),
          ReplyChoice(
            ja: '袋、ちょうだい。',
            reading: 'fukuro, choudai.',
            vi: 'Cho cái túi.',
            points: 5,
            feedbackVi:
                'ちょうだい là cách nói trẻ con/bạn bè. Người lớn dùng ください.',
            keywords: ['ちょうだい'],
          ),
          ReplyChoice(
            ja: '高い！安くして。',
            reading: 'takai! yasuku shite.',
            vi: 'Đắt quá! Giảm giá đi.',
            points: 0,
            feedbackVi: 'Combini không mặc cả được đâu bạn nhé.',
            keywords: ['安くして', '高い'],
          ),
        ],
      ),
    ],
  ),
  RoleplayCharacter(
    id: 'ramen-owner',
    locationId: 'ramen',
    name: 'Tanaka',
    roleVi: 'Chủ quán ramen',
    face: '👨‍🍳',
    questVi: 'Gọi một bát ramen Kagoshima',
    level: 'N5–N4',
    doneVi: 'Bát ramen Kagoshima đã sẵn sàng, mời bạn!',
    steps: [
      DialogueStep(
        npcJa: 'いらっしゃい！何名様ですか？',
        npcReading: 'irasshai! nanmei-sama desu ka?',
        npcVi: 'Xin chào! Quý khách đi mấy người ạ?',
        choices: [
          ReplyChoice(
            ja: '一人です。カウンターでお願いします。',
            reading: 'hitori desu. kauntaa de onegai shimasu.',
            vi: 'Một người ạ. Cho tôi ngồi quầy.',
            points: 10,
            feedbackVi: '一人です + お願いします, gọn gàng lịch sự.',
            keywords: ['一人です', 'カウンター'],
          ),
          ReplyChoice(
            ja: '一人。',
            reading: 'hitori.',
            vi: 'Một người.',
            points: 5,
            feedbackVi: 'Đúng ý nhưng thêm です sẽ lịch sự hơn.',
            keywords: ['一人'],
          ),
          ReplyChoice(
            ja: '早く座りたい。',
            reading: 'hayaku suwaritai.',
            vi: 'Tôi muốn ngồi nhanh lên.',
            points: 0,
            feedbackVi: 'Chưa trả lời câu hỏi số người, lại nghe hối thúc.',
            keywords: ['早く座り'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: 'ご注文はお決まりですか？おすすめは黒豚ラーメンです。',
        npcReading:
            'gochuumon wa okimari desu ka? osusume wa kurobuta raamen desu.',
        npcVi: 'Bạn đã quyết định món chưa? Món gợi ý là ramen thịt heo đen.',
        choices: [
          ReplyChoice(
            ja: 'じゃあ、黒豚ラーメンを一つください。',
            reading: 'jaa, kurobuta raamen o hitotsu kudasai.',
            vi: 'Vậy cho tôi một bát ramen thịt heo đen.',
            points: 10,
            feedbackVi: '〜を一つください là mẫu gọi món chuẩn.',
            keywords: ['黒豚ラーメン', '一つください'],
          ),
          ReplyChoice(
            ja: 'ラーメンちょうだい。',
            reading: 'raamen choudai.',
            vi: 'Cho bát ramen.',
            points: 5,
            feedbackVi: 'Hiểu được, nhưng ください lịch sự hơn ちょうだい.',
            keywords: ['ラーメンちょうだい'],
          ),
          ReplyChoice(
            ja: '何でもいい。',
            reading: 'nan demo ii.',
            vi: 'Gì cũng được.',
            points: 0,
            feedbackVi: '何でもいい nghe thờ ơ, chủ quán khó chọn giúp bạn.',
            keywords: ['何でもいい'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: 'お待たせしました。麺の硬さはいかがですか？',
        npcReading: 'omatase shimashita. men no katasa wa ikaga desu ka?',
        npcVi: 'Xin lỗi đã để bạn chờ. Độ cứng của mì thế nào ạ?',
        choices: [
          ReplyChoice(
            ja: 'ちょうどいいです。とても美味しいです！',
            reading: 'choudo ii desu. totemo oishii desu!',
            vi: 'Vừa ngon ạ. Rất ngon!',
            points: 10,
            feedbackVi: 'Khen 美味しいです làm chủ quán rất vui.',
            keywords: ['ちょうどいい', '美味しい'],
          ),
          ReplyChoice(
            ja: 'まあまあ。',
            reading: 'maa maa.',
            vi: 'Tạm tạm.',
            points: 5,
            feedbackVi:
                'まあまあ nghe không hào hứng. Khen một câu sẽ thân thiện hơn.',
            keywords: ['まあまあ'],
          ),
          ReplyChoice(
            ja: 'まずい。',
            reading: 'mazui.',
            vi: 'Dở quá.',
            points: 0,
            feedbackVi: 'まずい nói thẳng mặt là rất mất lịch sự.',
            keywords: ['まずい'],
          ),
        ],
      ),
    ],
  ),
  RoleplayCharacter(
    id: 'station-staff',
    locationId: 'station',
    name: 'Sato',
    roleVi: 'Nhân viên ga',
    face: '👩‍✈️',
    questVi: 'Hỏi tàu đi Sakurajima và mua vé',
    level: 'N4',
    doneVi: 'Bạn đã mua vé và biết đường ra phà Sakurajima!',
    steps: [
      DialogueStep(
        npcJa: 'こんにちは。どちらまで行かれますか？',
        npcReading: 'konnichiwa. dochira made ikaremasu ka?',
        npcVi: 'Xin chào. Bạn đi đến đâu ạ?',
        choices: [
          ReplyChoice(
            ja: '桜島へ行きたいんですが、フェリー乗り場はどこですか？',
            reading:
                'sakurajima e ikitai n desu ga, ferii noriba wa doko desu ka?',
            vi: 'Tôi muốn đi Sakurajima, bến phà ở đâu ạ?',
            points: 10,
            feedbackVi: '〜たいんですが là cách mở lời nhờ giúp đỡ rất tự nhiên.',
            keywords: ['桜島', 'フェリー乗り場'],
          ),
          ReplyChoice(
            ja: '桜島、どこ？',
            reading: 'sakurajima, doko?',
            vi: 'Sakurajima đâu?',
            points: 5,
            feedbackVi: 'Ngắn gọn nhưng nên thêm すみません và ですか.',
            keywords: ['桜島どこ'],
          ),
          ReplyChoice(
            ja: '案内して。',
            reading: 'annai shite.',
            vi: 'Dẫn đường đi.',
            points: 0,
            feedbackVi: '案内して nói trống nghe như mệnh lệnh.',
            keywords: ['案内して'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: 'フェリー乗り場は市電で水族館口まで行ってください。',
        npcReading:
            'ferii noriba wa shiden de suizokukanguchi made itte kudasai.',
        npcVi: 'Bến phà thì đi tàu điện thành phố đến ga Suizokukanguchi ạ.',
        choices: [
          ReplyChoice(
            ja: 'ありがとうございます。市電の乗り場はどちらですか？',
            reading: 'arigatou gozaimasu. shiden no noriba wa dochira desu ka?',
            vi: 'Cảm ơn bạn. Điểm lên tàu điện ở phía nào ạ?',
            points: 10,
            feedbackVi: 'Cảm ơn rồi hỏi tiếp, hội thoại rất mượt.',
            keywords: ['ありがとう', '市電の乗り場'],
          ),
          ReplyChoice(
            ja: 'わかった。',
            reading: 'wakatta.',
            vi: 'Hiểu rồi.',
            points: 5,
            feedbackVi: 'わかった là thể thường. Với nhân viên nên nói わかりました.',
            keywords: ['わかった'],
          ),
          ReplyChoice(
            ja: '遠い！タクシーを呼んで。',
            reading: 'tooi! takushii o yonde.',
            vi: 'Xa quá! Gọi taxi đi.',
            points: 0,
            feedbackVi: 'Hơi gắt. Nhờ gọi taxi nên nói 呼んでいただけますか.',
            keywords: ['タクシーを呼んで'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: '市電は一回170円です。ICカードはお持ちですか？',
        npcReading:
            'shiden wa ikkai hyaku nanajuu en desu. IC kaado wa omochi desu ka?',
        npcVi: 'Tàu điện 170 yên một lượt ạ. Bạn có thẻ IC không?',
        choices: [
          ReplyChoice(
            ja: '持っていません。現金で払えますか？',
            reading: 'motte imasen. genkin de haraemasu ka?',
            vi: 'Tôi không có. Trả tiền mặt được không ạ?',
            points: 10,
            feedbackVi: '持っていません + 〜えますか, hỏi khả năng rất chuẩn.',
            keywords: ['持っていません', '現金'],
          ),
          ReplyChoice(
            ja: 'ない。',
            reading: 'nai.',
            vi: 'Không có.',
            points: 5,
            feedbackVi: 'ない quá cụt. ありません lịch sự hơn.',
            keywords: ['ない'],
          ),
          ReplyChoice(
            ja: 'カードを作って。',
            reading: 'kaado o tsukutte.',
            vi: 'Làm thẻ cho tôi.',
            points: 0,
            feedbackVi: 'Nhờ làm thẻ nên nói 作りたいんですが.',
            keywords: ['作って'],
          ),
        ],
      ),
    ],
  ),
  RoleplayCharacter(
    id: 'shiyakusho-staff',
    locationId: 'shiyakusho',
    name: 'Nakamura',
    roleVi: 'Nhân viên shiyakusho',
    face: '👩‍💼',
    questVi: 'Đăng ký địa chỉ khi mới chuyển đến',
    level: 'N4',
    doneVi: 'Thủ tục đăng ký địa chỉ đã hoàn tất!',
    steps: [
      DialogueStep(
        npcJa: '本日はどのようなご用件でしょうか？',
        npcReading: 'honjitsu wa dono you na goyouken deshou ka?',
        npcVi: 'Hôm nay bạn đến có việc gì ạ?',
        choices: [
          ReplyChoice(
            ja: '鹿児島に引っ越してきたので、住所の登録をお願いしたいです。',
            reading:
                'kagoshima ni hikkoshite kita node, juusho no touroku o onegai shitai desu.',
            vi: 'Tôi vừa chuyển đến Kagoshima nên muốn đăng ký địa chỉ ạ.',
            points: 10,
            feedbackVi: 'Nêu lý do + お願いしたいです, rất lịch sự và rõ ràng.',
            keywords: ['引っ越して', '住所の登録'],
          ),
          ReplyChoice(
            ja: '住所、登録したい。',
            reading: 'juusho, touroku shitai.',
            vi: 'Muốn đăng ký địa chỉ.',
            points: 5,
            feedbackVi: 'Đúng ý, thêm です và お願いします sẽ tốt hơn.',
            keywords: ['登録したい'],
          ),
          ReplyChoice(
            ja: '早く手続きして。',
            reading: 'hayaku tetsuzuki shite.',
            vi: 'Làm thủ tục nhanh lên.',
            points: 0,
            feedbackVi: 'Ở cơ quan hành chính càng cần nói lịch sự bạn nhé.',
            keywords: ['早く手続き'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: '在留カードをお持ちですか？',
        npcReading: 'zairyuu kaado o omochi desu ka?',
        npcVi: 'Bạn có mang thẻ cư trú không ạ?',
        choices: [
          ReplyChoice(
            ja: 'はい、こちらです。',
            reading: 'hai, kochira desu.',
            vi: 'Vâng, đây ạ.',
            points: 10,
            feedbackVi: 'こちらです khi đưa giấy tờ là cách nói chuẩn.',
            keywords: ['こちらです'],
          ),
          ReplyChoice(
            ja: 'うん、あるよ。',
            reading: 'un, aru yo.',
            vi: 'Ừ, có đây.',
            points: 5,
            feedbackVi: 'あるよ là nói với bạn bè. Ở shiyakusho dùng あります.',
            keywords: ['あるよ'],
          ),
          ReplyChoice(
            ja: '家に忘れた。どうにかして。',
            reading: 'ie ni wasureta. dou ni ka shite.',
            vi: 'Quên ở nhà rồi. Làm sao đó đi.',
            points: 0,
            feedbackVi: 'どうにかして nghe đẩy việc cho nhân viên, không nên nói.',
            keywords: ['どうにかして'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: '登録が完了しました。国民健康保険の手続きも必要です。',
        npcReading:
            'touroku ga kanryou shimashita. kokumin kenkou hoken no tetsuzuki mo hitsuyou desu.',
        npcVi:
            'Đăng ký đã hoàn tất. Bạn cũng cần làm thủ tục bảo hiểm y tế quốc dân ạ.',
        choices: [
          ReplyChoice(
            ja: 'ありがとうございます。保険の窓口はどちらですか？',
            reading:
                'arigatou gozaimasu. hoken no madoguchi wa dochira desu ka?',
            vi: 'Cảm ơn bạn. Quầy bảo hiểm ở phía nào ạ?',
            points: 10,
            feedbackVi: 'Hỏi 窓口 (quầy) rất đúng ngữ cảnh cơ quan.',
            keywords: ['ありがとう', '窓口'],
          ),
          ReplyChoice(
            ja: 'オーケー。',
            reading: 'ookee.',
            vi: 'Ok.',
            points: 5,
            feedbackVi: 'オーケー hơi suồng sã ở cơ quan hành chính.',
            keywords: ['オーケー'],
          ),
          ReplyChoice(
            ja: 'もう帰る。',
            reading: 'mou kaeru.',
            vi: 'Tôi về đây.',
            points: 0,
            feedbackVi: 'Chưa làm bảo hiểm mà về thì sau này phiền lắm.',
            keywords: ['もう帰る'],
          ),
        ],
      ),
    ],
  ),
  RoleplayCharacter(
    id: 'elderly-local',
    locationId: 'tenmonkan',
    name: 'Bà Haru',
    roleVi: 'Bà cụ người Kagoshima',
    face: '👵',
    questVi: 'Trò chuyện và hỏi đường ở Tenmonkan',
    level: 'N5–N4',
    doneVi: 'Bà Haru khen tiếng Nhật của bạn giỏi!',
    steps: [
      DialogueStep(
        npcJa: 'あら、こんにちは。日本語が上手ですね。どこから来たの？',
        npcReading:
            'ara, konnichiwa. nihongo ga jouzu desu ne. doko kara kita no?',
        npcVi: 'Ồ, chào cháu. Tiếng Nhật giỏi nhỉ. Cháu từ đâu đến vậy?',
        choices: [
          ReplyChoice(
            ja: 'ありがとうございます。ベトナムから来ました。',
            reading: 'arigatou gozaimasu. betonamu kara kimashita.',
            vi: 'Cảm ơn bà ạ. Cháu đến từ Việt Nam.',
            points: 10,
            feedbackVi:
                'Cảm ơn lời khen rồi giới thiệu quê hương, rất thân thiện.',
            keywords: ['ベトナムから来ました', 'ありがとう'],
          ),
          ReplyChoice(
            ja: 'ベトナム。',
            reading: 'betonamu.',
            vi: 'Việt Nam.',
            points: 5,
            feedbackVi: 'Thêm から来ました sẽ thành câu đầy đủ.',
            keywords: ['ベトナム'],
          ),
          ReplyChoice(
            ja: '秘密です。',
            reading: 'himitsu desu.',
            vi: 'Bí mật ạ.',
            points: 0,
            feedbackVi:
                'Bà cụ hỏi thăm thân thiện mà trả lời bí mật thì hơi lạnh lùng.',
            keywords: ['秘密'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: 'ベトナム！鹿児島はどう？桜島は見た？',
        npcReading: 'betonamu! kagoshima wa dou? sakurajima wa mita?',
        npcVi: 'Việt Nam à! Kagoshima thế nào? Cháu xem Sakurajima chưa?',
        choices: [
          ReplyChoice(
            ja: 'とても綺麗で、人が優しいです。桜島も見ました。',
            reading:
                'totemo kirei de, hito ga yasashii desu. sakurajima mo mimashita.',
            vi: 'Rất đẹp và mọi người hiền ạ. Cháu đã xem Sakurajima rồi.',
            points: 10,
            feedbackVi: 'Khen thành phố của bà, bà sẽ rất vui.',
            keywords: ['綺麗', '優しい', '見ました'],
          ),
          ReplyChoice(
            ja: 'まあまあです。',
            reading: 'maa maa desu.',
            vi: 'Cũng tạm ạ.',
            points: 5,
            feedbackVi: 'まあまあ làm câu chuyện cụt hứng.',
            keywords: ['まあまあ'],
          ),
          ReplyChoice(
            ja: '暑すぎます。',
            reading: 'atsusugimasu.',
            vi: 'Nóng quá ạ.',
            points: 0,
            feedbackVi: 'Chỉ chê thời tiết thì bà cụ buồn đấy.',
            keywords: ['暑すぎ'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: '天文館でお土産を買うなら、かるかんがおすすめよ。',
        npcReading: 'tenmonkan de omiyage o kau nara, karukan ga osusume yo.',
        npcVi: 'Mua quà ở Tenmonkan thì bánh karukan là gợi ý đấy cháu.',
        choices: [
          ReplyChoice(
            ja: '教えてくれてありがとうございます。買ってみます！',
            reading: 'oshiete kurete arigatou gozaimasu. katte mimasu!',
            vi: 'Cảm ơn bà đã chỉ cho cháu. Cháu sẽ mua thử ạ!',
            points: 10,
            feedbackVi: '教えてくれてありがとう là câu cảm ơn rất ấm áp.',
            keywords: ['教えてくれて', '買ってみます'],
          ),
          ReplyChoice(
            ja: 'へえ。',
            reading: 'hee.',
            vi: 'Ồ vậy à.',
            points: 5,
            feedbackVi: 'へえ chỉ là phản ứng, chưa cảm ơn bà.',
            keywords: ['へえ'],
          ),
          ReplyChoice(
            ja: 'いりません。',
            reading: 'irimasen.',
            vi: 'Cháu không cần.',
            points: 0,
            feedbackVi: 'Từ chối thẳng gợi ý của bà cụ hơi phũ.',
            keywords: ['いりません'],
          ),
        ],
      ),
    ],
  ),
  RoleplayCharacter(
    id: 'postoffice-staff',
    locationId: 'postoffice',
    name: 'Sakura',
    roleVi: 'Nhân viên bưu điện',
    face: '📮',
    questVi: 'Gửi một gói hàng về Việt Nam',
    level: 'N5',
    steps: [
      DialogueStep(
        npcJa: 'いらっしゃいませ。今日はどのようなご用件ですか？',
        npcReading: 'irasshaimase. kyou wa dono you na goyouken desu ka?',
        npcVi: 'Kính chào quý khách. Hôm nay anh/chị cần việc gì ạ?',
        choices: [
          ReplyChoice(
            ja: 'すみません、この荷物をベトナムへ送りたいです。',
            reading: 'sumimasen, kono nimotsu o betonamu e okuritai desu.',
            vi: 'Xin lỗi, tôi muốn gửi gói hàng này về Việt Nam.',
            points: 10,
            feedbackVi: 'すみません + 〜へ送りたいです, nói rõ nhu cầu rất lịch sự.',
            keywords: ['荷物をベトナムへ送りたい'],
          ),
          ReplyChoice(
            ja: 'これ、ベトナムに送りたい。',
            reading: 'kore, betonamu ni okuritai.',
            vi: 'Cái này, muốn gửi về Việt Nam.',
            points: 5,
            feedbackVi: 'Hiểu được nhưng thêm すみません và です sẽ lịch sự hơn.',
            keywords: ['ベトナムに送りたい'],
          ),
          ReplyChoice(
            ja: '早く送って。',
            reading: 'hayaku okutte.',
            vi: 'Gửi nhanh lên.',
            points: 0,
            feedbackVi: 'Ra lệnh 早く送って rất thô với nhân viên. Hãy dùng 送りたいです。',
            keywords: ['早く送って'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: '航空便と船便があります。どちらにしますか？',
        npcReading: 'koukuubin to funabin ga arimasu. dochira ni shimasu ka?',
        npcVi: 'Có đường hàng không và đường biển. Anh/chị chọn loại nào ạ?',
        choices: [
          ReplyChoice(
            ja: '航空便でお願いします。いくらですか？',
            reading: 'koukuubin de onegai shimasu. ikura desu ka?',
            vi: 'Cho tôi đường hàng không ạ. Bao nhiêu tiền ạ?',
            points: 10,
            feedbackVi: '〜でお願いします + いくらですか, chọn dịch vụ và hỏi giá chuẩn.',
            keywords: ['航空便でお願いします'],
          ),
          ReplyChoice(
            ja: '航空便。いくら？',
            reading: 'koukuubin. ikura?',
            vi: 'Hàng không. Bao nhiêu?',
            points: 5,
            feedbackVi: 'Ngắn gọn kiểu bạn bè; thêm でお願いします sẽ lịch sự hơn.',
            keywords: ['航空便'],
          ),
          ReplyChoice(
            ja: '安いの。',
            reading: 'yasui no.',
            vi: 'Loại rẻ.',
            points: 0,
            feedbackVi: 'Nói cụt 安いの dễ gây hiểu nhầm. Hãy nói rõ 船便でお願いします。',
            keywords: ['安いの'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: 'こちらの伝票に住所と名前を書いてください。',
        npcReading: 'kochira no denpyou ni juusho to namae o kaite kudasai.',
        npcVi: 'Anh/chị viết địa chỉ và tên vào phiếu này giúp em ạ.',
        choices: [
          ReplyChoice(
            ja: '分かりました。書き方が分からないところを教えてください。',
            reading:
                'wakarimashita. kakikata ga wakaranai tokoro o oshiete kudasai.',
            vi: 'Tôi hiểu rồi. Chỗ nào tôi không biết cách viết, chỉ giúp tôi ạ.',
            points: 10,
            feedbackVi: '分かりました + 教えてください, nhờ hướng dẫn rất lịch sự.',
            keywords: ['書き方を教えてください', '教えてください'],
          ),
          ReplyChoice(
            ja: '分かった。ここ、どう書く？',
            reading: 'wakatta. koko, dou kaku?',
            vi: 'Hiểu rồi. Chỗ này viết sao?',
            points: 5,
            feedbackVi: 'Thêm ください và ですか sẽ lịch sự hơn.',
            keywords: ['どう書く'],
          ),
          ReplyChoice(
            ja: '書けない。',
            reading: 'kakenai.',
            vi: 'Không viết được.',
            points: 0,
            feedbackVi: 'Nói cụt 書けない nghe như từ chối. Hãy nhờ 教えてください。',
            keywords: ['書けない'],
          ),
        ],
      ),
    ],
    doneVi:
        'Bạn đã gửi được gói hàng về Việt Nam và học từ vựng bưu điện: 荷物・航空便・伝票・住所。',
  ),
  RoleplayCharacter(
    id: 'supermarket-staff',
    locationId: 'supermarket',
    name: 'Mio',
    roleVi: 'Nhân viên siêu thị',
    face: '🛒',
    questVi: 'Mua rau, thịt và hỏi hạn sử dụng',
    level: 'N5',
    steps: [
      DialogueStep(
        npcJa: 'いらっしゃいませ。何かお探しですか？',
        npcReading: 'irasshaimase. nanika osagashi desu ka?',
        npcVi: 'Kính chào quý khách. Anh/chị đang tìm gì ạ?',
        choices: [
          ReplyChoice(
            ja: 'すみません、野菜売り場はどこですか？',
            reading: 'sumimasen, yasai uriba wa doko desu ka?',
            vi: 'Xin lỗi, quầy rau ở đâu ạ?',
            points: 10,
            feedbackVi: 'すみません + 〜売り場はどこですか, hỏi quầy hàng chuẩn.',
            keywords: ['野菜売り場はどこですか'],
          ),
          ReplyChoice(
            ja: '野菜はどこ？',
            reading: 'yasai wa doko?',
            vi: 'Rau ở đâu?',
            points: 5,
            feedbackVi: 'Thêm すみません và ですか sẽ lịch sự hơn.',
            keywords: ['野菜はどこ'],
          ),
          ReplyChoice(
            ja: '野菜、早く。',
            reading: 'yasai, hayaku.',
            vi: 'Rau, nhanh lên.',
            points: 0,
            feedbackVi: 'Nói cụt và thúc giục nghe thô. Hãy hỏi どこですか。',
            keywords: ['野菜早く'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: 'こちらが今日のおすすめの鶏肉です。',
        npcReading: 'kochira ga kyou no osusume no toriniku desu.',
        npcVi: 'Đây là thịt gà được giới thiệu hôm nay ạ.',
        choices: [
          ReplyChoice(
            ja: '賞味期限はいつまでですか？',
            reading: 'shoumi kigen wa itsu made desu ka?',
            vi: 'Hạn sử dụng ngon nhất tới khi nào ạ?',
            points: 10,
            feedbackVi: '賞味期限はいつまでですか, câu hỏi hạn dùng rất thực tế.',
            keywords: ['賞味期限はいつまでですか'],
          ),
          ReplyChoice(
            ja: 'いつまで食べられる？',
            reading: 'itsu made taberareru?',
            vi: 'Ăn được tới khi nào?',
            points: 5,
            feedbackVi: 'Hiểu được; dùng 賞味期限 sẽ rõ và lịch sự hơn.',
            keywords: ['いつまで食べられる'],
          ),
          ReplyChoice(
            ja: '古い？',
            reading: 'furui?',
            vi: 'Cũ à?',
            points: 0,
            feedbackVi:
                'Hỏi 古い？ thẳng thừng dễ làm nhân viên khó xử. Hãy hỏi hạn sử dụng.',
            keywords: ['古い'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: 'レジ袋はご利用ですか？',
        npcReading: 'reji bukuro wa goriyou desu ka?',
        npcVi: 'Anh/chị có dùng túi nilon không ạ?',
        choices: [
          ReplyChoice(
            ja: '袋は要りません。エコバッグを持っています。',
            reading: 'fukuro wa irimasen. eko baggu o motte imasu.',
            vi: 'Tôi không cần túi ạ. Tôi có túi eco.',
            points: 10,
            feedbackVi: '要りません + lý do, từ chối túi lịch sự và rõ ràng.',
            keywords: ['袋は要りません'],
          ),
          ReplyChoice(
            ja: '要らない。',
            reading: 'iranai.',
            vi: 'Không cần.',
            points: 5,
            feedbackVi: 'Thêm です: 要りません sẽ lịch sự hơn.',
            keywords: ['要らない'],
          ),
          ReplyChoice(
            ja: '袋、ちょうだい。',
            reading: 'fukuro, choudai.',
            vi: 'Cho túi đi.',
            points: 0,
            feedbackVi:
                'ちょうだい là cách nói thân mật với người thân, không hợp ở quầy thu ngân.',
            keywords: ['袋ちょうだい'],
          ),
        ],
      ),
    ],
    doneVi:
        'Bạn đã mua sắm ở siêu thị và học từ vựng thực phẩm: 野菜・鶏肉・賞味期限・レジ袋。',
  ),
  RoleplayCharacter(
    id: 'vending-local',
    locationId: 'vending',
    name: 'Ken',
    roleVi: 'Người dân khu phố',
    face: '🥤',
    questVi: 'Mua nước ở máy bán tự động, trò chuyện khu dân cư',
    level: 'N5',
    steps: [
      DialogueStep(
        npcJa: 'こんにちは。この自動販売機、冷たいお茶が美味しいですよ。',
        npcReading:
            'konnichiwa. kono jidouhanbaiki, tsumetai ocha ga oishii desu yo.',
        npcVi: 'Chào bạn. Máy bán nước này, trà lạnh ngon lắm đấy.',
        choices: [
          ReplyChoice(
            ja: 'こんにちは。おすすめを教えてください。',
            reading: 'konnichiwa. osusume o oshiete kudasai.',
            vi: 'Chào anh. Chỉ giúp tôi loại được giới thiệu ạ.',
            points: 10,
            feedbackVi:
                'Chào lại + 教えてください, bắt chuyện khu dân cư rất tự nhiên.',
            keywords: ['おすすめを教えてください'],
          ),
          ReplyChoice(
            ja: '何が美味しい？',
            reading: 'nani ga oishii?',
            vi: 'Cái nào ngon?',
            points: 5,
            feedbackVi: 'Thêm ですか: 何が美味しいですか sẽ lịch sự hơn.',
            keywords: ['何が美味しい'],
          ),
          ReplyChoice(
            ja: '知らない。',
            reading: 'shiranai.',
            vi: 'Không biết.',
            points: 0,
            feedbackVi: 'Trả lời cụt 知らない làm cuộc trò chuyện tắt ngay.',
            keywords: ['知らない'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: 'お茶は百五十円です。小銭はありますか？',
        npcReading: 'ocha wa hyaku gojuu en desu. kozeni wa arimasu ka?',
        npcVi: 'Trà 150 yên. Bạn có tiền xu không?',
        choices: [
          ReplyChoice(
            ja: 'あります。百円玉と五十円玉を入れます。',
            reading: 'arimasu. hyakuendama to gojuuendama o iremasu.',
            vi: 'Có ạ. Tôi cho đồng 100 yên và 50 yên vào.',
            points: 10,
            feedbackVi:
                'Nói rõ tiền xu 百円玉・五十円玉, từ vựng đời sống rất hữu ích.',
            keywords: ['百円玉と五十円玉'],
          ),
          ReplyChoice(
            ja: 'あるよ。',
            reading: 'aru yo.',
            vi: 'Có chứ.',
            points: 5,
            feedbackVi: 'Thêm あります sẽ lịch sự với người mới quen.',
            keywords: ['あるよ'],
          ),
          ReplyChoice(
            ja: 'お金ない。',
            reading: 'okane nai.',
            vi: 'Không có tiền.',
            points: 0,
            feedbackVi:
                'Nói cụt dễ gây hiểu nhầm; nếu thiếu xu hãy nói 小銭がありません。',
            keywords: ['お金ない'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: 'この辺に住んでいるんですか？',
        npcReading: 'kono hen ni sunde iru n desu ka?',
        npcVi: 'Bạn sống quanh khu này à?',
        choices: [
          ReplyChoice(
            ja: 'はい、近くのマンションに住んでいます。よろしくお願いします。',
            reading:
                'hai, chikaku no manshon ni sunde imasu. yoroshiku onegai shimasu.',
            vi: 'Vâng, tôi sống ở chung cư gần đây. Mong được anh giúp đỡ ạ.',
            points: 10,
            feedbackVi: '住んでいます + よろしくお願いします, chào hàng xóm chuẩn mực.',
            keywords: ['マンションに住んでいます'],
          ),
          ReplyChoice(
            ja: 'うん、近く。',
            reading: 'un, chikaku.',
            vi: 'Ừ, gần đây.',
            points: 5,
            feedbackVi: 'Thêm はい và です sẽ lịch sự hơn với hàng xóm.',
            keywords: ['近く'],
          ),
          ReplyChoice(
            ja: '秘密。',
            reading: 'himitsu.',
            vi: 'Bí mật.',
            points: 0,
            feedbackVi:
                'Trả lời 秘密 nghe lạnh lùng; chỉ cần nói 近くに住んでいます là đủ.',
            keywords: ['秘密'],
          ),
        ],
      ),
    ],
    doneVi:
        'Bạn đã mua nước, chào hàng xóm và học từ vựng: 自動販売機・小銭・百円玉・住んでいます。',
  ),
];

/// Dazaifu chapter: Nam's school (Nihon Keizai University area), sakura
/// tree road from his own photos. Locations along the tree-lined road.
const List<RoleplayLocation> dazaifuLocations = [
  RoleplayLocation(
    id: 'dz-gate',
    nameJa: '大学の門',
    nameVi: 'Cổng trường',
    sign: '日本経済大学',
    x: 0.08,
    y: 0.30,
    colorValue: 0xFF7A9E7E,
  ),
  RoleplayLocation(
    id: 'dz-stairs',
    nameJa: '桜の階段',
    nameVi: 'Cầu thang hoa anh đào',
    sign: '桜',
    x: 0.32,
    y: 0.18,
    colorValue: 0xFFE8A0B4,
  ),
  RoleplayLocation(
    id: 'dz-classroom',
    nameJa: '教室',
    nameVi: 'Phòng học',
    sign: '教室',
    x: 0.55,
    y: 0.34,
    colorValue: 0xFF5B8DB8,
  ),
  RoleplayLocation(
    id: 'dz-office',
    nameJa: '学生課',
    nameVi: 'Văn phòng sinh viên',
    sign: '学生課',
    x: 0.76,
    y: 0.16,
    colorValue: 0xFF8E7CC3,
  ),
  RoleplayLocation(
    id: 'dz-library',
    nameJa: '図書館・食堂',
    nameVi: 'Thư viện / căng tin',
    sign: '図書館',
    x: 0.82,
    y: 0.36,
    colorValue: 0xFFC98A5B,
  ),
  RoleplayLocation(
    id: 'dz-tenmangu',
    nameJa: '太宰府天満宮',
    nameVi: 'Đền Dazaifu Tenmangu',
    sign: '天満宮',
    x: 0.95,
    y: 0.22,
    colorValue: 0xFFB03A2E,
  ),
];

const List<RoleplayCharacter> dazaifuCharacters = [
  RoleplayCharacter(
    id: 'dz-sempai',
    locationId: 'dz-gate',
    name: 'Chị Linh',
    roleVi: 'Sempai người Việt',
    face: '🧑‍🎓',
    questVi: 'Gặp sempai ở cổng trường, hỏi về Dazaifu Tenmangu',
    level: 'N5',
    doneVi: 'Chị Linh hẹn cuối tuần dẫn bạn đi Dazaifu Tenmangu!',
    steps: [
      DialogueStep(
        npcJa: 'こんにちは！新入生ですか？ベトナムから来ましたか？',
        npcReading:
            'konnichiwa! shinnyuusei desu ka? betonamu kara kimashita ka?',
        npcVi: 'Chào em! Em là sinh viên mới à? Em đến từ Việt Nam phải không?',
        choices: [
          ReplyChoice(
            ja: 'はい、ベトナムから来ました。よろしくお願いします。',
            reading: 'hai, betonamu kara kimashita. yoroshiku onegai shimasu.',
            vi: 'Vâng, em đến từ Việt Nam ạ. Mong chị giúp đỡ.',
            points: 10,
            feedbackVi: 'Giới thiệu + よろしくお願いします là mở đầu chuẩn với sempai.',
            keywords: ['ベトナムから来ました', 'よろしくお願いします'],
          ),
          ReplyChoice(
            ja: 'うん、ベトナム。',
            reading: 'un, betonamu.',
            vi: 'Ừ, Việt Nam.',
            points: 5,
            feedbackVi: 'Với sempai nên nói はい thay vì うん nhé.',
            keywords: ['ベトナム'],
          ),
          ReplyChoice(
            ja: '誰ですか？',
            reading: 'dare desu ka?',
            vi: 'Chị là ai?',
            points: 0,
            feedbackVi: '誰ですか hỏi thẳng hơi bất lịch sự. Hãy chào trước đã.',
            keywords: ['誰ですか'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: '太宰府天満宮はもう行きましたか？学校から歩いて行けますよ。',
        npcReading:
            'dazaifu tenmanguu wa mou ikimashita ka? gakkou kara aruite ikemasu yo.',
        npcVi: 'Em đi Dazaifu Tenmangu chưa? Từ trường đi bộ tới được đấy.',
        choices: [
          ReplyChoice(
            ja: 'まだです。週末に行きたいです。',
            reading: 'mada desu. shuumatsu ni ikitai desu.',
            vi: 'Em chưa ạ. Cuối tuần em muốn đi.',
            points: 10,
            feedbackVi: 'まだです + 〜たいです, trả lời rất tự nhiên.',
            keywords: ['まだです', '行きたいです'],
          ),
          ReplyChoice(
            ja: 'まだ。',
            reading: 'mada.',
            vi: 'Chưa.',
            points: 5,
            feedbackVi: 'Thêm です sẽ lịch sự hơn với sempai.',
            keywords: ['まだ'],
          ),
          ReplyChoice(
            ja: '興味ないです。',
            reading: 'kyoumi nai desu.',
            vi: 'Em không hứng thú.',
            points: 0,
            feedbackVi:
                '興味ない nghe cụt hứng, sempai đang nhiệt tình chỉ đường mà.',
            keywords: ['興味ない'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: 'じゃあ、土曜日に一緒に行きましょう。梅ヶ枝餅も食べましょう！',
        npcReading:
            'jaa, doyoubi ni issho ni ikimashou. umegae mochi mo tabemashou!',
        npcVi: 'Vậy thứ Bảy mình đi cùng nhé. Ăn bánh umegae mochi nữa!',
        choices: [
          ReplyChoice(
            ja: 'ありがとうございます！楽しみにしています。',
            reading: 'arigatou gozaimasu! tanoshimi ni shite imasu.',
            vi: 'Em cảm ơn chị! Em mong chờ lắm ạ.',
            points: 10,
            feedbackVi: '楽しみにしています thể hiện sự hào hứng rất khéo.',
            keywords: ['ありがとう', '楽しみにしています'],
          ),
          ReplyChoice(
            ja: 'オーケー。',
            reading: 'ookee.',
            vi: 'Ok chị.',
            points: 5,
            feedbackVi: 'オーケー hơi suồng sã, thêm cảm ơn sẽ ấm áp hơn.',
            keywords: ['オーケー'],
          ),
          ReplyChoice(
            ja: '忙しいです。',
            reading: 'isogashii desu.',
            vi: 'Em bận ạ.',
            points: 0,
            feedbackVi:
                'Từ chối cụt lủn làm sempai khó xử. Hãy hẹn dịp khác nhé.',
            keywords: ['忙しい'],
          ),
        ],
      ),
    ],
  ),
  RoleplayCharacter(
    id: 'dz-classmate',
    locationId: 'dz-stairs',
    name: 'Aoi',
    roleVi: 'Bạn học người Nhật',
    face: '🌸',
    questVi: 'Làm quen bạn học dưới hàng cây anh đào',
    level: 'N5–N4',
    doneVi: 'Bạn đã có người bạn Nhật đầu tiên ở trường!',
    steps: [
      DialogueStep(
        npcJa: '桜が綺麗ですね。同じクラスですか？',
        npcReading: 'sakura ga kirei desu ne. onaji kurasu desu ka?',
        npcVi: 'Hoa anh đào đẹp nhỉ. Mình cùng lớp phải không?',
        choices: [
          ReplyChoice(
            ja: 'はい、同じクラスです。よろしくお願いします。',
            reading: 'hai, onaji kurasu desu. yoroshiku onegai shimasu.',
            vi: 'Đúng rồi, mình cùng lớp. Mong bạn giúp đỡ nhé.',
            points: 10,
            feedbackVi: 'Trả lời + よろしくお願いします, làm quen rất chuẩn.',
            keywords: ['同じクラス', 'よろしくお願いします'],
          ),
          ReplyChoice(
            ja: 'うん、そう。',
            reading: 'un, sou.',
            vi: 'Ừ, đúng.',
            points: 5,
            feedbackVi: 'Với bạn mới quen, はい lịch sự và thân thiện hơn うん.',
            keywords: ['うん'],
          ),
          ReplyChoice(
            ja: '知りません。',
            reading: 'shirimasen.',
            vi: 'Tôi không biết.',
            points: 0,
            feedbackVi:
                '知りません nghe lạnh lùng, bạn học sẽ ngại bắt chuyện tiếp.',
            keywords: ['知りません'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: '日本語の授業はどうですか？難しいですか？',
        npcReading: 'nihongo no jugyou wa dou desu ka? muzukashii desu ka?',
        npcVi: 'Giờ học tiếng Nhật thế nào? Có khó không?',
        choices: [
          ReplyChoice(
            ja: '少し難しいですが、楽しいです。',
            reading: 'sukoshi muzukashii desu ga, tanoshii desu.',
            vi: 'Hơi khó một chút nhưng vui ạ.',
            points: 10,
            feedbackVi: '〜ですが nối hai ý trái ngược rất tự nhiên.',
            keywords: ['難しいですが', '楽しいです'],
          ),
          ReplyChoice(
            ja: '難しい。',
            reading: 'muzukashii.',
            vi: 'Khó.',
            points: 5,
            feedbackVi: 'Thêm です và một ý tích cực sẽ dễ trò chuyện hơn.',
            keywords: ['難しい'],
          ),
          ReplyChoice(
            ja: 'つまらないです。',
            reading: 'tsumaranai desu.',
            vi: 'Chán lắm.',
            points: 0,
            feedbackVi: 'Chê giờ học ngay lần đầu gặp làm bạn học mất hứng.',
            keywords: ['つまらない'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: '昼ご飯、一緒に食堂へ行きませんか？',
        npcReading: 'hirugohan, issho ni shokudou e ikimasen ka?',
        npcVi: 'Bữa trưa mình cùng đi căng tin không?',
        choices: [
          ReplyChoice(
            ja: 'いいですね！ぜひ行きましょう。',
            reading: 'ii desu ne! zehi ikimashou.',
            vi: 'Hay đấy! Nhất định đi nhé.',
            points: 10,
            feedbackVi: 'ぜひ thể hiện mong muốn thật lòng, rất thân thiện.',
            keywords: ['いいですね', '行きましょう'],
          ),
          ReplyChoice(
            ja: 'いいよ。',
            reading: 'ii yo.',
            vi: 'Được thôi.',
            points: 5,
            feedbackVi: 'いいよ là thể thường, bạn mới quen nên dùng いいですよ.',
            keywords: ['いいよ'],
          ),
          ReplyChoice(
            ja: '一人で食べます。',
            reading: 'hitori de tabemasu.',
            vi: 'Tôi ăn một mình.',
            points: 0,
            feedbackVi: 'Từ chối thẳng lời mời làm bạn học buồn đấy.',
            keywords: ['一人で食べます'],
          ),
        ],
      ),
    ],
  ),
  RoleplayCharacter(
    id: 'dz-teacher',
    locationId: 'dz-classroom',
    name: 'Thầy Mori',
    roleVi: 'Giáo viên tiếng Nhật',
    face: '👨‍🏫',
    questVi: 'Hỏi phòng học và xin nghỉ học',
    level: 'N4',
    doneVi: 'Thầy Mori đã hướng dẫn và cho phép bạn nghỉ!',
    steps: [
      DialogueStep(
        npcJa: 'おはようございます。どうしましたか？',
        npcReading: 'ohayou gozaimasu. dou shimashita ka?',
        npcVi: 'Chào buổi sáng. Em có việc gì vậy?',
        choices: [
          ReplyChoice(
            ja: 'すみません、教室はどこですか？',
            reading: 'sumimasen, kyoushitsu wa doko desu ka?',
            vi: 'Em xin lỗi, phòng học ở đâu ạ?',
            points: 10,
            feedbackVi: 'すみません mở đầu khi hỏi thầy cô là chuẩn.',
            keywords: ['教室はどこ'],
          ),
          ReplyChoice(
            ja: '教室、どこ？',
            reading: 'kyoushitsu, doko?',
            vi: 'Phòng học đâu ạ?',
            points: 5,
            feedbackVi: 'Hỏi thầy cô nên thêm すみません và ですか.',
            keywords: ['教室どこ'],
          ),
          ReplyChoice(
            ja: '教えて。',
            reading: 'oshiete.',
            vi: 'Chỉ cho em đi.',
            points: 0,
            feedbackVi: '教えて nói trống với thầy cô là thiếu kính ngữ.',
            keywords: ['教えて'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: '教室は二階です。今日の授業は十時からですよ。',
        npcReading:
            'kyoushitsu wa nikai desu. kyou no jugyou wa juuji kara desu yo.',
        npcVi: 'Phòng học ở tầng hai. Giờ học hôm nay từ 10 giờ nhé.',
        choices: [
          ReplyChoice(
            ja: 'ありがとうございます。実は、明日休みたいんですが…',
            reading:
                'arigatou gozaimasu. jitsu wa, ashita yasumitai n desu ga…',
            vi: 'Em cảm ơn thầy ạ. Thật ra ngày mai em muốn xin nghỉ ạ…',
            points: 10,
            feedbackVi: '実は + 〜たいんですが là cách xin phép rất khéo.',
            keywords: ['ありがとう', '休みたい'],
          ),
          ReplyChoice(
            ja: '明日、休む。',
            reading: 'ashita, yasumu.',
            vi: 'Mai em nghỉ.',
            points: 5,
            feedbackVi: 'Thông báo trống không với thầy cô nghe thiếu lễ phép.',
            keywords: ['休む'],
          ),
          ReplyChoice(
            ja: '明日は行きません。',
            reading: 'ashita wa ikimasen.',
            vi: 'Mai em không đi.',
            points: 0,
            feedbackVi:
                'Nói như quyết định sẵn, không xin phép, thầy sẽ không vui.',
            keywords: ['行きません'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: 'どうしてですか？体調が悪いですか？',
        npcReading: 'doushite desu ka? taichou ga warui desu ka?',
        npcVi: 'Sao vậy em? Em không khỏe à?',
        choices: [
          ReplyChoice(
            ja: 'はい、熱があるので、病院へ行きたいです。',
            reading: 'hai, netsu ga aru node, byouin e ikitai desu.',
            vi: 'Vâng, em bị sốt nên muốn đi bệnh viện ạ.',
            points: 10,
            feedbackVi: 'Nêu lý do bằng ので rất rõ ràng và lịch sự.',
            keywords: ['熱がある', '病院'],
          ),
          ReplyChoice(
            ja: '病気。',
            reading: 'byouki.',
            vi: 'Em ốm.',
            points: 5,
            feedbackVi: 'Thêm です và lý do cụ thể sẽ thuyết phục hơn.',
            keywords: ['病気'],
          ),
          ReplyChoice(
            ja: '秘密です。',
            reading: 'himitsu desu.',
            vi: 'Bí mật ạ.',
            points: 0,
            feedbackVi: 'Xin nghỉ mà giấu lý do thì thầy khó cho phép lắm.',
            keywords: ['秘密'],
          ),
        ],
      ),
    ],
  ),
  RoleplayCharacter(
    id: 'dz-office-staff',
    locationId: 'dz-office',
    name: 'Cô Hanae',
    roleVi: 'Nhân viên văn phòng sinh viên',
    face: '👩‍💼',
    questVi: 'Hỏi học bổng và giấy tờ ở văn phòng sinh viên',
    level: 'N4',
    doneVi: 'Bạn đã nhận đơn học bổng và biết hạn nộp!',
    steps: [
      DialogueStep(
        npcJa: '学生課です。どのようなご用件でしょうか？',
        npcReading: 'gakuseika desu. dono you na goyouken deshou ka?',
        npcVi: 'Văn phòng sinh viên đây ạ. Bạn cần việc gì vậy?',
        choices: [
          ReplyChoice(
            ja: 'すみません、奨学金の申し込みについて聞きたいんですが。',
            reading:
                'sumimasen, shougakukin no moushikomi ni tsuite kikitai n desu ga.',
            vi: 'Em xin lỗi, em muốn hỏi về việc đăng ký học bổng ạ.',
            points: 10,
            feedbackVi: '〜について聞きたいんですが là mẫu hỏi việc chuẩn mực.',
            keywords: ['奨学金', '聞きたい'],
          ),
          ReplyChoice(
            ja: '奨学金、教えて。',
            reading: 'shougakukin, oshiete.',
            vi: 'Chỉ em học bổng với.',
            points: 5,
            feedbackVi: 'Ở văn phòng nên nói đầy đủ và lịch sự hơn.',
            keywords: ['奨学金教えて'],
          ),
          ReplyChoice(
            ja: 'お金がほしいです。',
            reading: 'okane ga hoshii desu.',
            vi: 'Em muốn có tiền.',
            points: 0,
            feedbackVi: 'Nói thẳng muốn tiền nghe không ổn, hãy nói 奨学金.',
            keywords: ['お金がほしい'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: '申し込み用紙はこちらです。締め切りは来週の金曜日です。',
        npcReading:
            'moushikomi youshi wa kochira desu. shimekiri wa raishuu no kinyoubi desu.',
        npcVi: 'Đơn đăng ký đây ạ. Hạn nộp là thứ Sáu tuần sau.',
        choices: [
          ReplyChoice(
            ja: 'ありがとうございます。必要な書類は何ですか？',
            reading: 'arigatou gozaimasu. hitsuyou na shorui wa nan desu ka?',
            vi: 'Em cảm ơn ạ. Giấy tờ cần thiết gồm những gì ạ?',
            points: 10,
            feedbackVi: 'Hỏi tiếp 必要な書類 rất đúng trọng tâm.',
            keywords: ['ありがとう', '必要な書類'],
          ),
          ReplyChoice(
            ja: 'わかった。',
            reading: 'wakatta.',
            vi: 'Em hiểu rồi.',
            points: 5,
            feedbackVi: 'Với nhân viên văn phòng nên nói わかりました.',
            keywords: ['わかった'],
          ),
          ReplyChoice(
            ja: '面倒くさいです。',
            reading: 'mendoukusai desu.',
            vi: 'Phiền phức quá ạ.',
            points: 0,
            feedbackVi: 'Than phiền trước mặt nhân viên là không nên.',
            keywords: ['面倒くさい'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: '在留カードのコピーと成績証明書が必要です。',
        npcReading:
            'zairyuu kaado no kopii to seiseki shoumeisho ga hitsuyou desu.',
        npcVi: 'Cần bản sao thẻ cư trú và bảng điểm ạ.',
        choices: [
          ReplyChoice(
            ja: 'わかりました。金曜日までに持ってきます。',
            reading: 'wakarimashita. kinyoubi made ni motte kimasu.',
            vi: 'Em hiểu rồi ạ. Em sẽ mang đến trước thứ Sáu.',
            points: 10,
            feedbackVi: '〜までに持ってきます cam kết rõ ràng, rất tốt.',
            keywords: ['わかりました', '持ってきます'],
          ),
          ReplyChoice(
            ja: 'うん。',
            reading: 'un.',
            vi: 'Vâng ạ.',
            points: 5,
            feedbackVi: 'うん quá ngắn, thêm わかりました sẽ lịch sự hơn.',
            keywords: ['うん'],
          ),
          ReplyChoice(
            ja: '忘れるかもしれません。',
            reading: 'wasureru kamo shiremasen.',
            vi: 'Có lẽ em sẽ quên mất.',
            points: 0,
            feedbackVi: 'Nói vậy nhân viên sẽ lo lắng về hồ sơ của bạn.',
            keywords: ['忘れる'],
          ),
        ],
      ),
    ],
  ),
  RoleplayCharacter(
    id: 'dz-librarian',
    locationId: 'dz-library',
    name: 'Chị Yui',
    roleVi: 'Thủ thư / nhân viên căng tin',
    face: '📚',
    questVi: 'Mượn sách ở thư viện và gọi món ở căng tin',
    level: 'N5–N4',
    doneVi: 'Bạn đã mượn được sách và ăn trưa ngon miệng!',
    steps: [
      DialogueStep(
        npcJa: '図書館へようこそ。本を探していますか？',
        npcReading: 'toshokan e youkoso. hon o sagashite imasu ka?',
        npcVi: 'Chào mừng đến thư viện. Bạn đang tìm sách à?',
        choices: [
          ReplyChoice(
            ja: 'はい、日本語の教科書を借りたいです。',
            reading: 'hai, nihongo no kyoukasho o karitai desu.',
            vi: 'Vâng, em muốn mượn sách giáo khoa tiếng Nhật ạ.',
            points: 10,
            feedbackVi: '〜を借りたいです là mẫu mượn đồ chuẩn.',
            keywords: ['教科書', '借りたい'],
          ),
          ReplyChoice(
            ja: '本、ちょうだい。',
            reading: 'hon, choudai.',
            vi: 'Cho em quyển sách.',
            points: 5,
            feedbackVi: 'ちょうだい là cách nói bạn bè/trẻ con, dùng ください nhé.',
            keywords: ['ちょうだい'],
          ),
          ReplyChoice(
            ja: '寝たいです。',
            reading: 'netai desu.',
            vi: 'Em muốn ngủ ạ.',
            points: 0,
            feedbackVi: 'Ngủ trong thư viện thì thủ thư nhắc nhở đấy.',
            keywords: ['寝たい'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: '学生証を見せてください。二週間借りられます。',
        npcReading: 'gakuseishou o misete kudasai. nishuukan kariraremasu.',
        npcVi: 'Cho tôi xem thẻ sinh viên ạ. Mượn được hai tuần.',
        choices: [
          ReplyChoice(
            ja: 'はい、こちらです。ありがとうございます。',
            reading: 'hai, kochira desu. arigatou gozaimasu.',
            vi: 'Vâng, đây ạ. Em cảm ơn.',
            points: 10,
            feedbackVi: 'こちらです khi đưa thẻ là cách nói chuẩn.',
            keywords: ['こちらです', 'ありがとう'],
          ),
          ReplyChoice(
            ja: 'はい。',
            reading: 'hai.',
            vi: 'Vâng ạ.',
            points: 5,
            feedbackVi: 'Đúng nhưng thêm cảm ơn sẽ thân thiện hơn.',
            keywords: ['はい'],
          ),
          ReplyChoice(
            ja: '持っていません。いいでしょう？',
            reading: 'motte imasen. ii deshou?',
            vi: 'Em không mang. Chắc không sao đâu nhỉ?',
            points: 0,
            feedbackVi: 'Không có thẻ sinh viên thì không mượn sách được đâu.',
            keywords: ['持っていません'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: '食堂のおすすめはカレーライスです。いかがですか？',
        npcReading: 'shokudou no osusume wa karee raisu desu. ikaga desu ka?',
        npcVi: 'Món gợi ý của căng tin là cơm cà ri. Bạn dùng thử không?',
        choices: [
          ReplyChoice(
            ja: 'じゃあ、カレーライスを一つお願いします。',
            reading: 'jaa, karee raisu o hitotsu onegai shimasu.',
            vi: 'Vậy cho em một phần cơm cà ri ạ.',
            points: 10,
            feedbackVi: '〜を一つお願いします gọi món rất lịch sự.',
            keywords: ['カレーライス', 'お願いします'],
          ),
          ReplyChoice(
            ja: 'カレーちょうだい。',
            reading: 'karee choudai.',
            vi: 'Cho em cà ri.',
            points: 5,
            feedbackVi: 'ください lịch sự hơn ちょうだい khi gọi món.',
            keywords: ['ちょうだい'],
          ),
          ReplyChoice(
            ja: 'まずそうです。',
            reading: 'mazusou desu.',
            vi: 'Trông có vẻ dở ạ.',
            points: 0,
            feedbackVi: 'Chê món ăn trước mặt nhân viên là mất lịch sự.',
            keywords: ['まずそう'],
          ),
        ],
      ),
    ],
  ),
  RoleplayCharacter(
    id: 'dz-miko',
    locationId: 'dz-tenmangu',
    name: 'Mei',
    roleVi: 'Miko đền Tenmangu',
    face: '⛩️',
    questVi: 'Vào đền Tenmangu cầu thi đỗ, mua omamori và bánh umegae mochi',
    level: 'N5–N4',
    doneVi:
        'Bạn đã cầu nguyện ở Dazaifu Tenmangu, mua omamori và umegae mochi. Chúc bạn thi đỗ!',
    steps: [
      DialogueStep(
        npcJa: 'ようこそ太宰府天満宮へ。今日はお参りですか？',
        npcReading: 'youkoso dazaifu tenmanguu e. kyou wa omairi desu ka?',
        npcVi:
            'Chào mừng bạn đến Dazaifu Tenmangu. Hôm nay bạn đến cầu nguyện phải không?',
        choices: [
          ReplyChoice(
            ja: 'はい、試験に合格できるようにお参りしたいです。',
            reading: 'hai, shiken ni goukaku dekiru you ni omairi shitai desu.',
            vi: 'Vâng, em muốn cầu nguyện để thi đỗ ạ.',
            points: 10,
            feedbackVi:
                '〜できるように + お参りしたいです, nói rõ nguyện vọng rất hay. Tenmangu là đền thờ thần học vấn!',
            keywords: ['合格できるように', 'お参りしたいです'],
          ),
          ReplyChoice(
            ja: 'うん、試験のため。',
            reading: 'un, shiken no tame.',
            vi: 'Ừ, vì kỳ thi.',
            points: 5,
            feedbackVi:
                'Hiểu được nhưng với miko nên nói はい và câu đầy đủ nhé.',
            keywords: ['試験のため'],
          ),
          ReplyChoice(
            ja: '関係ないです。',
            reading: 'kankei nai desu.',
            vi: 'Không liên quan ạ.',
            points: 0,
            feedbackVi:
                'Trả lời vậy rất bất lịch sự ở đền. Hãy nói mục đích của mình.',
            keywords: ['関係ない'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: '合格のお守りはこちらです。いかがですか？',
        npcReading: 'goukaku no omamori wa kochira desu. ikaga desu ka?',
        npcVi: 'Bùa omamori cầu thi đỗ ở đây ạ. Bạn có muốn mua không?',
        choices: [
          ReplyChoice(
            ja: '合格のお守りを一つください。いくらですか？',
            reading: 'goukaku no omamori o hitotsu kudasai. ikura desu ka?',
            vi: 'Cho em một bùa cầu thi đỗ ạ. Bao nhiêu tiền ạ?',
            points: 10,
            feedbackVi: '〜を一つください + いくらですか, mua omamori chuẩn lịch sự.',
            keywords: ['お守りを一つください', 'いくらですか'],
          ),
          ReplyChoice(
            ja: 'お守りちょうだい。',
            reading: 'omamori choudai.',
            vi: 'Cho em bùa.',
            points: 5,
            feedbackVi: 'ください lịch sự hơn ちょうだい khi mua ở đền.',
            keywords: ['お守りちょうだい'],
          ),
          ReplyChoice(
            ja: '高いです。いりません。',
            reading: 'takai desu. irimasen.',
            vi: 'Đắt quá. Em không cần.',
            points: 0,
            feedbackVi:
                'Chưa hỏi giá đã chê đắt thì hơi vội. Hỏi いくらですか trước nhé.',
            keywords: ['高いです', 'いりません'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: '参道の梅ヶ枝餅も有名ですよ。食べましたか？',
        npcReading: 'sandou no umegae mochi mo yuumei desu yo. tabemashita ka?',
        npcVi:
            'Bánh umegae mochi trên đường vào đền cũng nổi tiếng lắm. Bạn ăn chưa?',
        choices: [
          ReplyChoice(
            ja: 'まだです。梅ヶ枝餅を二つ買いたいです。',
            reading: 'mada desu. umegae mochi o futatsu kaitai desu.',
            vi: 'Em chưa ạ. Em muốn mua hai cái umegae mochi.',
            points: 10,
            feedbackVi: 'まだです + 〜を二つ買いたいです, đếm bánh bằng 〜つ rất đúng.',
            keywords: ['梅ヶ枝餅を二つ', '買いたいです'],
          ),
          ReplyChoice(
            ja: 'まだ。餅ほしい。',
            reading: 'mada. mochi hoshii.',
            vi: 'Chưa. Em muốn bánh.',
            points: 5,
            feedbackVi: 'Thêm です và tên bánh 梅ヶ枝餅 sẽ rõ và lịch sự hơn.',
            keywords: ['餅ほしい'],
          ),
          ReplyChoice(
            ja: '餅は嫌いです。',
            reading: 'mochi wa kirai desu.',
            vi: 'Em ghét bánh mochi.',
            points: 0,
            feedbackVi:
                'Nói 嫌いです thẳng thừng hơi nặng. Không muốn ăn thì nói 大丈夫です。',
            keywords: ['餅は嫌い'],
          ),
        ],
      ),
      DialogueStep(
        npcJa: '他に何かありますか？',
        npcReading: 'hoka ni nanika arimasu ka?',
        npcVi: 'Bạn còn cần gì nữa không ạ?',
        choices: [
          ReplyChoice(
            ja: 'すみません、太宰府駅へはどう行きますか？',
            reading: 'sumimasen, dazaifu eki e wa dou ikimasu ka?',
            vi: 'Xin lỗi, đi tới ga Dazaifu thì đi thế nào ạ?',
            points: 10,
            feedbackVi: 'すみません + 〜へはどう行きますか, hỏi đường chuẩn lịch sự.',
            keywords: ['太宰府駅へはどう行きますか'],
          ),
          ReplyChoice(
            ja: '駅はどこ？',
            reading: 'eki wa doko?',
            vi: 'Ga ở đâu?',
            points: 5,
            feedbackVi: 'Thêm すみません và ですか sẽ lịch sự hơn nhiều.',
            keywords: ['駅はどこ'],
          ),
          ReplyChoice(
            ja: '早く教えて。',
            reading: 'hayaku oshiete.',
            vi: 'Chỉ nhanh lên.',
            points: 0,
            feedbackVi: 'Ra lệnh 早く教えて rất thô. Hãy dùng すみません、教えてください。',
            keywords: ['早く教えて'],
          ),
        ],
      ),
    ],
  ),
];

/// Normalizes Japanese text for tolerant speech matching: katakana ->
/// hiragana, common kanji/kana variants, dropped long vowels, small kana,
/// spaces and punctuation that recognizers often change.
String normalizeJapaneseSpeech(String input) {
  var out = input.toLowerCase();
  const variants = {
    '下さい': 'ください',
    '有難う': 'ありがとう',
    '有り難う': 'ありがとう',
    '要りません': 'いりません',
    '要らない': 'いらない',
    '御座います': 'ございます',
    '宜しく': 'よろしく',
    '御願い': 'おねがい',
    'お願い': 'おねがい',
    '下さいませ': 'ください',
    '出来ます': 'できます',
    '分かりません': 'わかりません',
    '解りません': 'わかりません',
    '行きたい': 'いきたい',
    '行きます': 'いきます',
    '買います': 'かいます',
    '買って': 'かって',
    '教えて': 'おしえて',
    '教え': 'おしえ',
    '大丈夫': 'だいじょうぶ',
    '結構': 'けっこう',
    '少し': 'すこし',
    '私': 'わたし',
    '僕': 'ぼく',
    '円': 'えん',
    '駅': 'えき',
    '店': 'みせ',
    // Common recognizer mishearings of polite phrases.
    'すいません': 'すみません',
    'すみまん': 'すみません',
    'ありがとございます': 'ありがとうございます',
    'ありがとうございまん': 'ありがとうございます',
    'おねがいしまん': 'おねがいします',
    'お願いしまん': 'おねがいします',
    'よろしくおねがいしまん': 'よろしくおねがいします',
    'いりまん': 'いりません',
    'いりませんん': 'いりません',
    'けっこうです': 'けっこうです',
    'だいじょうぶです': 'だいじょうぶです',
    'わかりまん': 'わかりません',
    'おしえてください': 'おしえてください',
    // Fillers / hesitation sounds recognizers insert around real speech.
    'えっと': '',
    'えーっと': '',
    'あのー': '',
    'あのう': '',
    'うーん': '',
    'えー': '',
    'あー': '',
    'ー': '',
    '〜': '',
    '~': '',
    'ぁ': 'あ',
    'ぃ': 'い',
    'ぅ': 'う',
    'ぇ': 'え',
    'ぉ': 'お',
    'ゃ': 'や',
    'ゅ': 'ゆ',
    'ょ': 'よ',
    'っ': 'つ',
    'を': 'お',
    'づ': 'ず',
    'ぢ': 'じ',
  };
  variants.forEach((k, v) => out = out.replaceAll(k, v));
  final buf = StringBuffer();
  for (final rune in out.runes) {
    // Katakana -> hiragana
    if (rune >= 0x30A1 && rune <= 0x30F6) {
      buf.writeCharCode(rune - 0x60);
    } else {
      buf.writeCharCode(rune);
    }
  }
  var normalized = buf.toString().replaceAll(
        RegExp(r'[\s、。！？!?・…「」『』（）()\-]'),
        '',
      );
  // Katakana fillers only become hiragana above, so strip them again here.
  for (final filler in ['えつと']) {
    if (normalized.startsWith(filler)) {
      normalized = normalized.substring(filler.length);
    }
  }
  return normalized;
}

int _editDistance(String a, String b) {
  final dp = List.generate(a.length + 1, (i) => List.filled(b.length + 1, 0));
  for (var i = 0; i <= a.length; i++) dp[i][0] = i;
  for (var j = 0; j <= b.length; j++) dp[0][j] = j;
  for (var i = 1; i <= a.length; i++) {
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      var best = dp[i - 1][j] + 1;
      if (dp[i][j - 1] + 1 < best) best = dp[i][j - 1] + 1;
      if (dp[i - 1][j - 1] + cost < best) best = dp[i - 1][j - 1] + cost;
      dp[i][j] = best;
    }
  }
  return dp[a.length][b.length];
}

/// True when [needle] appears in [haystack] allowing small mishearings:
/// exact substring, or a window with edit distance <= 1 (len>=4) / <=2 (len>=8).
bool _fuzzyContains(String haystack, String needle) {
  if (needle.isEmpty) return false;
  if (haystack.contains(needle)) return true;
  if (needle.length < 4) return false;
  final allowed = needle.length >= 8 ? 2 : 1;
  for (var len = needle.length - allowed;
      len <= needle.length + allowed;
      len++) {
    if (len <= 0) continue;
    for (var i = 0; i + len <= haystack.length; i++) {
      if (_editDistance(haystack.substring(i, i + len), needle) <= allowed) {
        return true;
      }
    }
  }
  return false;
}

double _bigramOverlap(String a, String b) {
  if (a.length < 2 || b.length < 2) return 0;
  final gramsA = {
    for (var i = 0; i + 2 <= a.length; i++) a.substring(i, i + 2),
  };
  final gramsB = {
    for (var i = 0; i + 2 <= b.length; i++) b.substring(i, i + 2),
  };
  final hit = gramsA.intersection(gramsB).length;
  return hit / gramsB.length;
}

/// Returns the choice index whose keywords best match recognized speech,
/// tolerant of mishearings, or -1 when nothing matches confidently.
/// Raw match score of one choice against normalized speech; higher is
/// better, roughly proportional to how much of the expected sentence and
/// its keywords were heard.
double scoreSpokenChoice(String spoken, ReplyChoice choice) {
  var score = 0.0;
  for (final keyword in choice.keywords) {
    final key = normalizeJapaneseSpeech(keyword);
    if (key.isEmpty) continue;
    if (spoken.contains(key)) {
      score += key.length * 2;
    } else if (_fuzzyContains(spoken, key)) {
      score += key.length * 1.4;
    }
  }
  final full = normalizeJapaneseSpeech(choice.ja);
  if (full.isNotEmpty && spoken.contains(full)) score += full.length * 2;
  score += _bigramOverlap(spoken, full) * 6;
  // Polite markers heard clearly should favour the polite sentence even
  // when the casual core phrase is contained inside it.
  for (final marker in [
    'すみません',
    'ですか',
    'ください',
    'ございます',
    'お願い'.replaceAll('お願い', 'おねがい'),
  ]) {
    if (spoken.contains(marker) && full.contains(marker)) score += 8;
  }
  return score;
}

int matchSpokenReply(String recognized, List<ReplyChoice> choices) {
  final spoken = normalizeJapaneseSpeech(recognized);
  if (spoken.isEmpty) return -1;
  var bestIndex = -1;
  var bestScore = 0.0;
  for (var i = 0; i < choices.length; i++) {
    final score = scoreSpokenChoice(spoken, choices[i]);
    if (score > bestScore) {
      bestScore = score;
      bestIndex = i;
    }
  }
  return bestScore >= 3 ? bestIndex : -1;
}

/// Pick the recognizer alternative that best matches an expected answer.
int matchSpokenAlternatives(
  List<String> alternatives,
  List<ReplyChoice> choices,
) {
  for (final alt in alternatives) {
    final index = matchSpokenReply(alt, choices);
    if (index >= 0) return index;
  }
  return -1;
}

/// Topic vocabulary per scene so speech recognition results are judged
/// in context: a transcript full of school words at school is trusted,
/// unrelated words are treated as "not heard clearly", never as a harsh
/// wrong answer.
const Map<String, List<String>> roleplayContextVocabulary = {
  'combini': [
    'おにぎり',
    'おにぎりはどこ',
    '袋',
    'ふくろ',
    '温め',
    'あたため',
    'カード',
    '円',
    'えん',
    'ください',
    'いりません',
    'けっこうです',
    'レジ',
    'お会計',
    'おかいけい',
    '現金',
    'げんきん',
    'ポイントカード',
    '弁当',
    'べんとう',
    '飲み物',
    'のみもの',
    '温かい',
    'あたたかい',
  ],
  'ramen': [
    'ラーメン',
    '一人',
    'ひとり',
    'カウンター',
    '美味しい',
    'おいしい',
    '注文',
    'ちゅうもん',
    'おすすめ',
    '替え玉',
    'かえだま',
    '餃子',
    'ぎょうざ',
    'ありがとうございます',
    'ごちそうさま',
    '辛い',
    'からい',
    '席',
    'せき',
  ],
  'station': [
    '桜島',
    'さくらじま',
    'フェリー',
    '市電',
    'しでん',
    '駅',
    'えき',
    '切符',
    'きっぷ',
    '現金',
    'げんきん',
    '何時',
    'なんじ',
    '乗り場',
    'のりば',
    '鹿児島中央駅',
    'かごしまちゅうおうえき',
    '改札',
    'かいさつ',
    'ホーム',
    '時刻表',
    'じこくひょう',
  ],
  'shiyakusho': [
    '住所',
    'じゅうしょ',
    '登録',
    'とうろく',
    '在留カード',
    'ざいりゅうカード',
    '保険',
    'ほけん',
    '窓口',
    'まどぐち',
    '引っ越し',
    'ひっこし',
    '転入届',
    'てんにゅうとどけ',
    '国民健康保険',
    'こくみんけんこうほけん',
    '書類',
    'しょるい',
    '番号札',
    'ばんごうふだ',
  ],
  'tenmonkan': [
    'ベトナム',
    '桜島',
    'さくらじま',
    'お土産',
    'おみやげ',
    'かるかん',
    '綺麗',
    'きれい',
    '天文館',
    'てんもんかん',
    '写真',
    'しゃしん',
    '道',
    'みち',
    'ありがとうございます',
    'すみません',
  ],
  'dz-gate': [
    'ベトナム',
    '天満宮',
    'てんまんぐう',
    '週末',
    'しゅうまつ',
    '新入生',
    'しんにゅうせい',
    'よろしく',
    '日本経済大学',
    'にほんけいざいだいがく',
    '桜',
    'さくら',
    '先輩',
    'せんぱい',
    'はじめまして',
  ],
  'dz-stairs': [
    '桜',
    'さくら',
    'クラス',
    '授業',
    'じゅぎょう',
    '食堂',
    'しょくどう',
    '日本語',
    'にほんご',
    '何時',
    'なんじ',
    '教室',
    'きょうしつ',
    '一緒に',
    'いっしょに',
    '昼ご飯',
    'ひるごはん',
  ],
  'dz-classroom': [
    '教室',
    'きょうしつ',
    '授業',
    'じゅぎょう',
    '休みたい',
    'やすみたい',
    '熱',
    'ねつ',
    '病院',
    'びょういん',
    '先生',
    'せんせい',
    'すみません',
    '遅れ',
    'おくれ',
    '宿題',
    'しゅくだい',
    '質問',
    'しつもん',
    '日本経済大学',
    'にほんけいざいだいがく',
    '建物はどちら',
    'たてものはどちら',
    '授業は何時から',
    'じゅぎょうはなんじから',
  ],
  'dz-office': [
    '奨学金',
    'しょうがくきん',
    '申し込み',
    'もうしこみ',
    '書類',
    'しょるい',
    '在留カード',
    'ざいりゅうカード',
    '締め切り',
    'しめきり',
    '学生課',
    'がくせいか',
    'いつまで',
    '必要',
    'ひつよう',
    'お願いします',
  ],
  'dz-library': [
    '図書館',
    'としょかん',
    '教科書',
    'きょうかしょ',
    '借りたい',
    'かりたい',
    '学生証',
    'がくせいしょう',
    '食堂',
    'しょくどう',
    'カレー',
    '返却',
    'へんきゃく',
    'いつまで',
    'お願いします',
  ],
  'dz-tenmangu': [
    '天満宮',
    'てんまんぐう',
    'お参り',
    'おまいり',
    '合格',
    'ごうかく',
    'お守り',
    'おまもり',
    '梅ヶ枝餅',
    'うめがえもち',
    '試験',
    'しけん',
    '太宰府駅',
    'だざいふえき',
    '二つ',
    'ふたつ',
    '一つ',
    'ひとつ',
    'お願いします',
    'ありがとうございます',
    // Mic sample sentences: torii / red bridge / main hall.
    '太宰府天満宮はどこ',
    '鳥居をくぐります',
    'とりいをくぐります',
    '赤い橋',
    'あかいはし',
    '写真を撮ってもいい',
    'しゃしんをとってもいい',
    '学業成就',
    'がくぎょうじょうじゅ',
    'いい天気',
    'いいてんき',
  ],
  'postoffice': [
    '郵便局',
    'ゆうびんきょく',
    '荷物',
    'にもつ',
    'ベトナム',
    '航空便',
    'こうくうびん',
    '船便',
    'ふなびん',
    '伝票',
    'でんぴょう',
    '住所',
    'じゅうしょ',
    'いくら',
    '何日',
    'なんにち',
    '送りたい',
    'おくりたい',
  ],
  'supermarket': [
    '野菜',
    'やさい',
    '鶏肉',
    'とりにく',
    '賞味期限',
    'しょうみきげん',
    'レジ袋',
    'レジぶくろ',
    '売り場',
    'うりば',
    'スーパー',
    'エコバッグ',
    'いりません',
    'けっこうです',
    'どこですか',
    '肉',
    'にく',
  ],
  'vending': [
    '自動販売機',
    'じどうはんばいき',
    'お茶',
    'おちゃ',
    '小銭',
    'こぜに',
    '百円玉',
    'ひゃくえんだま',
    '五十円玉',
    'ごじゅうえんだま',
    '住んでいます',
    'すんでいます',
    'マンション',
    'おすすめ',
    '近所',
    'きんじょ',
    'よろしくお願いします',
  ],
};

/// Polite key phrases accepted as progress even when the rest of the
/// sentence was misheard.
const List<String> politeKeyPhrases = [
  'よろしくお願いします',
  'ありがとうございます',
  'お願いします',
  'すみません',
  'ください',
  'わかりました',
  '大丈夫です',
  '結構です',
  'いりません',
  'ありがとう',
  'よろしく',
  'お願い',
];

class SpeechMatchResult {
  const SpeechMatchResult({
    required this.index,
    required this.confidence,
    required this.partial,
    required this.heard,
    required this.inContext,
  });

  /// Matched choice index, or -1 when unclear/unrelated.
  final int index;

  /// 0..1 rough confidence.
  final double confidence;

  /// True when only a key phrase was heard clearly.
  final bool partial;

  /// Best transcript heard.
  final String heard;

  /// True when transcript contains scene topic vocabulary.
  final bool inContext;

  bool get isClear => index >= 0;
}

/// Context-aware matching over recognizer alternatives: score each
/// alternative against expected answers + scene vocabulary, prefer the
/// in-context interpretation, accept partial polite key phrases, and
/// return index -1 (unclear, not wrong) for unrelated transcripts.
SpeechMatchResult matchSpokenInContext(
  List<String> alternatives,
  List<ReplyChoice> choices, {
  String? locationId,
}) {
  final vocab = roleplayContextVocabulary[locationId] ?? const <String>[];
  var best = const SpeechMatchResult(
    index: -1,
    confidence: 0,
    partial: false,
    heard: '',
    inContext: false,
  );
  var bestScore = -1.0;
  for (var altIndex = 0; altIndex < alternatives.length; altIndex++) {
    final alt = alternatives[altIndex];
    final spoken = normalizeJapaneseSpeech(alt);
    if (spoken.isEmpty) continue;
    // Scene vocabulary heard (exact or one sound off) boosts trust.
    var contextHits = 0;
    for (final w in vocab) {
      final key = normalizeJapaneseSpeech(w);
      if (key.length >= 2 && _fuzzyContains(spoken, key)) contextHits++;
    }
    final inContext = contextHits > 0;
    // Earlier alternatives are the recognizer's favourites; later ones
    // need a clearly better answer/context fit to win.
    final orderPenalty = altIndex * 1.5;

    var choiceIndex = -1;
    var choiceScore = 0.0;
    for (var i = 0; i < choices.length; i++) {
      final score = scoreSpokenChoice(spoken, choices[i]);
      if (score > choiceScore) {
        choiceScore = score;
        choiceIndex = i;
      }
    }
    if (choiceIndex >= 0 && choiceScore >= 3) {
      final full = normalizeJapaneseSpeech(choices[choiceIndex].ja);
      final heardPolite = politeKeyPhrases.any(
        (ph) => _fuzzyContains(spoken, normalizeJapaneseSpeech(ph)),
      );
      final isPartial = spoken.length < full.length * 0.6 && heardPolite;
      final total = choiceScore + contextHits * 4 - orderPenalty;
      if (total > bestScore) {
        bestScore = total;
        final conf = isPartial
            ? 0.6
            : (0.75 +
                    (contextHits > 0 ? 0.15 : 0) +
                    (choiceScore > 20 ? 0.08 : 0))
                .clamp(0.0, 0.98);
        best = SpeechMatchResult(
          index: choiceIndex,
          confidence: conf,
          partial: isPartial,
          heard: alt,
          inContext: inContext,
        );
      }
      continue;
    }
    // Partial progress: a polite key phrase (possibly one sound off) from
    // an expected answer, ideally with scene vocabulary around it.
    for (final phrase in politeKeyPhrases) {
      final key = normalizeJapaneseSpeech(phrase);
      if (!_fuzzyContains(spoken, key)) continue;
      for (var i = 0; i < choices.length; i++) {
        if (!normalizeJapaneseSpeech(choices[i].ja).contains(key) ||
            choices[i].points <= 0) {
          continue;
        }
        final total = 6 + contextHits * 4 - orderPenalty;
        if (total > bestScore) {
          bestScore = total;
          best = SpeechMatchResult(
            index: i,
            confidence: inContext ? 0.62 : 0.55,
            partial: true,
            heard: alt,
            inContext: inContext,
          );
        }
      }
    }
    if (best.heard.isEmpty) {
      best = SpeechMatchResult(
        index: -1,
        confidence: inContext ? 0.3 : 0.05,
        partial: false,
        heard: alt,
        inContext: inContext,
      );
    }
  }
  return best;
}

/// Star rating for a finished quest: 3 stars at >=90% of max points.
int questStars(int points, int maxPoints) {
  if (maxPoints <= 0) return 0;
  final ratio = points / maxPoints;
  if (ratio >= 0.9) return 3;
  if (ratio >= 0.6) return 2;
  if (ratio > 0) return 1;
  return 0;
}

/// Mic practice sample sentences per landmark, with romaji + Vietnamese
/// hints shown in the dialogue box so players can read aloud.
const Map<String, List<({String ja, String romaji, String vi})>>
    micSampleSentences = {
  'torii': [
    (
      ja: 'こんにちは、太宰府天満宮はどこですか？',
      romaji: 'konnichiwa, Dazaifu Tenmanguu wa doko desu ka?',
      vi: 'Xin chào, đền Dazaifu Tenmangu ở đâu ạ?',
    ),
    (
      ja: '鳥居をくぐります。',
      romaji: 'torii o kugurimasu.',
      vi: 'Tôi đi qua cổng torii.',
    ),
  ],
  'bridge': [
    (
      ja: '赤い橋がとてもきれいですね。',
      romaji: 'akai hashi ga totemo kirei desu ne.',
      vi: 'Cầu đỏ đẹp quá nhỉ.',
    ),
    (
      ja: 'ここで写真を撮ってもいいですか？',
      romaji: 'koko de shashin o totte mo ii desu ka?',
      vi: 'Tôi chụp ảnh ở đây được không ạ?',
    ),
  ],
  'hall': [
    (
      ja: '学業成就をお願いします。',
      romaji: 'gakugyou jouju o onegai shimasu.',
      vi: 'Con xin cầu học hành thành đạt.',
    ),
    (
      ja: '今日はいい天気ですね。',
      romaji: 'kyou wa ii tenki desu ne.',
      vi: 'Hôm nay trời đẹp nhỉ.',
    ),
  ],
  'university': [
    (
      ja: '日本経済大学の建物はどちらですか？',
      romaji: 'Nihon Keizai Daigaku no tatemono wa dochira desu ka?',
      vi: 'Tòa nhà trường Đại học Kinh tế Nhật Bản ở phía nào ạ?',
    ),
    (
      ja: '授業は何時からですか？',
      romaji: 'jugyou wa nanji kara desu ka?',
      vi: 'Buổi học bắt đầu lúc mấy giờ ạ?',
    ),
  ],
};

/// Which sample sets belong to a location's dialogue.
List<({String ja, String romaji, String vi})> micSamplesForLocation(
  String locationId,
) =>
    switch (locationId) {
      'dz-tenmangu' => [
          ...micSampleSentences['torii']!,
          ...micSampleSentences['bridge']!,
          ...micSampleSentences['hall']!,
        ],
      'dz-gate' ||
      'dz-classroom' ||
      'dz-stairs' =>
        micSampleSentences['university']!,
      _ => const [],
    };

/// Full Dazaifu companion route: 4 scenes, each with intro, keywords,
/// reply chips (polite / short / ask_back, scoring: false), NPC
/// replies, expressions, audioKeys (played via Japanese TTS until real
/// audio files exist) and synthesized sfx names.
class DazaifuRouteChip {
  const DazaifuRouteChip({
    required this.type,
    required this.jp,
    required this.romaji,
    required this.vi,
    required this.replyJp,
    required this.replyVi,
    required this.expression,
    required this.audioKey,
    required this.sfx,
  });
  final String type; // polite | short | ask_back
  final String jp;
  final String romaji;
  final String vi;
  final String replyJp;
  final String replyVi;
  final String expression; // smile_nod | smile | gentle
  final String audioKey; // TTS text key, e.g. torii_polite
  final String sfx; // synthesized: soft_chime | door_chime | ...
}

class DazaifuRouteScene {
  const DazaifuRouteScene({
    required this.id,
    required this.introJp,
    required this.introVi,
    required this.keywords,
    required this.chips,
  });
  final String id;
  final String introJp;
  final String introVi;
  final List<({String jp, String romaji, String vi})> keywords;
  final List<DazaifuRouteChip> chips;
  bool get scoring => false;
}

const List<DazaifuRouteScene> dazaifuRoute = [
  DazaifuRouteScene(
    id: 'torii',
    introJp: '鳥居の前に着きました。',
    introVi: 'Mình đã tới trước cổng torii rồi.',
    keywords: [
      (jp: '鳥居', romaji: 'torii', vi: 'cổng torii'),
      (jp: '境内', romaji: 'keidai', vi: 'khuôn viên đền'),
    ],
    chips: [
      DazaifuRouteChip(
        type: 'polite',
        jp: 'こんにちは、太宰府天満宮はどこですか？',
        romaji: 'konnichiwa, Dazaifu Tenmanguu wa doko desu ka?',
        vi: 'Xin chào, đền Dazaifu Tenmangu ở đâu ạ?',
        replyJp: 'ええ、ここから境内に入りますよ。',
        replyVi: 'Vâng, từ đây vào khuôn viên đền.',
        expression: 'smile_nod',
        audioKey: 'torii_polite',
        sfx: 'soft_chime',
      ),
      DazaifuRouteChip(
        type: 'short',
        jp: '鳥居をくぐります。',
        romaji: 'torii o kugurimasu.',
        vi: 'Tôi đi qua cổng torii.',
        replyJp: 'うん、行きましょう。',
        replyVi: 'Ừ, mình đi thôi.',
        expression: 'smile',
        audioKey: 'torii_short',
        sfx: 'soft_chime',
      ),
      DazaifuRouteChip(
        type: 'ask_back',
        jp: '境内は広いですか？',
        romaji: 'keidai wa hiroi desu ka?',
        vi: 'Khuôn viên đền có rộng không ạ?',
        replyJp: 'ええ、ゆっくり歩きましょう。',
        replyVi: 'Vâng, mình đi thong thả nhé.',
        expression: 'smile_nod',
        audioKey: 'torii_ask_back',
        sfx: 'soft_chime',
      ),
    ],
  ),
  DazaifuRouteScene(
    id: 'bridge',
    introJp: '赤い太鼓橋が見えます。',
    introVi: 'Thấy cầu đỏ Taikobashi rồi.',
    keywords: [
      (jp: '赤い橋', romaji: 'akai hashi', vi: 'cầu đỏ'),
      (jp: '写真', romaji: 'shashin', vi: 'ảnh'),
    ],
    chips: [
      DazaifuRouteChip(
        type: 'polite',
        jp: '赤い橋がとてもきれいですね。',
        romaji: 'akai hashi ga totemo kirei desu ne.',
        vi: 'Cầu đỏ đẹp quá nhỉ.',
        replyJp: 'ええ、心字池もきれいですよ。',
        replyVi: 'Vâng, hồ Shinji cũng đẹp lắm.',
        expression: 'smile_nod',
        audioKey: 'bridge_polite',
        sfx: 'soft_chime',
      ),
      DazaifuRouteChip(
        type: 'short',
        jp: 'きれいですね。',
        romaji: 'kirei desu ne.',
        vi: 'Đẹp quá nhỉ.',
        replyJp: 'うん、いい景色ですね。',
        replyVi: 'Ừ, cảnh đẹp thật.',
        expression: 'smile',
        audioKey: 'bridge_short',
        sfx: 'soft_chime',
      ),
      DazaifuRouteChip(
        type: 'ask_back',
        jp: 'ここで写真を撮ってもいいですか？',
        romaji: 'koko de shashin o totte mo ii desu ka?',
        vi: 'Tôi chụp ảnh ở đây được không ạ?',
        replyJp: 'ええ、どうぞ。',
        replyVi: 'Vâng, mời bạn cứ chụp.',
        expression: 'smile_nod',
        audioKey: 'bridge_ask_back',
        sfx: 'soft_chime',
      ),
    ],
  ),
  DazaifuRouteScene(
    id: 'hall',
    introJp: '本殿の前に来ました。',
    introVi: 'Mình đã tới trước chính điện.',
    keywords: [
      (jp: '学業成就', romaji: 'gakugyou jouju', vi: 'học hành thành đạt'),
      (jp: '天気', romaji: 'tenki', vi: 'thời tiết'),
    ],
    chips: [
      DazaifuRouteChip(
        type: 'polite',
        jp: '学業成就をお願いします。',
        romaji: 'gakugyou jouju o onegai shimasu.',
        vi: 'Con xin cầu học hành thành đạt.',
        replyJp: 'ええ、きっと大丈夫ですよ。',
        replyVi: 'Vâng, chắc chắn sẽ ổn thôi.',
        expression: 'smile_nod',
        audioKey: 'hall_polite',
        sfx: 'soft_chime',
      ),
      DazaifuRouteChip(
        type: 'short',
        jp: '今日はいい天気ですね。',
        romaji: 'kyou wa ii tenki desu ne.',
        vi: 'Hôm nay trời đẹp nhỉ.',
        replyJp: 'うん、気持ちいいですね。',
        replyVi: 'Ừ, dễ chịu thật.',
        expression: 'smile',
        audioKey: 'hall_short',
        sfx: 'soft_chime',
      ),
      DazaifuRouteChip(
        type: 'ask_back',
        jp: 'お守りはどこで買えますか？',
        romaji: 'omamori wa doko de kaemasu ka?',
        vi: 'Bùa omamori mua ở đâu ạ?',
        replyJp: 'ええ、あちらの授与所ですよ。',
        replyVi: 'Vâng, ở quầy bên kia đó.',
        expression: 'smile_nod',
        audioKey: 'hall_ask_back',
        sfx: 'soft_chime',
      ),
    ],
  ),
  DazaifuRouteScene(
    id: 'university',
    introJp: '日本経済大学に着きました。',
    introVi: 'Mình đã tới trường Đại học Kinh tế Nhật Bản.',
    keywords: [
      (jp: '日本経済大学', romaji: 'Nihon Keizai Daigaku', vi: 'ĐH Kinh tế Nhật Bản'),
      (jp: '授業', romaji: 'jugyou', vi: 'buổi học'),
    ],
    chips: [
      DazaifuRouteChip(
        type: 'polite',
        jp: '日本経済大学の建物はどちらですか？',
        romaji: 'Nihon Keizai Daigaku no tatemono wa dochira desu ka?',
        vi: 'Tòa nhà trường ở phía nào ạ?',
        replyJp: 'ええ、あの建物ですよ。',
        replyVi: 'Vâng, tòa nhà kia đó.',
        expression: 'smile_nod',
        audioKey: 'university_polite',
        sfx: 'soft_chime',
      ),
      DazaifuRouteChip(
        type: 'short',
        jp: '授業は何時からですか？',
        romaji: 'jugyou wa nanji kara desu ka?',
        vi: 'Buổi học bắt đầu lúc mấy giờ ạ?',
        replyJp: 'うん、九時からですよ。',
        replyVi: 'Ừ, từ 9 giờ đó.',
        expression: 'smile',
        audioKey: 'university_short',
        sfx: 'soft_chime',
      ),
      DazaifuRouteChip(
        type: 'ask_back',
        jp: '教室はどこですか？',
        romaji: 'kyoushitsu wa doko desu ka?',
        vi: 'Phòng học ở đâu ạ?',
        replyJp: 'ええ、一緒に行きましょう。',
        replyVi: 'Vâng, mình cùng đi nhé.',
        expression: 'smile_nod',
        audioKey: 'university_ask_back',
        sfx: 'soft_chime',
      ),
    ],
  ),
];

/// Audio files (when recorded) live under this base:
/// audio_base + audioKey + '.mp3', e.g. audio/dazaifu/torii_intro.mp3.
/// Missing files fall back to Web Speech TTS ja-JP.
const String dazaifuAudioBase = 'audio/dazaifu/';
String dazaifuAudioPath(String audioKey) => '$dazaifuAudioBase$audioKey.mp3';

/// TTS text for an audioKey (no audio files yet): the chip sentence.
String? dazaifuAudioKeyText(String audioKey) {
  for (final scene in dazaifuRoute) {
    for (final chip in scene.chips) {
      if (chip.audioKey == audioKey) return chip.jp;
    }
  }
  return null;
}
