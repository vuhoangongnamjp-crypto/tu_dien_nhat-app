part of 'minami_chinese_lessons_screen.dart';

// Stable curriculum map: six HSK levels, twenty lesson slots per level.
// This increment delivers all HSK 1 lessons; HSK 2-6 are roadmap-only.
const Map<int, List<String>> _hskRoadmap = {
  1: ['Chào hỏi','Giới thiệu bản thân','Số đếm cơ bản','Gia đình','Quốc tịch và ngôn ngữ','Nghề nghiệp','Đồ ăn và thức uống','Ngày tháng và thời gian','Các ngày trong tuần','Trường học','Hoạt động thường ngày','Sở thích','Mua sắm và giá cả','Phương tiện đi lại','Thời tiết','Địa điểm và vị trí','Hỏi đường đơn giản','Sức khỏe cơ bản','Kế hoạch và lời mời','Ôn tập giao tiếp HSK 1'],
  2: ['Thói quen hằng ngày','Sinh hoạt gia đình','Ăn uống ngoài hàng','Mô tả ngoại hình','Tính cách và cảm xúc','Mùa và khí hậu','Du lịch và khách sạn','Phương tiện công cộng','Mua sắm quần áo','Sức khỏe và vận động','Học tập và công việc','Cuộc hẹn và lịch trình','So sánh đơn giản','Kinh nghiệm đã qua','Dự định tương lai','Yêu cầu và đề nghị','Khả năng và sở thích','Miêu tả nơi ở','Giao tiếp qua điện thoại','Ôn tập giao tiếp HSK 2'],
  3: ['Kể lại trải nghiệm','Du lịch và văn hóa','Học tập hiệu quả','Công việc và đồng nghiệp','Môi trường sống','Sức khỏe và lối sống','Công nghệ thường ngày','Quan hệ xã hội','Mua bán và dịch vụ','Giao thông và sự cố','Thời gian và tiến độ','Nguyên nhân và kết quả','Đưa ra lời khuyên','Nêu ý kiến cá nhân','Miêu tả thay đổi','Thể hiện cảm xúc','Tin tức đơn giản','Thành ngữ thông dụng','Đọc hiểu đoạn văn','Ôn tập giao tiếp HSK 3'],
  4: ['Quan điểm và lập luận','Giáo dục và phát triển','Nghề nghiệp chuyên môn','Kinh tế đời sống','Văn hóa và phong tục','Khoa học thường thức','Môi trường và đô thị','Truyền thông và internet','Sức khỏe cộng đồng','Quan hệ và ứng xử','Thành công và thử thách','Cảm xúc tinh tế','So sánh và đánh giá','Giải thích vấn đề','Thảo luận nhóm','Thuyết trình ngắn','Đọc bài báo','Viết đoạn văn','Nghe hội thoại dài','Ôn tập giao tiếp HSK 4'],
  5: ['Xã hội đương đại','Văn hóa Trung Hoa','Lịch sử và di sản','Kinh doanh và thương mại','Khoa học và đổi mới','Giáo dục và nghiên cứu','Môi trường toàn cầu','Y tế và chăm sóc','Tâm lý và hành vi','Truyền thông đại chúng','Nghệ thuật và văn học','Du lịch chuyên sâu','Phân tích số liệu','Trình bày quan điểm','Tranh luận có căn cứ','Tóm tắt văn bản','Viết thư trang trọng','Đọc hiểu chuyên đề','Nghe nội dung học thuật','Ôn tập giao tiếp HSK 5'],
  6: ['Tư duy phản biện','Triết học và tư tưởng','Kinh tế vĩ mô','Quan hệ quốc tế','Khoa học chuyên sâu','Công nghệ tương lai','Biến đổi khí hậu','Chính sách xã hội','Văn hóa và bản sắc','Văn học và phê bình','Ngôn ngữ và tu từ','Thành ngữ nâng cao','Phân tích diễn ngôn','Lập luận đa chiều','Thuyết trình học thuật','Viết luận nghị luận','Dịch và diễn giải','Đọc văn bản chuyên ngành','Nghe bài giảng dài','Tổng ôn và mô phỏng HSK 6'],
};

_ChineseLesson _hsk1Lesson(int number, String title, String introduction,
    List<_ChineseWord> words, List<_ChineseExample> examples) {
  final a = words[0], b = words[1], c = words[2];
  return _ChineseLesson(
    id: 'zh-hsk1-' + number.toString().padLeft(2, '0'),
    level: 'CƠ BẢN · HSK 1',
    titleVi: 'Bài ' + number.toString() + ' · ' + title,
    introduction: introduction,
    vocabulary: words,
    examples: examples,
    exercises: [
      _ChineseExercise(a.hanzi + ' có nghĩa là gì?', [a.meaningVi, b.meaningVi, c.meaningVi], 0),
      _ChineseExercise('Pinyin nào đúng với ' + b.hanzi + '?', [b.pinyin, a.pinyin, c.pinyin], 0),
      _ChineseExercise(c.hanzi + ' có nghĩa là gì?', [c.meaningVi, a.meaningVi, b.meaningVi], 0),
    ],
  );
}

final List<_ChineseLesson> _hsk1AdditionalLessons = [
  _hsk1Lesson(5,'Quốc tịch và ngôn ngữ','Nói về quê quán, quốc tịch và ngôn ngữ mình sử dụng.',[
    _ChineseWord('中国','Zhōngguó','Trung Quốc'),_ChineseWord('越南','Yuènán','Việt Nam'),_ChineseWord('汉语','Hànyǔ','tiếng Trung'),_ChineseWord('人','rén','người')
  ],[_ChineseExample('我是越南人。','Wǒ shì Yuènán rén.','Tôi là người Việt Nam.'),_ChineseExample('我会说汉语。','Wǒ huì shuō Hànyǔ.','Tôi biết nói tiếng Trung.')]),
  _hsk1Lesson(6,'Nghề nghiệp','Hỏi và trả lời về nghề nghiệp bằng mẫu câu ngắn.',[
    _ChineseWord('学生','xuésheng','học sinh / sinh viên'),_ChineseWord('老师','lǎoshī','giáo viên'),_ChineseWord('医生','yīshēng','bác sĩ'),_ChineseWord('工作','gōngzuò','công việc / làm việc')
  ],[_ChineseExample('我是学生。','Wǒ shì xuésheng.','Tôi là sinh viên.'),_ChineseExample('她是老师。','Tā shì lǎoshī.','Cô ấy là giáo viên.')]),
  _hsk1Lesson(7,'Đồ ăn và thức uống','Gọi tên một số món ăn, đồ uống quen thuộc.',[
    _ChineseWord('水','shuǐ','nước'),_ChineseWord('茶','chá','trà'),_ChineseWord('米饭','mǐfàn','cơm'),_ChineseWord('苹果','píngguǒ','táo')
  ],[_ChineseExample('我喝水。','Wǒ hē shuǐ.','Tôi uống nước.'),_ChineseExample('我喜欢吃苹果。','Wǒ xǐhuan chī píngguǒ.','Tôi thích ăn táo.')]),
  _hsk1Lesson(8,'Ngày tháng và thời gian','Hỏi giờ và nói về hôm nay, ngày mai.',[
    _ChineseWord('今天','jīntiān','hôm nay'),_ChineseWord('明天','míngtiān','ngày mai'),_ChineseWord('昨天','zuótiān','hôm qua'),_ChineseWord('现在','xiànzài','bây giờ')
  ],[_ChineseExample('今天星期一。','Jīntiān xīngqī yī.','Hôm nay là thứ Hai.'),_ChineseExample('现在几点？','Xiànzài jǐ diǎn?','Bây giờ là mấy giờ?')]),
  _hsk1Lesson(9,'Các ngày trong tuần','Luyện nói về thứ trong tuần và lịch học.',[
    _ChineseWord('星期','xīngqī','tuần / thứ'),_ChineseWord('星期一','xīngqī yī','thứ Hai'),_ChineseWord('星期六','xīngqī liù','thứ Bảy'),_ChineseWord('星期天','xīngqī tiān','Chủ nhật')
  ],[_ChineseExample('今天星期几？','Jīntiān xīngqī jǐ?','Hôm nay là thứ mấy?'),_ChineseExample('我星期六休息。','Wǒ xīngqī liù xiūxi.','Thứ Bảy tôi nghỉ.')]),
  _hsk1Lesson(10,'Trường học','Làm quen với từ vựng về trường lớp và học tập.',[
    _ChineseWord('学校','xuéxiào','trường học'),_ChineseWord('书','shū','sách'),_ChineseWord('汉字','Hànzì','chữ Hán'),_ChineseWord('学习','xuéxí','học tập')
  ],[_ChineseExample('我在学校学习。','Wǒ zài xuéxiào xuéxí.','Tôi học ở trường.'),_ChineseExample('这是一本书。','Zhè shì yì běn shū.','Đây là một quyển sách.')]),
  _hsk1Lesson(11,'Hoạt động thường ngày','Diễn đạt một vài hoạt động đơn giản trong ngày.',[
    _ChineseWord('吃','chī','ăn'),_ChineseWord('喝','hē','uống'),_ChineseWord('看','kàn','xem / nhìn'),_ChineseWord('去','qù','đi')
  ],[_ChineseExample('我去学校。','Wǒ qù xuéxiào.','Tôi đi đến trường.'),_ChineseExample('他看书。','Tā kàn shū.','Anh ấy đọc sách.')]),
  _hsk1Lesson(12,'Sở thích','Nói về điều mình thích và không thích.',[
    _ChineseWord('喜欢','xǐhuan','thích'),_ChineseWord('爱','ài','yêu / thích'),_ChineseWord('音乐','yīnyuè','âm nhạc'),_ChineseWord('电影','diànyǐng','phim')
  ],[_ChineseExample('我喜欢音乐。','Wǒ xǐhuan yīnyuè.','Tôi thích âm nhạc.'),_ChineseExample('他爱看电影。','Tā ài kàn diànyǐng.','Anh ấy thích xem phim.')]),
  _hsk1Lesson(13,'Mua sắm và giá cả','Hỏi giá và nói về số lượng khi mua đồ.',[
    _ChineseWord('钱','qián','tiền'),_ChineseWord('多少','duōshao','bao nhiêu'),_ChineseWord('买','mǎi','mua'),_ChineseWord('块','kuài','đồng (khẩu ngữ)')
  ],[_ChineseExample('这个多少钱？','Zhège duōshao qián?','Cái này bao nhiêu tiền?'),_ChineseExample('我买一个。','Wǒ mǎi yí ge.','Tôi mua một cái.')]),
  _hsk1Lesson(14,'Phương tiện đi lại','Nói cách di chuyển và hỏi người khác đi đâu.',[
    _ChineseWord('车','chē','xe'),_ChineseWord('出租车','chūzūchē','taxi'),_ChineseWord('坐','zuò','ngồi / đi bằng'),_ChineseWord('来','lái','đến')
  ],[_ChineseExample('我坐出租车。','Wǒ zuò chūzūchē.','Tôi đi taxi.'),_ChineseExample('你来学校吗？','Nǐ lái xuéxiào ma?','Bạn đến trường không?')]),
  _hsk1Lesson(15,'Thời tiết','Dùng các từ đơn giản để mô tả thời tiết.',[
    _ChineseWord('天气','tiānqì','thời tiết'),_ChineseWord('热','rè','nóng'),_ChineseWord('冷','lěng','lạnh'),_ChineseWord('下雨','xiàyǔ','mưa')
  ],[_ChineseExample('今天天气很好。','Jīntiān tiānqì hěn hǎo.','Hôm nay thời tiết rất đẹp.'),_ChineseExample('今天很热。','Jīntiān hěn rè.','Hôm nay rất nóng.')]),
  _hsk1Lesson(16,'Địa điểm và vị trí','Hỏi một đồ vật hoặc địa điểm ở đâu.',[
    _ChineseWord('这里','zhèlǐ','ở đây'),_ChineseWord('那里','nàlǐ','ở kia'),_ChineseWord('哪儿','nǎr','ở đâu'),_ChineseWord('里','lǐ','bên trong')
  ],[_ChineseExample('你在哪儿？','Nǐ zài nǎr?','Bạn đang ở đâu?'),_ChineseExample('书在这里。','Shū zài zhèlǐ.','Sách ở đây.')]),
  _hsk1Lesson(17,'Hỏi đường đơn giản','Hỏi vị trí và xác nhận nơi cần đến.',[
    _ChineseWord('在','zài','ở / tại'),_ChineseWord('这','zhè','đây / này'),_ChineseWord('那','nà','kia / đó'),_ChineseWord('哪','nǎ','nào')
  ],[_ChineseExample('学校在哪儿？','Xuéxiào zài nǎr?','Trường học ở đâu?'),_ChineseExample('在那儿。','Zài nàr.','Ở đằng kia.')]),
  _hsk1Lesson(18,'Sức khỏe cơ bản','Hỏi thăm sức khỏe và diễn đạt tình trạng đơn giản.',[
    _ChineseWord('身体','shēntǐ','cơ thể / sức khỏe'),_ChineseWord('病','bìng','bệnh'),_ChineseWord('怎么样','zěnmeyàng','thế nào'),_ChineseWord('好','hǎo','tốt / khỏe')
  ],[_ChineseExample('你身体怎么样？','Nǐ shēntǐ zěnmeyàng?','Sức khỏe bạn thế nào?'),_ChineseExample('我很好。','Wǒ hěn hǎo.','Tôi rất khỏe.')]),
  _hsk1Lesson(19,'Kế hoạch và lời mời','Dùng câu hỏi ngắn để rủ bạn và nói về dự định.',[
    _ChineseWord('想','xiǎng','muốn / nghĩ'),_ChineseWord('去','qù','đi'),_ChineseWord('一起','yìqǐ','cùng nhau'),_ChineseWord('明天','míngtiān','ngày mai')
  ],[_ChineseExample('明天一起去吧。','Míngtiān yìqǐ qù ba.','Ngày mai cùng đi nhé.'),_ChineseExample('我想喝茶。','Wǒ xiǎng hē chá.','Tôi muốn uống trà.')]),
  _hsk1Lesson(20,'Ôn tập giao tiếp HSK 1','Kết nối lời chào, giới thiệu, thời gian, sở thích và nhu cầu trong hội thoại ngắn.',[
    _ChineseWord('请','qǐng','mời / xin'),_ChineseWord('对不起','duìbuqǐ','xin lỗi'),_ChineseWord('没关系','méi guānxi','không sao'),_ChineseWord('再','zài','lại / lần nữa')
  ],[_ChineseExample('对不起！','Duìbuqǐ!','Xin lỗi!'),_ChineseExample('没关系。','Méi guānxi.','Không sao.')]),
];
