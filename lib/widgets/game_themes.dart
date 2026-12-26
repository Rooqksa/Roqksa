import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

typedef _Map = Map<String,dynamic>;
final _boards = <String,ValueNotifier<Uint8List?>>{};
ValueNotifier<Uint8List?> themeBoard(String game) =>
    _boards.putIfAbsent(game,()=>ValueNotifier<Uint8List?>(null));

class _Shop {
  _Shop(this.game,this.uid);
  final String game,uid;
  final images=<String,Future<Uint8List>>{};
  bool get valid => FirebaseAuth.instance.currentUser?.uid==uid;
  Future<_Map> call(String action, [_Map args=const {}]) async {
    final user=FirebaseAuth.instance.currentUser;
    if(user==null || user.uid!=uid) throw 'سجّل الدخول أولاً';
    final token=await user.getIdToken();
    final r=await http.post(Uri.https('roqksa-agora.j222j2222.workers.dev','/game-themes'),
      headers:{'Authorization':'Bearer $token','Content-Type':'application/json'},
      body:jsonEncode({...args,'game':game,'action':action})).timeout(const Duration(seconds:30));
    if(!valid) throw 'تغيّر الحساب';
    final result=jsonDecode(utf8.decode(r.bodyBytes)) as _Map;
    if(r.statusCode!=200) throw (result['error']??'تعذّر تنفيذ الطلب').toString();
    return result;
  }
  Future<Uint8List> image(String id) => images.putIfAbsent(id,() async {
    try {return base64Decode((await call('image',{'id':id}))['image'] as String);}
    catch(_){images.remove(id);rethrow;}
  });
  int revision=0;
  Future<void> apply(String id) async {
    final current=++revision;
    final bytes=id.isEmpty?null:await image(id);
    if(current==revision && valid) themeBoard(game).value=bytes;
  }
}

class ThemeTools extends StatefulWidget {
  const ThemeTools(this.game,{super.key});
  final String game;
  @override
  State<ThemeTools> createState()=>_ThemeToolsState();
}
class _ThemeToolsState extends State<ThemeTools>{
  StreamSubscription<User?>? sub;
  _Shop? shop;
  bool owner=false;
  @override
  void initState(){
    super.initState();
    if(Firebase.apps.isNotEmpty) sub=FirebaseAuth.instance.authStateChanges().listen(load);
  }
  @override
  void dispose(){sub?.cancel();super.dispose();}
  Future<void> load(User? user) async {
    if(!mounted)return;
    final s=user==null?null:_Shop(widget.game,user.uid);
    setState((){shop=s;owner=false;});
    themeBoard(widget.game).value=null;
    if(s==null)return;
    try{
      final data=await s.call('list');
      if(!mounted||shop!=s)return;
      setState(()=>owner=data['owner']==true);
      await s.apply(data['active'] as String);
    }catch(_){/* The store retries on open. */}
  }
  Future<void> open(bool edit) async {
    final s=shop;
    if(s==null){
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('سجّل الدخول لفتح متجر الثيمات')));
      return;
    }
    await Navigator.of(context).push<void>(MaterialPageRoute(builder:(_)=>_ThemePage(s,edit)));
    if(mounted && s.valid) {
      try{
        final data=await s.call('list');
        if(mounted && s==shop)setState(()=>owner=data['owner']==true);
      }catch(_){}
    }
  }
  @override
  Widget build(BuildContext context)=>Row(mainAxisSize:MainAxisSize.min,children:[
    if(owner && shop?.valid==true)IconButton(tooltip:'إدارة الثيمات',onPressed:()=>open(true),icon:const Icon(Icons.edit_rounded)),
    IconButton(tooltip:'متجر الثيمات',onPressed:()=>open(false),icon:const Icon(Icons.shopping_cart_outlined)),
  ]);
}

class _ThemePage extends StatefulWidget{
  const _ThemePage(this.shop,this.edit);
  final _Shop shop;
  final bool edit;
  @override
  State<_ThemePage> createState()=>_ThemePageState();
}
class _ThemePageState extends State<_ThemePage>{
  _Shop get shop=>widget.shop;
  final name=TextEditingController(),price=TextEditingController();
  StreamSubscription<DocumentSnapshot<_Map>>? subscription;
  StreamSubscription<User?>? account;
  Timer? retry;
  Uint8List? photo;
  _Map? data;
  bool busy=false;
  int seq=0;
  String error='';
  bool get owner=>data?['owner']==true && shop.valid;
  @override
  void initState(){
    super.initState();
    refresh();
    account=FirebaseAuth.instance.authStateChanges().listen((user){
      if(mounted && user?.uid!=shop.uid){
        setState(()=>data=null);
        Navigator.of(context).removeRoute(ModalRoute.of(context)!);
      }
    });
    subscription=FirebaseFirestore.instance.collection('gameThemeCatalog').doc(shop.game)
      .snapshots().skip(1).listen((_){if(!busy)refresh();},onError:(Object e){
        retry??=Timer.periodic(const Duration(seconds:12),(_){if(!busy)refresh();});
      });
  }
  @override
  void dispose(){
    account?.cancel();subscription?.cancel();retry?.cancel();name.dispose();price.dispose();super.dispose();
  }
  String describe(Object e)=>e is String?e:'تعذّر الاتصال، حاول مجددًا';
  Future<void> refresh() async{
    final n=++seq;
    try{
      final result=await shop.call('list',{'wallet':true});
      if(!mounted||n!=seq)return;
      setState((){data=result;error='';});
      await shop.apply(result['active'] as String);
    }catch(e){if(mounted&&seq==n)setState(()=>error=describe(e));}
  }
  Future<void> run(Future<void> Function() work)async{
    if(busy)return;
    setState((){busy=true;error='';});
    try{await work();}
    catch(e){if(mounted)setState(()=>error=describe(e));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> pick()async{
    final file=await ImagePicker().pickImage(source:ImageSource.gallery,
      maxWidth:1200,maxHeight:1200,imageQuality:82,requestFullMetadata:false);
    if(file==null)return;
    final bytes=await file.readAsBytes();
    if(bytes.length>12000000)throw 'الصورة كبيرة، اختر صورة أصغر';
    final codec=await ui.instantiateImageCodec(bytes);
    final frame=await codec.getNextFrame();
    codec.dispose();
    final image=frame.image;
    try{
      for(final size in [900,640,440,320]){
        final recorder=ui.PictureRecorder();
        final canvas=Canvas(recorder);
        final dst=Rect.fromLTWH(0,0,size.toDouble(),size.toDouble());
        paintImage(canvas:canvas,rect:dst,image:image,fit:BoxFit.cover,filterQuality:FilterQuality.high);
        final picture=recorder.endRecording();
        final square=await picture.toImage(size,size);
        picture.dispose();
        final png=await square.toByteData(format:ui.ImageByteFormat.png);
        square.dispose();
        if(png!=null && png.lengthInBytes<=600000){
          if(mounted)setState(()=>photo=png.buffer.asUint8List(png.offsetInBytes,png.lengthInBytes));
          return;
        }
      }
      throw 'تعذّر تجهيز الصورة';
    }finally{image.dispose();}
  }
  Future<void> publish()async{
    final amount=int.tryParse(price.text.trim().replaceAllMapped(RegExp('[٠-٩]'),(m)=>'٠١٢٣٤٥٦٧٨٩'.indexOf(m[0]!).toString()));
    if(!owner||photo==null||name.text.trim().isEmpty||amount==null||amount<0||amount>1000000000)
      throw 'اختر صورة وأدخل اسمًا وسعرًا صحيحًا';
    await shop.call('publish',{'name':name.text.trim(),'price':amount,'image':base64Encode(photo!)});
    if(!mounted)return;
    name.clear();price.clear();setState(()=>photo=null);
    await refresh();
  }
  Future<void> select(String id,int? cost,String title)async{
    if(cost!=null && cost>0){
      final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
        title:Text(title),content:Text('خصم $cost عملة من محفظتك وشراء الثيم؟'),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),
          FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('شراء'))]));
      if(yes!=true||!mounted)return;
    }
    if(id.isNotEmpty)await shop.image(id);
    if(!mounted)return;
    await shop.call(cost==null?'equip':'buy',{'id':id,if(cost!=null)'price':cost});
    await shop.apply(id);
    if(mounted)await refresh();
  }
  @override
  Widget build(BuildContext context){
    final items=(data?['items'] as List? ?? const []).cast<_Map>();
    final game=const {'baloot':'البلوت','carrom':'الكيرم','ludo':'اللودو'}[shop.game];
    return Directionality(textDirection:TextDirection.rtl,child:Scaffold(
      appBar:AppBar(title:Text('${widget.edit&&owner?"إدارة الثيمات":"متجر الثيمات"} • $game'),
        actions:[IconButton(onPressed:busy?null:refresh,icon:const Icon(Icons.refresh))]),
      body:SafeArea(child:Column(children:[
        if(busy||data==null&&error.isEmpty)const LinearProgressIndicator(),
        if(error.isNotEmpty)Padding(padding:const EdgeInsets.all(10),child:Text(error)),
        if(data!=null)ListTile(title:Text('رصيدك ${data!["balance"]} عملة'),
          trailing:TextButton(onPressed:busy||data!['active']==''?null:()=>run(()=>select('',null,'')),
            child:const Text('اللوحة الأصلية'))),
        Expanded(child:ListView.builder(padding:const EdgeInsets.all(14),itemCount:items.length+1,
          itemBuilder:(context,i){
            if(i==0)return Column(children:[
              if(owner && widget.edit)...[
                if(photo!=null)Image.memory(photo!,height:155),
                OutlinedButton.icon(onPressed:busy?null:()=>run(pick),icon:const Icon(Icons.add_photo_alternate),
                  label:const Text('رفع صورة مربعة من الجوال')),
                TextField(controller:name,maxLength:40,decoration:const InputDecoration(labelText:'اسم الثيم')),
                TextField(controller:price,keyboardType:TextInputType.number,
                  decoration:const InputDecoration(labelText:'السعر بالعملات • صفر للمجاني')),
                FilledButton(onPressed:busy?null:()=>run(publish),child:const Text('نشر في المتجر')),
              ],
              if(items.isEmpty&&data!=null)const Text('لا توجد ثيمات بعد'),
            ]);
            final item=items[i-1],id=item['id'] as String;
            final active=data!['active']==id;
            final owned=owner||(data!['owned'] as List).contains(id);
            final cost=item['price'] as int;
            return Card(clipBehavior:Clip.antiAlias,child:Column(children:[
              FutureBuilder<Uint8List>(future:shop.image(id),builder:(_,s)=>s.hasData?
                Image.memory(s.data!,height:180,fit:BoxFit.contain):
                SizedBox(height:180,child:Center(child:s.hasError?const Text('تعذّر تحميل الصورة'):const CircularProgressIndicator()))),
              ListTile(title:Text(item['name'] as String),subtitle:Text(cost==0?'مجاني':'$cost عملة'),
                trailing:FilledButton(onPressed:busy||active?null:()=>run(()=>select(id,owned?null:cost,item['name'] as String)),
                  child:Text(active?'مفعّل':owned||cost==0?'تفعيل':'شراء'))),
            ]));
          })),
      ]))));
  }
}

class ThemedBoard extends StatelessWidget{
  const ThemedBoard(this.game,{super.key,required this.child,this.opacity=.65});
  final String game;
  final Widget child;
  final double opacity;
  @override
  Widget build(BuildContext context)=>ValueListenableBuilder<Uint8List?>(
    valueListenable:themeBoard(game),child:child,builder:(_,bytes,content)=>bytes==null ? content! : Stack(alignment:Alignment.bottomCenter,children:[
      if(game=='ludo') AspectRatio(aspectRatio:1,child:Image.memory(bytes,fit:BoxFit.cover))
      else Positioned.fill(child:Opacity(opacity:opacity,child:Image.memory(bytes,fit:BoxFit.cover))),
      if(game=='ludo') ColoredBox(color:const Color(0x99000000),child:content!) else content!,
    ]));
}
