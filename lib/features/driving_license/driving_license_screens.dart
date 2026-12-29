import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../affiliate/affiliate_guides.dart';
import 'data/driving_license_question_bank.dart';
import 'data/driving_license_storage.dart';
import 'domain/driving_exam_engine.dart';

const _wine = Color(0xFF963D43);
const _paper = Color(0xFFFAF8F6);
const _types = {'karimen':'仮免','honmen':'本免','gentsuki':'原付'};
const _prefectures = ['北海道','青森県','岩手県','宮城県','秋田県','山形県','福島県','茨城県','栃木県','群馬県','埼玉県','千葉県','東京都','神奈川県','新潟県','富山県','石川県','福井県','山梨県','長野県','岐阜県','静岡県','愛知県','三重県','滋賀県','京都府','大阪府','兵庫県','奈良県','和歌山県','鳥取県','島根県','岡山県','広島県','山口県','徳島県','香川県','愛媛県','高知県','福岡県','佐賀県','長崎県','熊本県','大分県','宮崎県','鹿児島県','沖縄県'];

class _PrefsDrivingStore implements DrivingLicenseKeyValueStore {
  Future<SharedPreferences> get prefs => SharedPreferences.getInstance();
  @override Future<String?> read(String key) async => (await prefs).getString(key);
  @override Future<void> write(String key,String value) async { if (!await (await prefs).setString(key,value)) throw StateError('Không lưu được dữ liệu'); }
  @override Future<void> delete(String key) async { await (await prefs).remove(key); }
}
DrivingLicenseStorageAdapter createDrivingLicenseStorage() => kIsWeb ? WebDrivingLicenseStorageAdapter(_PrefsDrivingStore()) : MobileDrivingLicenseStorageAdapter(_PrefsDrivingStore());

class DrivingLicenseHomeScreen extends StatefulWidget {
  const DrivingLicenseHomeScreen({super.key});
  @override State<DrivingLicenseHomeScreen> createState()=>_DrivingLicenseHomeScreenState();
}
class _DrivingLicenseHomeScreenState extends State<DrivingLicenseHomeScreen> {
  late final Future<Map<String, dynamic>> catalog=DrivingLicenseQuestionBank.loadCatalog();
  final storage=createDrivingLicenseStorage();
  void exam(String category)=>Navigator.push(context,MaterialPageRoute(builder:(_)=>DrivingLicenseExamScreen(category:category,storage:storage)));
  void progress()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>DrivingLicenseProgressScreen(storage:storage)));
  @override Widget build(BuildContext context)=>Scaffold(
    backgroundColor:_paper,
    appBar:AppBar(backgroundColor:_paper,title:const Text('Học bằng lái xe Nhật Bản',style:TextStyle(fontWeight:FontWeight.w800)),actions:[IconButton(onPressed:progress,icon:const Icon(Icons.insights_rounded))]),
    body:FutureBuilder<Map<String, dynamic>>(future:catalog,builder:(context,s){
      if(s.hasError)return _message('Không tải được bộ câu hỏi.');
      if(!s.hasData)return const Center(child:CircularProgressIndicator(color:_wine));
      return ListView(padding:const EdgeInsets.all(16),children:[
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_wine, Color(0xFF5C2934), Color(0xFF38232E)],
            ),
            boxShadow: [
              BoxShadow(color: _wine.withValues(alpha: .20), blurRadius: 18, offset: const Offset(0, 8)),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                right: -10,
                top: 4,
                child: Icon(Icons.directions_car_filled_rounded, size: 112, color: Colors.white.withValues(alpha: .09)),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .13), borderRadius: BorderRadius.circular(30)),
                    child: const Text('MINAMI  ·  DRIVING IN JAPAN', style: TextStyle(color: Colors.white, fontSize: 10, letterSpacing: 1.2, fontWeight: FontWeight.w900)),
                  ),
                  const SizedBox(height: 15),
                  const Text('Chinh phục bằng lái\\ntại Nhật Bản.', style: TextStyle(color: Colors.white, fontSize: 27, height: 1.15, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 9),
                  const Text('Học luật bằng tiếng Việt · Hiểu thuật ngữ tiếng Nhật · Luyện thi từng bước.', style: TextStyle(color: Colors.white, height: 1.45, fontSize: 13)),
                  const SizedBox(height: 17),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      _heroTag(Icons.menu_book_rounded, 'Bài học dễ hiểu'),
                      _heroTag(Icons.quiz_rounded, 'Thi thử'),
                      _heroTag(Icons.school_rounded, 'Tìm trường gần bạn'),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height:14),
        _card('Bật vị trí để tìm trường lái xe phù hợp','Cho phép MINAMI xác định khu vực hiện tại để gợi ý trường 通学 và khóa nội trú 合宿免許 gần bạn.','Vị trí chỉ dùng khi bạn chủ động bấm nút; không lưu tọa độ. Bạn vẫn có thể chọn tỉnh/thành thủ công.',Icons.my_location_rounded,()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const A8DrivingSchoolGuideScreen()))),
        const SizedBox(height:18),_section('CHỌN LOẠI BẰNG'),
        ..._types.entries.map((e){
          final counts=Map<String, dynamic>.from(s.data!['category_counts'] as Map? ?? const {});
          final n=(counts[e.key] as num?)?.toInt() ?? 0;
          final subtitle=switch(e.key){'karimen'=>'Bằng tạm thời · 50 câu · 30 phút','honmen'=>'Luyện mở rộng 100 câu · đề thi chính thức 95 câu','gentsuki'=>'Bằng xe máy 原付 · 48 câu · 30 phút',_=>'Luyện thi bằng lái xe Nhật Bản'};
          return _card(e.value,subtitle,'$n câu luyện tập hiện có',Icons.directions_car_filled_rounded,()=>exam(e.key));
        }),
        const SizedBox(height:12),_section('BÀI HỌC THEO CHỦ ĐỀ'),

        _lesson(Icons.directions_walk_rounded,'Người đi bộ và giao lộ','Ưu tiên người đi bộ, vạch qua đường và giao lộ.'),
        _lesson(Icons.speed_rounded,'Tốc độ và khoảng cách','Tốc độ theo loại đường, giữ khoảng cách và phanh.'),
        _lesson(Icons.two_wheeler_rounded,'Xe máy và 原付','Rẽ phải hai giai đoạn và tiêu chuẩn mới.'),
        _lesson(Icons.pedal_bike_rounded,'Đi qua bên cạnh xe đạp','Quy tắc mới từ 01/04/2026 về khoảng cách và tốc độ an toàn.'),
        _lesson(Icons.cloud_rounded,'Lái xe ban đêm, thời tiết xấu','Đèn chiếu sáng, mưa tuyết và tầm nhìn.'),
        _lesson(Icons.car_crash_rounded,'Tai nạn và khẩn cấp','Dừng xe an toàn, cứu hộ và báo cảnh sát.'),
        const SizedBox(height:14),
        _card('Tìm trường lái xe gần bạn','Tìm trường 通学 hoặc khóa nội trú 合宿免許 theo tỉnh/thành.','Vị trí là tùy chọn; có chọn khu vực thủ công.',Icons.school_rounded,()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const A8DrivingSchoolGuideScreen()))),
        _card('Lịch sử và câu hỏi cần ôn','Theo dõi lượt thi thử, câu sai và tiến độ.','Lưu trên thiết bị',Icons.history_rounded,progress),
        const SizedBox(height:10),
        Text('Đây là câu hỏi luyện tập MINAMI tự biên soạn từ tài liệu công khai của cơ quan chức năng Nhật Bản, không phải đề thi chính thức hay đề thi quá khứ. 本免 chính thức có 95 câu; MINAMI cung cấp chế độ luyện mở rộng 100 câu. Từng câu chỉ được đánh dấu đã kiểm chứng sau khi đối chiếu riêng đáp án và giải thích với nguồn pháp luật.',style:const TextStyle(fontSize:11,color:Color(0xFF77716E),height:1.5))
      ]);
    }),
  );
}

class DrivingLicenseExamScreen extends StatefulWidget {
  final String category; final DrivingLicenseStorageAdapter storage;
  const DrivingLicenseExamScreen({super.key,required this.category,required this.storage});
  @override State<DrivingLicenseExamScreen> createState()=>_DrivingLicenseExamScreenState();
}
class _DrivingLicenseExamScreenState extends State<DrivingLicenseExamScreen>{
  late final Future<List<DrivingLicenseQuestion>> questions=DrivingLicenseQuestionBank.loadCategory(category:widget.category).then((b){final pool=b.questions.where((q)=>q.status=='active').toList();pool.shuffle(math.Random.secure());final uniqueByTopic=<String,DrivingLicenseQuestion>{};for(final q in pool){uniqueByTopic.putIfAbsent(q.topic,()=>q);}final available=uniqueByTopic.values.toList();final count=switch(widget.category){'karimen'=>50,'honmen'=>100,'gentsuki'=>48,_=>available.length};return available.length>count?available.take(count).toList():available;});
  final answers=<String,bool>{}; int index=0; bool saving=false;
  Future<void> submit(List<DrivingLicenseQuestion> qs) async {
    if(answers.length!=qs.length){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Hãy trả lời tất cả câu hỏi trước khi nộp.')));return;}
    setState(()=>saving=true);
    try{
      final domain=qs.map((q)=>DrivingExamQuestion(id:q.id,category:q.category,status:q.status,correctAnswer:q.correctAnswer,effectiveFrom:q.lawEffectiveFrom,effectiveTo:q.lawEffectiveTo)).toList();
      final result=const DrivingExamEngine().score(domain,answers);
      await widget.storage.saveHistory(DrivingExamHistoryRecord(id:'exam-${DateTime.now().microsecondsSinceEpoch}',category:widget.category,questionIds:qs.map((q)=>q.id).toList(),responses:Map.of(answers),correctCount:result.correctCount,total:result.total,completedAt:DateTime.now().toUtc()));
      await widget.storage.saveBestScore(widget.category, result.scorePercent.round());
      for(final a in result.answers){await widget.storage.recordAnswer(a.questionId,correct:a.correct);}
      if(!mounted)return;
      Navigator.pushReplacement(context,MaterialPageRoute(builder:(_)=>DrivingLicenseResultScreen(questions:qs,answers:Map.of(answers),result:result)));
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Không lưu được kết quả: $e')));}
    finally{if(mounted)setState(()=>saving=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(
    backgroundColor:_paper,appBar:AppBar(backgroundColor:_paper,title:Text('Thi thử ${_types[widget.category]}')),
    body:FutureBuilder<List<DrivingLicenseQuestion>>(future:questions,builder:(context,s){
      if(s.hasError)return _message('Không tải được câu hỏi.');
      if(!s.hasData)return const Center(child:CircularProgressIndicator(color:_wine));
      final qs=s.data!;if(qs.isEmpty)return _message('Chưa có câu hỏi cho hạng bằng này.');
      final q=qs[index];final selected=answers[q.id];
      return Column(children:[
        Padding(padding:const EdgeInsets.all(16),child:Column(children:[
          Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('Câu ${index+1}/${qs.length}',style:const TextStyle(fontWeight:FontWeight.w800)),Text('${answers.length}/${qs.length} đã trả lời',style:const TextStyle(color:_wine,fontWeight:FontWeight.w700))]),
          const SizedBox(height:8),LinearProgressIndicator(value:(index+1)/qs.length,color:_wine,backgroundColor:const Color(0xFFE9DEDA),minHeight:6)
        ])),
        Expanded(child:ListView(padding:const EdgeInsets.all(18),children:[
          Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(19),border:Border.all(color:const Color(0xFFEAE4E0))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(q.topic.replaceAll('_',' ').toUpperCase(),style:const TextStyle(color:_wine,fontSize:10,fontWeight:FontWeight.w800,letterSpacing:1)),
            const SizedBox(height:12),Text(q.questionVi,style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800,height:1.4)),
            const SizedBox(height:9),Text(q.questionJa,style:const TextStyle(fontSize:14,color:Color(0xFF6C625E),height:1.45))
          ])),
          const SizedBox(height:16),
          _answer('ĐÚNG','正しい',selected==true,()=>setState(()=>answers[q.id]=true)),
          _answer('SAI','誤り',selected==false,()=>setState(()=>answers[q.id]=false))
        ])),
        SafeArea(top:false,child:Padding(padding:const EdgeInsets.all(14),child:Row(children:[
          OutlinedButton(onPressed:index==0?null:()=>setState(()=>index--),child:const Text('Trước')),
          const Spacer(),
          if(index<qs.length-1)FilledButton(style:FilledButton.styleFrom(backgroundColor:_wine),onPressed:()=>setState(()=>index++),child:const Text('Câu tiếp'))
          else FilledButton(style:FilledButton.styleFrom(backgroundColor:_wine),onPressed:saving?null:()=>submit(qs),child:Text(saving?'Đang lưu...':'Nộp bài'))
        ])))
      ]);
    }),
  );
}

class DrivingLicenseResultScreen extends StatelessWidget{
  final List<DrivingLicenseQuestion> questions;final Map<String,bool> answers;final DrivingExamResult result;
  const DrivingLicenseResultScreen({super.key,required this.questions,required this.answers,required this.result});
  @override Widget build(BuildContext context)=>Scaffold(
    backgroundColor:_paper,appBar:AppBar(backgroundColor:_paper,title:const Text('Kết quả thi thử')),
    body:ListView(padding:const EdgeInsets.all(16),children:[
      Container(padding:const EdgeInsets.all(22),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(20),border:Border.all(color:const Color(0xFFEAE4E0))),child:Column(children:[
        Icon(result.passed?Icons.verified_rounded:Icons.menu_book_rounded,size:46,color:result.passed?Colors.green:_wine),
        const SizedBox(height:8),Text(result.passed?'Bạn đã đạt bài luyện tập!':'Cần ôn tập thêm nhé!',style:const TextStyle(fontSize:20,fontWeight:FontWeight.w900)),
        Text('${result.correctCount}/${result.total} câu đúng',style:const TextStyle(color:Color(0xFF625B57))),
        Text('${result.scorePercent.toStringAsFixed(0)}%',style:const TextStyle(fontSize:42,fontWeight:FontWeight.w900,color:_wine)),
        const Text('Ngưỡng luyện tập MINAMI: 90%',style:TextStyle(fontSize:11,color:Color(0xFF77716E)))
      ])),
      const SizedBox(height:16),_section('GIẢI THÍCH TỪNG CÂU'),
      ...questions.map((q){final ok=answers[q.id]==q.correctAnswer;return Card(elevation:0,color:Colors.white,child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Icon(ok?Icons.check_circle:Icons.cancel,color:ok?Colors.green:_wine,size:18),const SizedBox(width:7),Text(ok?'Chính xác':'Chưa chính xác',style:TextStyle(color:ok?Colors.green:_wine,fontWeight:FontWeight.w800))]),
        const SizedBox(height:7),Text(q.questionVi,style:const TextStyle(fontWeight:FontWeight.w700)),
        Text('Đáp án: ${q.correctAnswer?'ĐÚNG':'SAI'}',style:const TextStyle(color:_wine,fontWeight:FontWeight.w800)),
        Text(q.explanationVi,style:const TextStyle(fontSize:13,height:1.4))
      ])));}),
      FilledButton(style:FilledButton.styleFrom(backgroundColor:_wine),onPressed:()=>Navigator.popUntil(context,(r)=>r.isFirst),child:const Text('Về trang học bằng lái'))
    ]),
  );
}

class DrivingLicenseProgressScreen extends StatefulWidget{
  final DrivingLicenseStorageAdapter storage;const DrivingLicenseProgressScreen({super.key,required this.storage});
  @override State<DrivingLicenseProgressScreen> createState()=>_DrivingLicenseProgressScreenState();
}
class _DrivingLicenseProgressScreenState extends State<DrivingLicenseProgressScreen>{
  late Future<(List<DrivingExamHistoryRecord>,List<DrivingWrongQuestionRecord>,Map<String,int>)> data;
  @override void initState(){super.initState();data=load();}
  Future<(List<DrivingExamHistoryRecord>,List<DrivingWrongQuestionRecord>,Map<String,int>)> load()async{await widget.storage.migrate();return(await widget.storage.readHistory(),await widget.storage.readWrongQuestions(),await widget.storage.readBestScores());}
  @override Widget build(BuildContext context)=>Scaffold(
    backgroundColor:_paper,appBar:AppBar(backgroundColor:_paper,title:const Text('Tiến độ học tập')),
    body:FutureBuilder<(List<DrivingExamHistoryRecord>,List<DrivingWrongQuestionRecord>,Map<String,int>)>(future:data,builder:(context,s){
      if(s.hasError)return _message('Không đọc được lịch sử.');
      if(!s.hasData)return const Center(child:CircularProgressIndicator(color:_wine));
      final history=s.data!.$1.reversed.toList();final wrong=s.data!.$2.where((r)=>r.status=='active').toList();final best=s.data!.$3;
      return ListView(padding:const EdgeInsets.all(16),children:[
        Row(children:[Expanded(child:_stat('Lượt luyện tập','${history.length}',Icons.assignment_turned_in)),const SizedBox(width:8),Expanded(child:_stat('Câu cần ôn','${wrong.length}',Icons.replay))]),
        if(best.isNotEmpty) ...[
          const SizedBox(height:18),_section('ĐIỂM CAO NHẤT'),
          ...best.entries.map((entry)=>Card(elevation:0,child:ListTile(title:Text(_types[entry.key] ?? entry.key),trailing:Text('${entry.value}%',style:const TextStyle(color:_wine,fontWeight:FontWeight.w900,fontSize:18))))),
        ],
        const SizedBox(height:18),_section('CÂU HỎI CẦN ÔN LẠI'),
        if(wrong.isEmpty)const Text('Chưa có câu sai cần ôn.'),
        ...wrong.map((r)=>Card(elevation:0,child:ListTile(title:Text('Mã câu: ${r.questionId}'),subtitle:Text('Sai ${r.wrongCount} lần'),trailing:TextButton(onPressed:()async{await widget.storage.closeWrongQuestion(r.questionId);setState(()=>data=load());},child:const Text('Đã ôn'))))),
        const SizedBox(height:18),_section('LỊCH SỬ THI THỬ'),
        if(history.isEmpty)const Text('Lịch sử sẽ xuất hiện sau bài luyện tập đầu tiên.'),
        ...history.map((r)=>Card(elevation:0,child:ListTile(title:Text('${_types[r.category]} · ${r.correctCount}/${r.total} câu đúng'),subtitle:Text(r.completedAt.toLocal().toString()),trailing:Text('${(r.correctCount*100/(r.total==0?1:r.total)).toStringAsFixed(0)}%',style:const TextStyle(color:_wine,fontWeight:FontWeight.w900)))))
      ]);
    }),
  );
}

// Reuse the exact A8 Gasshuku campaign URL already published in the Japan-life lesson.
const String _a8DrivingSchoolUrl = 'https://px.a8.net/svt/ejp?a8mat=45K45A+DXB04Y+2C9M+62ENL';

class DrivingSchoolFinderScreen extends StatefulWidget {
  const DrivingSchoolFinderScreen({super.key});
  @override
  State<DrivingSchoolFinderScreen> createState() => _DrivingSchoolFinderScreenState();
}

class _DrivingSchoolFinderScreenState extends State<DrivingSchoolFinderScreen> {
  String prefecture = '東京都';
  final city = TextEditingController();
  bool locating = false;
  bool openingAffiliate = false;
  String? message;

  bool get _hasValidA8Link {
    final raw = _a8DrivingSchoolUrl.trim();
    if (raw.isEmpty) return false;
    final uri = Uri.tryParse(raw);
    return uri != null &&
        uri.scheme == 'https' &&
        uri.host == 'px.a8.net' &&
        uri.path.startsWith('/svt/ejp') &&
        uri.queryParameters.containsKey('a8mat');
  }

  @override
  void dispose() {
    city.dispose();
    super.dispose();
  }

  Future<void> _openMap(String query) async {
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': query,
    });
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không mở được bản đồ.')),
      );
    }
  }

  Future<void> _searchManual() async {
    final area = '${prefecture} ${city.text.trim()}'.trim();
    final query = '${area} 自動車教習所 合宿免許';
    setState(() {
      message = 'Đã tạo tìm kiếm theo khu vực bạn chọn. Bạn có thể mở bản đồ hoặc tiếp tục đến trang đăng ký A8.';
    });
    await _openMap(query);
  }

  Future<void> _searchNearby() async {
    setState(() {
      locating = true;
      message = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        setState(() => message = 'Vị trí đang tắt. Bạn có thể chọn khu vực thủ công.');
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        setState(() => message = 'Bạn chưa cấp quyền vị trí. Chọn tỉnh/thành thủ công để tiếp tục.');
        return;
      }
      final position = await Geolocator.getCurrentPosition();
      final query = '自動車教習所 合宿免許 near ${position.latitude},${position.longitude}';
      setState(() {
        message = 'Đã xác định vị trí. Danh sách trường gần bạn đang được mở trên bản đồ; đăng ký khóa học vẫn đi qua link A8 bên dưới.';
      });
      await _openMap(query);
    } catch (_) {
      setState(() => message = 'Không lấy được vị trí. Bạn có thể chọn khu vực thủ công.');
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  Future<void> _openA8() async {
    if (!_hasValidA8Link || openingAffiliate) return;
    setState(() => openingAffiliate = true);
    try {
      // Launch the exact A8 URL as configured. Do not rebuild, append parameters,
      // proxy, or replace the tracking URL.
      final opened = await launchUrl(
        Uri.parse(_a8DrivingSchoolUrl),
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Không mở được trang đăng ký A8.')),
        );
      }
    } finally {
      if (mounted) setState(() => openingAffiliate = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _paper,
        appBar: AppBar(
          backgroundColor: _paper,
          title: const Text('Tìm trường lái xe'),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(23),
                gradient: const LinearGradient(
                  colors: [Color(0xFF293D43), Color(0xFF405C60), Color(0xFF6B4248)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: const [
                  BoxShadow(color: Color(0x22293D43), blurRadius: 17, offset: Offset(0, 7)),
                ],
              ),
              child: Stack(
                children: [
                  const Positioned(
                    right: -6,
                    top: 2,
                    child: Icon(Icons.location_on_rounded, color: Color(0x22FFFFFF), size: 108),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .14), borderRadius: BorderRadius.circular(30)),
                        child: const Text('MINAMI SCHOOL FINDER', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Tìm trường lái xe\\ngay gần bạn',
                        style: TextStyle(color: Colors.white, fontSize: 24, height: 1.18, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Tìm trường 通学 hoặc khóa nội trú 合宿免許. Chọn vị trí hiện tại hoặc tự chọn tỉnh/thành — bạn luôn chủ động quyết định.',
                        style: TextStyle(color: Colors.white70, height: 1.45, fontSize: 13),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          _heroTag(Icons.my_location_rounded, 'GPS tùy chọn'),
                          _heroTag(Icons.map_outlined, 'Chọn khu vực'),
                          _heroTag(Icons.verified_user_outlined, 'Đăng ký qua A8'),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _wine,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
                onPressed: locating ? null : _searchNearby,
                icon: locating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.my_location),
                label: Text(locating ? 'Đang xác định vị trí...' : 'Tìm trường gần vị trí hiện tại'),
              ),
            ),
            if (message != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(message!, style: const TextStyle(color: _wine, fontSize: 12, height: 1.4)),
              ),
            const SizedBox(height: 20),
            _section('HOẶC CHỌN KHU VỰC THỦ CÔNG'),
            DropdownButtonFormField<String>(
              value: prefecture,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Tỉnh / thành phố',
                border: OutlineInputBorder(),
              ),
              items: _prefectures
                  .map((value) => DropdownMenuItem(value: value, child: Text(value)))
                  .toList(),
              onChanged: (value) {
                if (value != null) setState(() => prefecture = value);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: city,
              decoration: const InputDecoration(
                labelText: 'Thành phố / khu vực (không bắt buộc)',
                hintText: 'Ví dụ: Shinjuku, Kagoshima...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _searchManual,
              icon: const Icon(Icons.search),
              label: const Text('Tìm trường theo khu vực'),
            ),
            const SizedBox(height: 20),
            _section('ĐĂNG KÝ KHÓA HỌC QUA A8'),
            Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFFFBFB), Color(0xFFF7EEEE)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFEAD5D6)),
                boxShadow: const [
                  BoxShadow(color: Color(0x10963D43), blurRadius: 12, offset: Offset(0, 4)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.verified_outlined, color: _wine),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Giữ nguyên đường dẫn affiliate A8',
                          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Sau khi tham khảo trường gần bạn, hãy tiếp tục đến trang chương trình để xem khóa học và đăng ký. MINAMI không thu form hay chuyển bạn sang đăng ký ngoài A8.',
                    style: TextStyle(fontSize: 13, height: 1.45, color: Color(0xFF625B57)),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _hasValidA8Link && !openingAffiliate ? _openA8 : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: _wine,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      icon: const Icon(Icons.open_in_new_rounded),
                      label: Text(openingAffiliate ? 'Đang mở A8...' : 'Xem khóa học / đăng ký qua A8'),
                    ),
                  ),
                  if (!_hasValidA8Link)
                    const Padding(
                      padding: EdgeInsets.only(top: 9),
                      child: Text(
                        'Liên kết này dùng đúng mã tracking A8 trong bài học 合宿免許 của mục Cuộc sống Nhật Bản.',
                        style: TextStyle(fontSize: 11, height: 1.4, color: Color(0xFF8A4B37)),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            _section('LOẠI HÌNH ĐÀO TẠO'),
            _lesson(Icons.apartment, '通学免許 · Học tại trường gần nhà', 'Học theo lịch tại địa phương.'),
            _lesson(Icons.hotel, '合宿免許 · Học nội trú tập trung', 'Kiểm tra lịch học, chi phí, chỗ ở và điều kiện hủy.'),
            const SizedBox(height: 12),
            const Text(
              'MINAMI không xác nhận hay bảo chứng chất lượng trường nào. Danh sách địa điểm được mở qua Google Maps. Nút đăng ký sử dụng nguyên URL tracking A8 trong bài học 合宿免許 của mục Cuộc sống Nhật Bản.',
              style: TextStyle(fontSize: 11, color: Color(0xFF77716E), height: 1.5),
            ),
          ],
        ),
      );
}

Widget _card(String title, String subtitle, String foot, IconData icon, VoidCallback onTap) {
  return Card(
    elevation: 0,
    color: Colors.white,
    margin: const EdgeInsets.only(bottom: 11),
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(19),
      side: const BorderSide(color: Color(0xFFECE5E1)),
    ),
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFFFF2F1), Color(0xFFF3E4E2)],
                ),
                borderRadius: BorderRadius.circular(17),
              ),
              child: Icon(icon, color: _wine, size: 28),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF302A29))),
                  const SizedBox(height: 4),
                  Text(subtitle, style: const TextStyle(fontSize: 12, height: 1.35, color: Color(0xFF716966))),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(color: const Color(0xFFF8F1EF), borderRadius: BorderRadius.circular(30)),
                    child: Text(foot, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _wine)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 5),
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(color: const Color(0xFFF8F5F3), borderRadius: BorderRadius.circular(30)),
              child: const Icon(Icons.arrow_forward_rounded, size: 17, color: _wine),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _heroTag(IconData icon, String label) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
  decoration: BoxDecoration(
    color: Colors.white.withValues(alpha: .13),
    borderRadius: BorderRadius.circular(30),
    border: Border.all(color: Colors.white.withValues(alpha: .16)),
  ),
  child: Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 13, color: Colors.white),
      const SizedBox(width: 5),
      Text(label, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
    ],
  ),
);

Widget _lesson(IconData icon,String title,String subtitle) {
  final detail = switch(title) {
    'Người đi bộ và giao lộ' => 'Người lái xe phải nhường người đi bộ đang sang đường hoặc có ý định sang tại vạch qua đường. Giảm tốc và kiểm tra cả hai phía trước khi rẽ.',
    'Tốc độ và khoảng cách' => 'Luôn tuân thủ biển giới hạn tốc độ. Từ 01/09/2026, một số đường sinh hoạt không có vạch tim đường, làn xe hoặc phân tách hai chiều bằng kết cấu có tốc độ pháp định 30 km/h. Nếu có biển tốc độ riêng thì theo biển báo.',
    'Xe máy và 原付' => 'Xe hai bánh trên 50cc đến 125cc chỉ thuộc nhóm 新基準原付 khi công suất tối đa không quá 4.0kW. Không suy luận chỉ từ dung tích xi-lanh; quy tắc 一般原付 vẫn áp dụng.',
    'Đi qua bên cạnh xe đạp' => 'Từ 01/04/2026, khi xe cơ giới đi qua bên phải xe đạp mà không đủ khoảng cách, xe cơ giới phải chạy ở tốc độ an toàn tương ứng; xe đạp phải đi sát trái trong phạm vi có thể. Khoảng 1 mét là mốc tham khảo an toàn, không phải quy tắc cứng cho mọi tình huống.',
    'Lái xe ban đêm, thời tiết xấu' => 'Điều chỉnh tốc độ theo tầm nhìn và mặt đường. Dùng đèn chiếu xa khi phù hợp, chuyển sang đèn chiếu gần để không gây chói mắt cho xe đối diện hoặc xe phía trước.',
    _ => 'Khi xảy ra tai nạn: dừng xe ở nơi an toàn, cứu giúp người bị nạn, gọi cảnh sát 110 và cấp cứu/cứu hỏa 119 khi cần. Không rời khỏi hiện trường.',
  };
  return ExpansionTile(
    leading: CircleAvatar(backgroundColor:const Color(0xFFF4E8E8),child:Icon(icon,color:_wine)),
    title:Text(title,style:const TextStyle(fontWeight:FontWeight.w700,fontSize:14)),
    subtitle:Text(subtitle,style:const TextStyle(fontSize:12)),
    children:[Padding(padding:const EdgeInsets.fromLTRB(16,0,16,14),child:Text(detail,style:const TextStyle(fontSize:13,height:1.5,color:Color(0xFF554D49))))],
  );
}
Widget _section(String text)=>Padding(padding:const EdgeInsets.only(bottom:9),child:Text(text,style:const TextStyle(fontSize:12,letterSpacing:1,fontWeight:FontWeight.w800,color:Color(0xFF77716E))));
Widget _answer(String label,String jp,bool selected,VoidCallback tap)=>Card(elevation:0,color:selected?const Color(0xFFF8EDEE):Colors.white,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(15),side:BorderSide(color:selected?_wine:const Color(0xFFEAE4E0),width:selected?1.5:1)),child:ListTile(onTap:tap,leading:Icon(selected?Icons.radio_button_checked:Icons.radio_button_off,color:selected?_wine:Colors.grey),title:Text(label,style:TextStyle(fontWeight:FontWeight.w900,color:selected?_wine:Colors.black87)),subtitle:Text(jp)));
Widget _stat(String title,String value,IconData icon)=>Container(padding:const EdgeInsets.all(15),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(15),border:Border.all(color:const Color(0xFFEAE4E0))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(icon,color:_wine),const SizedBox(height:8),Text(value,style:const TextStyle(fontSize:25,fontWeight:FontWeight.w900)),Text(title,style:const TextStyle(fontSize:11,color:Color(0xFF77716E)))]));
Widget _message(String text)=>Center(child:Padding(padding:const EdgeInsets.all(24),child:Text(text,textAlign:TextAlign.center)));
