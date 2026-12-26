import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const hiddenGameTitle = 'لعبة الشخصية المخفية';
const hiddenGuestName = 'الضيف المجهول';
const hiddenEffects = {'deep':'صوت عميق','robot':'صوت روبوت','echo':'صدى'};

Future<Map<String,dynamic>> hiddenRequest(String action,String roomId,{bool? enabled,String? target,int? seat,String? effect}) async {
  final user=FirebaseAuth.instance.currentUser!;
  final token=await user.getIdToken();
  final response=await http.post(Uri.https('roqksa-agora.j222j2222.workers.dev','/hidden-game'),
    headers:{'Content-Type':'application/json','Authorization':'Bearer $token'},
    body:jsonEncode({'action':action,'roomId':roomId,'target':target,'seat':seat,'effect':effect,'enabled':enabled}))
    .timeout(const Duration(seconds:15));
  if(response.statusCode!=200 || FirebaseAuth.instance.currentUser?.uid!=user.uid) throw StateError('تعذّر تنفيذ الطلب');
  return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String,dynamic>;
}

class HiddenGuestControl extends StatefulWidget {
  const HiddenGuestControl({super.key});
  @override
  State<HiddenGuestControl> createState()=>_HiddenGuestControlState();
}

class _HiddenGuestControlState extends State<HiddenGuestControl> {
  final number=TextEditingController();
  Map<String,dynamic>? room;
  bool busy=false;
  String? notice;
  @override
  void dispose(){number.dispose();super.dispose();}

  Future<void> run([bool? enabled]) async {
    if(busy || number.text.trim().isEmpty) return;
    setState((){busy=true;notice=null;});
    try{
      final data=await hiddenRequest(enabled==null?'lookup':'toggle',
        enabled==null?number.text.trim():room!['roomId'] as String,enabled:enabled);
      if(!mounted) return;
      room=data;
      if(enabled!=null) notice=enabled?'تم إظهار اللعبة لصاحب الغرفة':'تم إخفاء اللعبة في الغرفة';
    }catch(_){
      notice='تعذّر تنفيذ الطلب. تحقق من رقم الغرفة والاتصال.';
    }finally{
      if(mounted) setState(()=>busy=false);
    }
  }

  @override
  Widget build(BuildContext context)=>ExpansionTile(
    leading:const Icon(Icons.person_search_rounded),
    title:const Text(hiddenGameTitle),subtitle:const Text('تحديد الغرفة وإظهار اللعبة أو إخفاؤها'),
    childrenPadding:const EdgeInsets.fromLTRB(14,0,14,12),
    children:[
      Row(children:[
        Expanded(child:TextField(controller:number,enabled:!busy,
          decoration:const InputDecoration(labelText:'رقم الغرفة أو معرّفها'),
          onChanged:(_)=>setState((){room=null;notice=null;}),onSubmitted:(_)=>run())),
        FilledButton(onPressed:busy?null:()=>run(),child:const Text('بحث')),
      ]),
      if(busy) const LinearProgressIndicator(),
      if(room case final data?) SwitchListTile(
        title:Text(data['title'] as String),subtitle:const Text('السماح بدعوة ضيف مجهول من مقعد فارغ'),
        value:data['enabled']==true,onChanged:busy?null:(value)=>run(value)),
      if(notice!=null) Text(notice!),
    ]);
}

class MysterySeat extends StatelessWidget {
  const MysterySeat({super.key,required this.speaking,required this.muted,this.onTap});
  final bool speaking,muted;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context)=>Semantics(label:hiddenGuestName,child:InkWell(
    onTap:onTap,child:FittedBox(fit:BoxFit.contain,child:Column(mainAxisSize:MainAxisSize.min,children:[
      Container(width:62,height:62,decoration:BoxDecoration(shape:BoxShape.circle,
        color:const Color(0xFFC9D5DD),border:Border.all(color:speaking?const Color(0xFF31F4CE):Colors.white,width:2),
        boxShadow:[if(speaking) const BoxShadow(color:Color(0xAA31F4CE),blurRadius:9)]),
        child:Stack(alignment:Alignment.center,children:[
          const ClipOval(child:CustomPaint(size:Size.square(58),painter:_MysteryPainter())),
          Positioned(bottom:0,child:CircleAvatar(radius:9,backgroundColor:const Color(0xFF254348),
            child:Icon(muted?Icons.mic_off:Icons.mic,size:14,color:const Color(0xFFFFDA88)))),
        ])),
      const Text(hiddenGuestName,style:TextStyle(fontSize:11,color:Colors.white,fontWeight:FontWeight.bold)),
    ]))));
}

class _MysteryPainter extends CustomPainter {
  const _MysteryPainter();
  @override
  void paint(Canvas c, Size size){
    final p=Paint()..color=const Color(0xFF071D24);
    c.drawCircle(const Offset(30,57),21,p);
    c.drawOval(const Rect.fromLTWH(16,18,28,27),p..color=const Color(0xFFFFBC90));
    p.color=const Color(0xFF071D24);
    c.drawOval(const Rect.fromLTWH(14,21,29,16),p);
    for(final x in [23.0,35.0]){
      c.drawCircle(Offset(x,31),3.4,p..color=Colors.white);
      c.drawCircle(Offset(x,30),2.4,p..color=const Color(0xFF071D24));
    }
    c.drawPath(Path()..moveTo(7,39)..lineTo(29,47)..lineTo(49,35)..lineTo(48,55)..lineTo(13,55)..close(),p);
    c.save();c.translate(27,22);c.rotate(-.30);
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-16,-15,32,20),const Radius.circular(6)),p);
    c.drawRect(const Rect.fromLTWH(-16,-3,32,5),p..color=Colors.white);
    c.drawOval(const Rect.fromLTWH(-25,0,50,9),p..color=const Color(0xFF071D24));
    c.restore();
  }
  @override
  bool shouldRepaint(_MysteryPainter old)=>false;
}
