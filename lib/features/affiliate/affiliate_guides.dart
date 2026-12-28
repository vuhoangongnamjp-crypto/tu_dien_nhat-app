import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

const String minamiDrivingA8Url='https://px.a8.net/svt/ejp?a8mat=45K45A+DXB04Y+2C9M+62ENL';
const String minamiRakutenA8Url='https://px.a8.net/svt/ejp?a8mat=4B3R35+54KEB6+5W58+5YZ75';

class _PartnerSchool {
  final String prefecture,name,region,url;
  const _PartnerSchool(this.prefecture,this.name,this.region,this.url);
}
// School pages supplied by the user from the provider's public directory.
// Registration CTA remains the exact MINAMI A8 tracking URL below.
const _schools=< _PartnerSchool>[
_PartnerSchool('岩手県','陸前高田ドライビングスクール','東北','https://www.drivers-license.jp/school/rikuzentakata/'),
_PartnerSchool('岩手県','遠野ドライビングスクール','東北','https://www.drivers-license.jp/school/tono/'),
_PartnerSchool('岩手県','平泉ドライビングスクール','東北','https://www.drivers-license.jp/school/hiraizumi/'),
_PartnerSchool('山形県','山形最上ドライビングスクール','東北','https://www.drivers-license.jp/school/mogami/'),
_PartnerSchool('山形県','マツキドライビングスクール村山校','東北','https://www.drivers-license.jp/school/matsuki_murayama/'),
_PartnerSchool('山形県','マツキドライビングスクール 米沢松岬校','東北','https://www.drivers-license.jp/school/matsuki_yonezawa/'),
_PartnerSchool('山形県','マツキドライビングスクール太陽校','東北','https://www.drivers-license.jp/school/matsuki_taiyo/'),
_PartnerSchool('山形県','マツキドライビングスクール さくらんぼ校','東北','https://www.drivers-license.jp/school/matsuki_sakuranbo/'),
_PartnerSchool('山形県','マツキドライビングスクール長井校','東北','https://www.drivers-license.jp/school/matsuki_nagai/'),
_PartnerSchool('秋田県','能代モータースクール','東北','https://www.drivers-license.jp/school/akita_noshiro/'),
_PartnerSchool('秋田県','第二北部自動車学校','東北','https://www.drivers-license.jp/school/akita_nihoku/'),
_PartnerSchool('秋田県','秋田北部自動車学校','東北','https://www.drivers-license.jp/school/akita_hokubu/'),
_PartnerSchool('福島県','湯本自動車学校','東北','https://www.drivers-license.jp/school/yumoto/'),
_PartnerSchool('福島県','南湖自動車学校','東北','https://www.drivers-license.jp/school/nanko/'),
_PartnerSchool('茨城県','大宮自動車教習所','関東','https://www.drivers-license.jp/school/omiya/'),
_PartnerSchool('茨城県','友部自動車学校','関東','https://www.drivers-license.jp/school/tomobe/'),
_PartnerSchool('千葉県','海上（うなかみ）中央自動車教習所','関東','https://www.drivers-license.jp/school/unakami/'),
_PartnerSchool('埼玉県','かごはら自動車学校','関東','https://www.drivers-license.jp/school/kagohara/'),
_PartnerSchool('栃木県','那須自動車学校','関東','https://www.drivers-license.jp/school/nasu/'),
_PartnerSchool('栃木県','さくら那須モータースクール','関東','https://www.drivers-license.jp/school/sakuranasu/'),
_PartnerSchool('栃木県','宇都宮岡本台自動車学校','関東','https://www.drivers-license.jp/school/okamotodai/'),
_PartnerSchool('山梨県','都留自動車教習所','甲信越','https://www.drivers-license.jp/school/tsuru/'),
_PartnerSchool('山梨県','上野原自動車教習所','甲信越','https://www.drivers-license.jp/school/uenohara/'),
_PartnerSchool('新潟県','マツキドライビングスクール新潟西しばた校','甲信越','https://www.drivers-license.jp/school/nishishibata/'),
_PartnerSchool('新潟県','水原自動車学校','甲信越','https://www.drivers-license.jp/school/suibara/'),
_PartnerSchool('新潟県','白根中央自動車学校','甲信越','https://www.drivers-license.jp/school/shirone/'),
_PartnerSchool('新潟県','新潟関屋自動車学校','甲信越','https://www.drivers-license.jp/school/sekiya/'),
_PartnerSchool('新潟県','田上自動車学校','甲信越','https://www.drivers-license.jp/school/tagami/'),
_PartnerSchool('長野県','南信州天竜自動車学校','甲信越','https://www.drivers-license.jp/school/tenryu/'),
_PartnerSchool('新潟県','つばめ中央自動車学校','甲信越','https://www.drivers-license.jp/school/tsubame/'),
_PartnerSchool('新潟県','東新潟自動車学校','甲信越','https://www.drivers-license.jp/school/higashi_niigata/'),
_PartnerSchool('福井県','敦賀自動車学校','北陸','https://www.drivers-license.jp/school/tsuruga/'),
_PartnerSchool('福井県','小浜自動車学校','北陸','https://www.drivers-license.jp/school/obama/'),
_PartnerSchool('石川県','こまつ自動車学校','北陸','https://www.drivers-license.jp/school/komatsu/'),
_PartnerSchool('長野県','MAXドライビングスクール千曲','北陸','https://www.drivers-license.jp/school/maxchikuma/'),
_PartnerSchool('静岡県','すその中央自動車学校','東海','https://www.drivers-license.jp/school/susochu/'),
_PartnerSchool('静岡県','静岡県セイブ自動車学校','東海','https://www.drivers-license.jp/school/sizuokaken_seibu/'),
_PartnerSchool('静岡県','掛川自動車学校','東海','https://www.drivers-license.jp/school/kakegawa/'),
_PartnerSchool('和歌山県','マジオドライバーズスクール和歌山校','関西','https://www.drivers-license.jp/school/magio_wakayama/'),
_PartnerSchool('鳥取県','山陰中央自動車学校','中国','https://www.drivers-license.jp/school/sanin_chuou/'),
_PartnerSchool('鳥取県','鳥取県東部自動車学校','中国','https://www.drivers-license.jp/school/tottori_tobu/'),
_PartnerSchool('島根県','安来ドライビングスクール','中国','https://www.drivers-license.jp/school/yasugi/'),
_PartnerSchool('島根県','松江・島根自動車学校','中国','https://www.drivers-license.jp/school/matsueshimane/'),
_PartnerSchool('広島県','備南自動車学校','中国','https://www.drivers-license.jp/school/binan/'),
_PartnerSchool('香川県','観音寺自動車学校EAST','四国','https://www.drivers-license.jp/school/kanonji/'),
_PartnerSchool('香川県','観音寺自動車学校WEST','四国','https://www.drivers-license.jp/school/kanonjiwest/'),
_PartnerSchool('高知県','宿毛（すくも）自動車学校','四国','https://www.drivers-license.jp/school/sukumo/'),
_PartnerSchool('熊本県','中球磨モータースクール','九州','https://www.drivers-license.jp/school/nakakuma/'),
_PartnerSchool('熊本県','人吉自動車学校','九州','https://www.drivers-license.jp/school/hitoyoshi/'),
_PartnerSchool('長崎県','共立自動車学校・江迎','九州','https://www.drivers-license.jp/school/kyoritsu_emukae/'),
_PartnerSchool('長崎県','共立自動車学校・大野','九州','https://www.drivers-license.jp/school/kyoritsu_ono/'),
_PartnerSchool('長崎県','共立自動車学校・日野','九州','https://www.drivers-license.jp/school/kyoritsu_hino/'),
];
const _regions=['すべて','東北','関東','甲信越','北陸','東海','関西','中国','四国','九州'];

class A8DrivingSchoolGuideScreen extends StatefulWidget {
 const A8DrivingSchoolGuideScreen({super.key});
 @override State<A8DrivingSchoolGuideScreen> createState()=>_A8DrivingSchoolGuideScreenState();
}
class _A8DrivingSchoolGuideScreenState extends State<A8DrivingSchoolGuideScreen>{
 String region='すべて'; bool locating=false; String? notice; Position? currentPosition;
 List<_PartnerSchool> get visible=>_schools.where((s)=>region=='すべて'||s.region==region).toList();
 String _regionFor(Position p){
  final a=p.latitude,o=p.longitude;
  if(a>=30&&a<=35&&o>=128&&o<=132.5)return '九州';
  if(a>=32&&a<=35&&o>=132&&o<=135)return '四国';
  if(a>=33&&a<=36&&o>=130&&o<=135)return '中国';
  if(a>=33&&a<=36.5&&o>=135&&o<=138)return '関西';
  if(a>=36.5&&a<=39&&o>=137&&o<=140)return '甲信越';
  if(a>=35&&a<=38.5&&o>=135.5&&o<=138.5)return '北陸';
  if(a>=35&&a<=37.5&&o>=139.3&&o<=141.5)return '関東';
  if(a>=33.5&&a<=36.5&&o>=136&&o<139.3)return '東海';
  if(a>=37&&a<=42&&o>=139&&o<=142.5)return '東北';
  return 'すべて';
 }
 Future<void> useLocation()async{
  setState(()=>locating=true);
  try{
   if(!await Geolocator.isLocationServiceEnabled()){setState(()=>notice='Vị trí đang tắt. Bạn có thể chọn vùng thủ công.');return;}
   var perm=await Geolocator.checkPermission();
   if(perm==LocationPermission.denied)perm=await Geolocator.requestPermission();
   if(perm==LocationPermission.denied||perm==LocationPermission.deniedForever){setState(()=>notice='Bạn chưa cấp quyền vị trí. Hãy chọn vùng thủ công.');return;}
   final p=await Geolocator.getCurrentPosition(), detected=_regionFor(p);
   setState(() { currentPosition=p; region=detected; notice=detected=='すべて'?'Đã lấy vị trí nhưng chưa phân loại được vùng đối tác; đang hiển thị tất cả trường.':'Đã nhận vị trí. Đang lọc trường được nhà cung cấp liệt kê ở vùng $detected. Đây là lọc vùng gần đúng, không phải khoảng cách chính xác tới từng trường.'; });
  }catch(_){setState(()=>notice='Không lấy được vị trí. Bạn có thể chọn vùng thủ công.');}
  finally{if(mounted)setState(()=>locating=false);}
 }
 Future<void> openMap()async{
  final q=visible.map((s)=>s.name).join(' OR ');
  final ok=await launchUrl(Uri.https('www.google.com','/maps/search/',{'api':'1','query':q}),mode:LaunchMode.externalApplication);
  if(!ok&&mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Không mở được bản đồ.')));
 }
 Future<void> openSchool(_PartnerSchool school) async {
  final destination = '${school.name}, ${school.prefecture}, Japan';
  final origin = currentPosition == null
      ? null
      : '${currentPosition!.latitude},${currentPosition!.longitude}';
  final uri = origin == null
      ? Uri.https('www.google.com','/maps/search/',{'api':'1','query':destination})
      : Uri.https('www.google.com','/maps/dir/',{
          'api':'1','origin':origin,'destination':destination,'travelmode':'transit'
        });
  final ok=await launchUrl(uri,mode:LaunchMode.externalApplication);
  if(!ok&&mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Không mở được chỉ đường.')));
 }
 Future<void> openA8()async{
  final u=Uri.parse(minamiDrivingA8Url);
  if(u.host!='px.a8.net'||!u.queryParameters.containsKey('a8mat'))return;
  final ok=await launchUrl(u,mode:LaunchMode.externalApplication);
  if(!ok&&mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Không mở được trang A8.')));
 }
 @override Widget build(BuildContext context){
  final grouped=<String,List<_PartnerSchool>>{};
  for(final s in visible){grouped.putIfAbsent(s.prefecture,()=>[]).add(s);}
  return Scaffold(backgroundColor:const Color(0xFFFAF8F6),appBar:AppBar(title:const Text('Danh sách trường của đối tác')),body:ListView(padding:const EdgeInsets.all(16),children:[
   Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(borderRadius:BorderRadius.circular(22),gradient:const LinearGradient(colors:[Color(0xFF243B53),Color(0xFF405C60),Color(0xFF963D43)])),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text('MINAMI × 合宿免許',style:TextStyle(color:Colors.white70,fontWeight:FontWeight.w800,letterSpacing:1)),SizedBox(height:12),
    Text('Tìm trường nội trú trong danh sách đối tác',style:TextStyle(color:Colors.white,fontSize:23,height:1.2,fontWeight:FontWeight.w900)),SizedBox(height:8),
    Text('Chỉ hiển thị các trường thuộc danh sách công khai của 合宿免許受付センター. Bạn có thể lọc theo vùng hoặc dùng GPS.',style:TextStyle(color:Colors.white,height:1.45,fontSize:13)),
   ])),
   const SizedBox(height:14),
   FilledButton.icon(onPressed:locating?null:useLocation,icon:locating?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.my_location_rounded),label:Text(locating?'Đang xác định vị trí...':'Dùng vị trí hiện tại để lọc vùng'),style:FilledButton.styleFrom(backgroundColor:const Color(0xFF243B53),padding:const EdgeInsets.symmetric(vertical:13))),
   const SizedBox(height:10),
   DropdownButtonFormField<String>(initialValue:region,decoration:const InputDecoration(labelText:'Hoặc chọn vùng muốn tìm',border:OutlineInputBorder(),filled:true,fillColor:Colors.white),items:_regions.map((r)=>DropdownMenuItem(value:r,child:Text(r=='すべて'?'Tất cả vùng':r))).toList(),onChanged:(v){if(v!=null)setState(()=>region=v);}),
   const Padding(padding:EdgeInsets.only(top:10),child:Text('52 trường trong danh sách của nhà cung cấp',style:TextStyle(fontSize:12,fontWeight:FontWeight.w700,color:Color(0xFF475569)))),
   if(notice!=null)Padding(padding:const EdgeInsets.only(top:10),child:Container(padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:const Color(0xFFEFF6FF),borderRadius:BorderRadius.circular(12)),child:Text(notice!,style:const TextStyle(fontSize:12.5,height:1.45)))),
   const SizedBox(height:14),
   Row(children:[Expanded(child:Text('${visible.length} trường trong danh sách của nhà cung cấp',style:const TextStyle(fontWeight:FontWeight.w800))),TextButton.icon(onPressed:openMap,icon:const Icon(Icons.map_outlined,size:18),label:const Text('Xem bản đồ'))]),
   ...grouped.entries.map((e)=>Card(color:Colors.white,elevation:0,margin:const EdgeInsets.only(bottom:9),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14)),child:ExpansionTile(key:PageStorageKey<String>('$region-${e.key}'),initiallyExpanded:region!='すべて',leading:const Icon(Icons.school_rounded,color:Color(0xFF963D43)),title:Text(e.key,style:const TextStyle(fontWeight:FontWeight.w800)),subtitle:Text('${e.value.length} trường đối tác'),children:e.value.map((s)=>ListTile(dense:true,title:Text(s.name,style:const TextStyle(fontSize:13,fontWeight:FontWeight.w600)),subtitle:Text('${s.prefecture} • Xem thông tin trường'),onTap:()=>launchUrl(Uri.parse(s.url),mode:LaunchMode.externalApplication),trailing:IconButton(tooltip:'Chỉ đường tới trường đối tác',onPressed:()=>openSchool(s),icon:const Icon(Icons.directions_rounded,color:Color(0xFF27845A),size:22)))).toList()))),
   const SizedBox(height:8),
   Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:const Color(0xFFFFF7ED),borderRadius:BorderRadius.circular(14),border:Border.all(color:const Color(0xFFF3D5B5))),child:const Text('GPS chỉ lọc vùng địa lý gần đúng, không tính khoảng cách tới từng trường. Bản đồ là công cụ tham khảo; hãy đối chiếu tên trường trong danh sách đối tác. Giá, ngày nhập học, chỗ trống và điều kiện có thể thay đổi.',style:TextStyle(fontSize:12,height:1.5,color:Color(0xFF7C2D12)))),
   const SizedBox(height:12),
   FilledButton.icon(onPressed:openA8,icon:const Icon(Icons.open_in_new_rounded),label:const Text('Xem khóa học & đăng ký qua A8'),style:FilledButton.styleFrom(backgroundColor:const Color(0xFF963D43),padding:const EdgeInsets.symmetric(vertical:15))),
   const SizedBox(height:8),
   const Text('Nút đăng ký luôn mở đúng liên kết A8 của MINAMI để giữ mã theo dõi. Không đăng ký qua biểu mẫu ngoài liên kết này.',textAlign:TextAlign.center,style:TextStyle(fontSize:11.5,height:1.45,color:Color(0xFF625B57))),
  ]));
 }
}

class RakutenSimGuideScreen extends StatelessWidget{
 const RakutenSimGuideScreen({super.key});
 Future<void> _open(BuildContext context)async{
  final ok=await launchUrl(Uri.parse(minamiRakutenA8Url),mode:LaunchMode.externalApplication);
  if(!ok&&context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Không mở được trang đăng ký SIM.')));
 }
 Future<void> _official(String url)async{await launchUrl(Uri.parse(url),mode:LaunchMode.externalApplication);}
 Widget _step(String n,String title,String detail,IconData icon)=>Card(elevation:0,color:Colors.white,margin:const EdgeInsets.only(bottom:10),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14)),child:Padding(padding:const EdgeInsets.all(14),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
  CircleAvatar(radius:17,backgroundColor:const Color(0xFFEFF6FF),child:Text(n,style:const TextStyle(fontWeight:FontWeight.w900,color:Color(0xFF1D4ED8)))),const SizedBox(width:12),
  Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:const TextStyle(fontWeight:FontWeight.w800,fontSize:14)),const SizedBox(height:5),Text(detail,style:const TextStyle(fontSize:12.5,height:1.5,color:Color(0xFF4B5563)))])),Icon(icon,color:const Color(0xFF1D4ED8),size:22),
 ])));
 @override Widget build(BuildContext context)=>Scaffold(backgroundColor:const Color(0xFFF8FAFC),appBar:AppBar(title:const Text('Hướng dẫn đăng ký SIM Rakuten')),body:ListView(padding:const EdgeInsets.all(16),children:[
  Container(padding:const EdgeInsets.all(20),decoration:BoxDecoration(borderRadius:BorderRadius.circular(20),gradient:const LinearGradient(colors:[Color(0xFF172554),Color(0xFF1D4ED8)])),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   Text('SIM / eSIM • HƯỚNG DẪN TIẾNG VIỆT',style:TextStyle(color:Color(0xFFBFDBFE),fontWeight:FontWeight.w800,fontSize:11,letterSpacing:.8)),SizedBox(height:10),
   Text('Tự đăng ký SIM tại Nhật, dễ hiểu từng bước',style:TextStyle(color:Colors.white,fontSize:23,height:1.2,fontWeight:FontWeight.w900)),SizedBox(height:8),
   Text('Chuẩn bị giấy tờ trước để hạn chế nhập sai thông tin và bị gián đoạn khi xác minh.',style:TextStyle(color:Colors.white,height:1.45,fontSize:13)),
  ])),
  const SizedBox(height:16),const Text('1. Chuẩn bị trước khi đăng ký',style:TextStyle(fontWeight:FontWeight.w900,fontSize:17)),const SizedBox(height:9),
  _step('1','Giấy tờ xác minh danh tính','Người nước ngoài thường dùng 在留カード (thẻ cư trú) hoặc 特別永住者証明書. Giấy tờ cần còn hạn, có ảnh và địa chỉ; thông tin đăng ký phải khớp. Nếu thẻ ghi tên cả Kanji và chữ Latin, hướng dẫn chính thức yêu cầu nhập tên bằng chữ Latin.',Icons.badge_outlined),
  _step('2','Tài khoản Rakuten','Chuẩn bị Rakuten ID và mật khẩu. Kiểm tra họ tên, ngày sinh, địa chỉ trong tài khoản có trùng với giấy tờ và địa chỉ hiện tại hay không.',Icons.account_circle_outlined),
  _step('3','Phương thức thanh toán','Chuẩn bị thẻ tín dụng hoặc thông tin tài khoản ngân hàng được nhà cung cấp chấp nhận để thanh toán cước hàng tháng.',Icons.credit_card_outlined),
  _step('4','Kiểm tra điện thoại','Kiểm tra máy có hỗ trợ Rakuten Mobile và eSIM hay không. Nếu chưa chắc, chọn SIM vật lý (SIMカード) và kiểm tra khả năng tương thích trước khi đặt.',Icons.phone_iphone_rounded),
  const SizedBox(height:8),const Text('2. Các bước điền đơn',style:TextStyle(fontWeight:FontWeight.w900,fontSize:17)),const SizedBox(height:9),
  _step('1','Chọn loại SIM','eSIM: SIM tích hợp trong máy, không chờ giao thẻ; cần máy tương thích. SIMカード: thẻ SIM vật lý được gửi tới địa chỉ đăng ký.',Icons.sim_card_outlined),
  _step('2','Chọn loại hợp đồng','新規契約 = đăng ký số điện thoại mới. 他社から乗り換え (MNP) = chuyển mạng và giữ số cũ; làm theo hướng dẫn chuyển mạng của nhà mạng hiện tại.',Icons.swap_horiz_rounded),
  _step('3','Nhập thông tin cá nhân','氏名 = họ tên; 生年月日 = ngày sinh; 住所 = địa chỉ; 連絡先 = thông tin liên lạc. Nhập theo giấy tờ, chú ý mã bưu điện, số nhà và cách viết tên.',Icons.edit_note_rounded),
  _step('4','Xác minh danh tính','Làm theo phương thức xác minh hiển thị. Với eKYC bằng thẻ cư trú có thể cần điện thoại đọc chip IC và ứng dụng Rakuten Link. Nếu địa chỉ trong chip IC khác địa chỉ trên thẻ, xác minh bằng điện thoại có thể không dùng được; hãy hỏi cửa hàng Rakuten.',Icons.verified_user_outlined),
  _step('5','Kiểm tra và gửi đơn','Kiểm tra gói cước, phí, số điện thoại, địa chỉ nhận SIM và thanh toán. Chỉ bấm 申し込む (đăng ký) khi thông tin chính xác. Theo dõi đơn trong my 楽天モバイル.',Icons.check_circle_outline_rounded),
  const SizedBox(height:8),
  Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:const Color(0xFFFFF7ED),borderRadius:BorderRadius.circular(14),border:Border.all(color:const Color(0xFFF3D5B5))),child:const Text('Điều kiện giấy tờ, cách xác minh, giá và khuyến mãi có thể thay đổi. Nếu địa chỉ trên thẻ cư trú không khớp dữ liệu chip IC hoặc hồ sơ không được xác minh, hãy kiểm tra hướng dẫn chính thức hoặc đến cửa hàng. MINAMI không thu thập giấy tờ hay thông tin thanh toán của bạn.',style:TextStyle(fontSize:12,height:1.5,color:Color(0xFF7C2D12)))),
  const SizedBox(height:14),const Text('3. Tài liệu chính thức của Rakuten',style:TextStyle(fontWeight:FontWeight.w900,fontSize:17)),
  ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.open_in_new,color:Color(0xFF1D4ED8)),title:const Text('Hướng dẫn đăng ký online'),subtitle:const Text('Các bước đăng ký, xác minh và nhận SIM'),onTap:()=>_official('https://network.mobile.rakuten.co.jp/guide/procedure/online-application/')),
  ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.open_in_new,color:Color(0xFF1D4ED8)),title:const Text('Giấy tờ xác minh dành cho người nước ngoài'),subtitle:const Text('在留カード / 特別永住者証明書'),onTap:()=>_official('https://network.mobile.rakuten.co.jp/guide/verify/')),
  ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.open_in_new,color:Color(0xFF1D4ED8)),title:const Text('Hướng dẫn eSIM'),subtitle:const Text('Điều kiện thiết bị và cách kích hoạt'),onTap:()=>_official('https://network.mobile.rakuten.co.jp/product/sim/esim/')),
  const SizedBox(height:14),const Text('4. Hướng dẫn liên quan',style:TextStyle(fontWeight:FontWeight.w900,fontSize:17)),
  ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.flight_land_rounded,color:Color(0xFF1D4ED8)),title:const Text('SIM cho người mới sang Nhật'),subtitle:const Text('Chuẩn bị thẻ cư trú, điện thoại và phương thức thanh toán'),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const RakutenNewArrivalGuideScreen()))),
  ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.swap_horiz_rounded,color:Color(0xFF1D4ED8)),title:const Text('Chuyển mạng giữ số MNP'),subtitle:const Text('Đổi nhà mạng mà vẫn giữ số điện thoại đang dùng'),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const RakutenMnpGuideScreen()))),
  const SizedBox(height:8),
  FilledButton.icon(onPressed:()=>_open(context),icon:const Icon(Icons.open_in_new_rounded),label:const Text('Xem gói và đăng ký SIM qua liên kết MINAMI'),style:FilledButton.styleFrom(backgroundColor:const Color(0xFF1D4ED8),padding:const EdgeInsets.symmetric(vertical:15))),
  const SizedBox(height:8),const Text('Liên kết đăng ký được chuyển qua A8 để ghi nhận lượt giới thiệu. Giá và điều kiện cuối cùng do Rakuten Mobile quyết định.',textAlign:TextAlign.center,style:TextStyle(fontSize:11.5,height:1.45,color:Color(0xFF64748B))),
 ]));
}


class RakutenNewArrivalGuideScreen extends StatelessWidget {
 const RakutenNewArrivalGuideScreen({super.key});
 Future<void> _open(BuildContext context) async {
  final ok=await launchUrl(Uri.parse(minamiRakutenA8Url),mode:LaunchMode.externalApplication);
  if(!ok&&context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Không mở được trang đăng ký SIM.')));
 }
 Widget _step(String title,String detail)=>Card(elevation:0,color:Colors.white,margin:const EdgeInsets.only(bottom:10),child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:const TextStyle(fontWeight:FontWeight.w800)),const SizedBox(height:5),Text(detail,style:const TextStyle(fontSize:12.5,height:1.5,color:Color(0xFF4B5563)))])));
 @override Widget build(BuildContext context)=>Scaffold(backgroundColor:const Color(0xFFF8FAFC),appBar:AppBar(title:const Text('SIM cho người mới sang Nhật')),body:ListView(padding:const EdgeInsets.all(16),children:[
  Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(borderRadius:BorderRadius.circular(18),gradient:const LinearGradient(colors:[Color(0xFF172554),Color(0xFF1D4ED8)])),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('NHẬP CẢNH • SIM / eSIM',style:TextStyle(color:Color(0xFFBFDBFE),fontWeight:FontWeight.w800,fontSize:11)),SizedBox(height:8),Text('Có số điện thoại Nhật ngay từ những bước đầu',style:TextStyle(color:Colors.white,fontWeight:FontWeight.w900,fontSize:22,height:1.2)),SizedBox(height:8),Text('Hướng dẫn chuẩn bị giấy tờ và chọn SIM để liên lạc, nhận mã xác minh và sử dụng dịch vụ tại Nhật.',style:TextStyle(color:Colors.white,fontSize:13,height:1.5))])),
  const SizedBox(height:14),const Text('Checklist trước khi đăng ký',style:TextStyle(fontWeight:FontWeight.w900,fontSize:17)),
  _step('1. Chuẩn bị 在留カード','Đợi có thẻ cư trú và kiểm tra thời hạn, địa chỉ. Tên, ngày sinh và địa chỉ trên hồ sơ phải khớp với giấy tờ được nhà mạng chấp nhận.'),
  _step('2. Có địa chỉ nhận SIM','Nếu chọn SIM vật lý, cần địa chỉ nhận thư/bưu phẩm có thể nhận được. Với eSIM, kiểm tra điện thoại có hỗ trợ eSIM và không bị khóa mạng.'),
  _step('3. Chuẩn bị Rakuten ID và thanh toán','Kiểm tra thông tin tài khoản, thẻ tín dụng hoặc phương thức thanh toán được nhà cung cấp chấp nhận.'),
  _step('4. Chọn số mới hay chuyển số','新規契約 là đăng ký số mới. MNP là chuyển mạng và giữ số cũ; người mới chưa có số Nhật thường chọn đăng ký số mới.'),
  _step('5. Xác minh và kích hoạt','Làm theo hướng dẫn xác minh danh tính hiện tại của nhà mạng. Chỉ gửi hồ sơ qua trang chính thức; không gửi ảnh thẻ cư trú cho MINAMI.'),
  Container(padding:const EdgeInsets.all(13),decoration:BoxDecoration(color:const Color(0xFFFFF7ED),borderRadius:BorderRadius.circular(12)),child:const Text('Lưu ý: một số dịch vụ có thể yêu cầu thời gian cư trú, địa chỉ hoặc phương thức thanh toán phù hợp. Điều kiện xác minh thay đổi theo nhà mạng; hãy kiểm tra điều kiện mới nhất trước khi đăng ký.',style:TextStyle(fontSize:12,height:1.5,color:Color(0xFF7C2D12)))),
  const SizedBox(height:14),FilledButton.icon(onPressed:()=>_open(context),icon:const Icon(Icons.open_in_new_rounded),label:const Text('Xem gói SIM và đăng ký qua MINAMI'),style:FilledButton.styleFrom(backgroundColor:const Color(0xFF1D4ED8),padding:const EdgeInsets.symmetric(vertical:15))),
  const SizedBox(height:7),const Text('Liên kết đăng ký đi qua A8 để ghi nhận lượt giới thiệu. MINAMI có thể nhận hoa hồng nếu bạn đăng ký thành công; chi phí của bạn không tăng.',textAlign:TextAlign.center,style:TextStyle(fontSize:11.5,height:1.45,color:Color(0xFF64748B)))
 ]));
 }
}

class RakutenMnpGuideScreen extends StatelessWidget {
 const RakutenMnpGuideScreen({super.key});
 Future<void> _open(BuildContext context) async {
  final ok=await launchUrl(Uri.parse(minamiRakutenA8Url),mode:LaunchMode.externalApplication);
  if(!ok&&context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Không mở được trang đăng ký SIM.')));
 }
 Widget _step(String title,String detail)=>Card(elevation:0,color:Colors.white,margin:const EdgeInsets.only(bottom:10),child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:const TextStyle(fontWeight:FontWeight.w800)),const SizedBox(height:5),Text(detail,style:const TextStyle(fontSize:12.5,height:1.5,color:Color(0xFF4B5563)))])));
 @override Widget build(BuildContext context)=>Scaffold(backgroundColor:const Color(0xFFF8FAFC),appBar:AppBar(title:const Text('Chuyển mạng giữ số MNP tại Nhật')),body:ListView(padding:const EdgeInsets.all(16),children:[
  Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(borderRadius:BorderRadius.circular(18),gradient:const LinearGradient(colors:[Color(0xFF064E3B),Color(0xFF0F766E)])),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('MNP • MOBILE NUMBER PORTABILITY',style:TextStyle(color:Color(0xFFA7F3D0),fontWeight:FontWeight.w800,fontSize:11)),SizedBox(height:8),Text('Đổi nhà mạng, giữ nguyên số điện thoại',style:TextStyle(color:Colors.white,fontWeight:FontWeight.w900,fontSize:22,height:1.2)),SizedBox(height:8),Text('MNP giúp bạn chuyển sang gói cước khác mà không phải thông báo số mới cho mọi người.',style:TextStyle(color:Colors.white,fontSize:13,height:1.5))])),
  const SizedBox(height:14),const Text('Các bước cần kiểm tra',style:TextStyle(fontWeight:FontWeight.w900,fontSize:17)),
  _step('1. Kiểm tra hợp đồng hiện tại','Xem thời hạn, phí còn nợ, thiết bị trả góp và điều kiện hủy dịch vụ. Không hủy số cũ trước khi hoàn tất chuyển mạng.'),
  _step('2. Chọn cách làm MNP','Một số nhà mạng hỗ trợ MNPワンストップ để làm thủ tục trực tiếp trong quá trình đăng ký ở nhà mạng mới. Nếu không hỗ trợ, hãy xin MNP予約番号 theo hướng dẫn của nhà mạng hiện tại.'),
  _step('3. Kiểm tra thời hạn mã MNP','Nếu được cấp MNP予約番号, hãy kiểm tra hạn sử dụng và đăng ký trước khi hết hạn. Thời hạn còn lại tối thiểu có thể khác nhau theo nhà mạng mới.'),
  _step('4. Nhập thông tin chính xác','Họ tên, ngày sinh và thông tin thuê bao phải khớp với hợp đồng hiện tại. Nếu tên viết khác hoặc hồ sơ không khớp, yêu cầu chuyển mạng có thể bị từ chối.'),
  _step('5. Chờ chuyển mạng hoàn tất','Thực hiện kích hoạt SIM/eSIM theo chỉ dẫn. Dịch vụ cũ thường được xử lý theo quy trình chuyển mạng; kiểm tra trạng thái trước khi bỏ SIM cũ.'),
  Container(padding:const EdgeInsets.all(13),decoration:BoxDecoration(color:const Color(0xFFFFF7ED),borderRadius:BorderRadius.circular(12)),child:const Text('Lưu ý: MNPワンストップ không áp dụng đồng nhất cho mọi nhà mạng và mọi trường hợp. Hãy xác nhận nhà mạng hiện tại và nhà mạng mới có hỗ trợ hay không; không tự ý hủy hợp đồng trước khi chuyển số thành công.',style:TextStyle(fontSize:12,height:1.5,color:Color(0xFF7C2D12)))),
  const SizedBox(height:14),FilledButton.icon(onPressed:()=>_open(context),icon:const Icon(Icons.open_in_new_rounded),label:const Text('Xem gói SIM và đăng ký qua MINAMI'),style:FilledButton.styleFrom(backgroundColor:const Color(0xFF0F766E),padding:const EdgeInsets.symmetric(vertical:15))),
  const SizedBox(height:7),const Text('Liên kết đăng ký đi qua A8 để ghi nhận lượt giới thiệu. MINAMI có thể nhận hoa hồng nếu bạn đăng ký thành công; chi phí của bạn không tăng.',textAlign:TextAlign.center,style:TextStyle(fontSize:11.5,height:1.45,color:Color(0xFF64748B)))
 ]));
 }
}
