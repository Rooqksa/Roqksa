import 'dart:async';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../services/agora_voice_service.dart';

const improvTitle='مسرحية المرتجلين';
const _stories={
  'jewel':'سرقة الجوهرة',
  'desert':'تائهون في الصحراء',
};
const _plot={
  'jewel':'انطفأت الأنوار في المزاد واختفت الجوهرة. أمامكم خمس دقائق لكشف السارق قبل إغلاق الأبواب.',
  'desert':'ضاعت القافلة قبل الغروب. اختاروا طريق النجاة واكتشفوا من أخفى الخريطة قبل نفاد الماء.',
};
const _roles={
  'jewel':[
    'السارق • أخفيت الجوهرة في ساعة الحائط. حاول توجيه الشك إلى المصوّر.',
    'المحقق • وجدت عقرب ساعة مكسورًا. اختبر روايات الحاضرين قبل اتهام أحد.',
    'الحارس • تركت الباب مفتوحًا لحظة انقطاع النور. أخفِ خطأك حتى يسألك المحقق.',
    'المصوّر • صورت ظلًا بجوار الساعة. ساوم على كشف الصورة.',
    'صاحب المزاد • تعرف أن الجوهرة المعروضة نسخة. حاول استعادتها بلا فضيحة.',
  ],
  'desert':[
    'حامل الخريطة • أخفيتها خوفًا من طريق الوادي. أقنعهم بسلوك طريق آخر.',
    'الدليل • تعرف أن النجمة تشير إلى بئر خلف التلال. اكتشف من يخفي الخريطة.',
    'الرحالة • سمعت محركًا بعيدًا. أقنعهم بالبقاء في مكانهم.',
    'الطبيب • بقيت قربة ماء واحدة. احسم لمن تعطى أولًا.',
    'السائق • معك وقود لعشرة كيلومترات فقط. لا تنطلق قبل اتفاق المجموعة.',
  ],
};
String _part(String story,int index){
  final roles=_roles[story]!;
  if(index<roles.length) return roles[index];
  final place=story=='jewel'?'شاهد المزاد':'فرد القافلة';
  final task=['دافع عن أول متحدث بحجة من عندك','اختبر رواية آخر متحدث بسؤال مفاجئ','اقترح دليلًا جديدًا واطلب التصويت','اطلب من شخصين تمثيل ما حدث'][index%4];
  return '$place ${index+1} • $task';
}

Future<Map<String,dynamic>> _call(String action,{String? roomId,String? scenario,String? session,String? mode}) async {
  final user=FirebaseAuth.instance.currentUser;
  if(user==null) throw StateError('سجّل الدخول أولاً');
  final token=await user.getIdToken();
  final response=await http.post(Uri.https('roqksa-agora.j222j2222.workers.dev','/improv'),
    headers:{'Authorization':'Bearer $token','Content-Type':'application/json'},
    body:jsonEncode({'action':action,'roomId':roomId,'scenario':scenario,'session':session,'mode':mode}))
    .timeout(const Duration(seconds:12));
  if(user.uid!=FirebaseAuth.instance.currentUser?.uid) throw StateError('تغير الحساب');
  final data=jsonDecode(utf8.decode(response.bodyBytes)) as Map<String,dynamic>;
  if(response.statusCode!=200) throw StateError(data['error'] as String? ?? 'تعذّر تنفيذ الطلب');
  return data;
}
String _error(Object e)=>e is StateError?e.message:'تعذّر الاتصال. حاول مرة أخرى.';

class ImprovControl extends StatefulWidget {
  const ImprovControl({super.key});
  @override
  State<ImprovControl> createState()=>_ImprovControlState();
}
class _ImprovControlState extends State<ImprovControl>{
  Map<String,dynamic>? config;
  String? error;
  bool busy=false;
  final number=TextEditingController();
  @override
  void dispose(){number.dispose();super.dispose();}
  Future<void> run(String action,{String? room,String? mode}) async {
    if(busy)return;
    setState((){busy=true;error=null;});
    try{
      final result=await _call(action,roomId:room,mode:mode);
      if(!mounted)return;
      config=result;
      if(action=='add') number.clear();
    }catch(e){error=_error(e);}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override
  Widget build(BuildContext context)=>ExpansionTile(
    title:const Text(improvTitle),leading:const Icon(Icons.theater_comedy_outlined),
    subtitle:const Text('إخفاء • غرف محددة • جميع الغرف'),
    onExpansionChanged:(open){if(open)run('settings');},
    childrenPadding:const EdgeInsets.all(12),
    children:[
      if(busy) const LinearProgressIndicator(),
      if(error!=null) TextButton(onPressed:()=>run('settings'),child:Text('$error • إعادة المحاولة')),
      if(config case final data?) ...[
        Wrap(spacing:6,children:[
          for(final m in const {'off':'إخفاء','selected':'غرف محددة','all':'الجميع'}.entries)
            ChoiceChip(label:Text(m.value),selected:data['mode']==m.key,
              onSelected:busy?null:(_)=>run('policy',mode:m.key)),
        ]),
        if(data['mode']=='selected') ...[
          Row(children:[
            Expanded(child:TextField(controller:number,enabled:!busy,decoration:const InputDecoration(labelText:'رقم الغرفة أو معرّفها'))),
            FilledButton(onPressed:busy?null:()=>run('add',room:number.text.trim()),child:const Text('إضافة')),
          ]),
          for(final room in data['rooms'] as List)
            ListTile(title:Text(room['title'] as String),subtitle:Text(room['number'] as String),
              trailing:IconButton(tooltip:'إزالة',icon:const Icon(Icons.remove_circle_outline),
                onPressed:busy?null:()=>run('remove',room:room['id'] as String))),
        ],
      ],
    ]);
}

Future<bool> improvAvailable(String roomId) async {
  try{return (await _call('available',roomId:roomId))['allowed']==true;}catch(_){return false;}
}

Future<void> chooseImprov(BuildContext context,String roomId) async {
  final story=await showModalBottomSheet<String>(context:context,showDragHandle:true,
    builder:(sheet)=>SafeArea(child:ListView(shrinkWrap:true,children:[
      const ListTile(title:Text(improvTitle),subtitle:Text('اختر قصة لتوزيع الأدوار سرًا على الجالسين على المايكات. المدة ٥ دقائق.')),
      for(final entry in _stories.entries)
        ListTile(title:Text(entry.value),subtitle:Text(_plot[entry.key]!),
          leading:Icon(entry.key=='jewel'?Icons.diamond_outlined:Icons.explore_outlined),
          onTap:()=>Navigator.pop(sheet,entry.key)),
    ])));
  if(!context.mounted||story==null)return;
  try{await _call('start',roomId:roomId,scenario:story);}
  catch(e){if(context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(_error(e))));}
}

class ImprovStrip extends StatefulWidget {
  const ImprovStrip({super.key,required this.room,required this.session,required this.story,
    required this.end,required this.host,required this.speaking,required this.voice});
  final String room,session,story;
  final int end;
  final bool host,speaking;
  final AgoraVoiceService voice;
  @override
  State<ImprovStrip> createState()=>_ImprovStripState();
}

class _ImprovStripState extends State<ImprovStrip> with WidgetsBindingObserver {
  late final Timer timer;
  final status=ValueNotifier<String>('off');
  ModalRoute<dynamic>? _roleSheet;
  Timer? deadline;
  int? role;
  bool finished=false, checking=false,failed=false;
  int get remaining=>widget.end-DateTime.now().millisecondsSinceEpoch;
  @override
  void initState(){
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    deadline=Timer(Duration(milliseconds:remaining>0?remaining:0),finish);
    timer=Timer.periodic(const Duration(seconds:20),(_)=>sync());
    sync();
  }
  @override
  void didUpdateWidget(ImprovStrip oldWidget){
    super.didUpdateWidget(oldWidget);
    if(oldWidget.speaking && !widget.speaking) widget.voice.stopImprov();
    if(!oldWidget.speaking && widget.speaking) sync();
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state){
    if(state==AppLifecycleState.paused || state==AppLifecycleState.hidden) widget.voice.stopImprov();
  }
  @override
  void dispose(){
    WidgetsBinding.instance.removeObserver(this);
    timer.cancel();
    deadline?.cancel();
    final route=_roleSheet;
    if(route!=null) WidgetsBinding.instance.addPostFrameCallback((_){
      if(route.isActive) route.navigator?.removeRoute(route);
    });
    finished=true;
    widget.voice.stopImprov();
    status.dispose();
    super.dispose();
  }
  void finish(){
    if(!mounted||finished)return;
    timer.cancel();
    widget.voice.stopImprov();
    status.value='ended';
    setState((){finished=true;role=null;});
  }
  Future<void> sync() async {
    if(finished||checking)return;
    if(remaining<=0){scheduleMicrotask(finish);return;}
    checking=true;
    try{
      final d=await _call('part',roomId:widget.room,session:widget.session);
      if(!mounted||finished)return;
      if(d['ended']==true){finish();return;}
      if(d['role']==null)widget.voice.stopImprov();
      setState((){role=d['role'] as int?;failed=false;});
    }catch(_){
      if(mounted&&!finished){
        widget.voice.stopImprov();
        setState(()=>failed=true);
      }
    }finally{checking=false;}
  }
  Future<void> showPart() async {
    await sync();
    if(!mounted||finished)return;
    final story=widget.story;
    final messenger=ScaffoldMessenger.of(context);
    await showModalBottomSheet<void>(context:context,isScrollControlled:true,showDragHandle:true,
      builder:(sheet){
        _roleSheet=ModalRoute.of(sheet);
        if(!mounted||finished)return const SizedBox.shrink();
        return SafeArea(child:SingleChildScrollView(padding:const EdgeInsets.fromLTRB(20,0,20,24),
        child:ValueListenableBuilder<String>(valueListenable:status,builder:(_,state,child){
          if(!mounted||finished||remaining<=0)return const Text('انتهت المسرحية');
          final active=state=='on'||state=='starting';
          return Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            Text(_stories[story]!,style:Theme.of(sheet).textTheme.titleLarge),
            Text(_plot[story]!),
            const Divider(),
            if(failed)const Text('تعذّر تحميل الدور، أعد فتح البطاقة.')
            else if(role case final index?) ...[
              const Text('دورك السري • لك وحدك',style:TextStyle(fontWeight:FontWeight.bold)),
              Text(_part(story,index)),
              const SizedBox(height:12),
              const Text('أطلقت النار • هبّت عاصفة • طرق الباب'),
              const Text('عند التفعيل، يتعرّف المتصفح على كلامك وقد يرسله لمزوّد خدمة الصوت. التطبيق لا يحفظ النص. يسمع الجميع المؤثرات عبر مايكك.'),
              if(!widget.speaking) const Text('افتح المايك العادي ثم أعد فتح البطاقة.'),
              if(state=='unavailable')const Text('التعرّف الصوتي غير متاح. تحقق من إذن الميكروفون ودعم المتصفح.'),
              FilledButton.icon(icon:Icon(active?Icons.stop:Icons.mic),
                label:Text(active?'إيقاف التعرّف الصوتي':'أوافق وأفعّل المؤثرات التلقائية'),
                onPressed:!widget.speaking?null:(){
                  if(active){widget.voice.stopImprov();return;}
                  if(!mounted||finished||remaining<=0||!widget.speaking)return;
                  status.value='starting';
                  widget.voice.startImprov((value){
                    if(mounted&&!finished)status.value=value;
                  },remaining);
                }),
            ] else const Text('أنت ضمن الجمهور. اجلس على المايك قبل بدء الجولة التالية للمشاركة.'),
            if(widget.host)TextButton(onPressed:()async{
              try{
                await _call('stop',roomId:widget.room,session:widget.session);
                if(sheet.mounted)Navigator.pop(sheet);
              }catch(e){if(mounted)messenger.showSnackBar(SnackBar(content:Text(_error(e))));}
            },child:const Text('إنهاء المسرحية')),
          ]);
        })));
      });
    _roleSheet=null;
  }
  @override
  Widget build(BuildContext context){
    if(finished||remaining<=0||!_stories.containsKey(widget.story))return const SizedBox.shrink();
    return Material(color:const Color(0xFF292039),child:InkWell(onTap:showPart,
      child:Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:5),
        child:Row(children:[
          const Icon(Icons.theater_comedy_outlined,color:Color(0xFFFFD78B),size:19),
          const SizedBox(width:8),
          Expanded(child:Text(_stories[widget.story]!,style:const TextStyle(color:Colors.white,fontSize:13))),
          ValueListenableBuilder<String>(valueListenable:status,builder:(_,state,child)=>
            Text(state=='on'?'● التعرّف مفعّل':role==null?'المسرحية ‹':'دوري السري ‹',
              style:const TextStyle(color:Color(0xFFFFD78B),fontSize:12))),
        ]))));
  }
}
