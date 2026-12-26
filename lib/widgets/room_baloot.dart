import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'game_themes.dart';

typedef _Data=Map<String,dynamic>;
const _mint=Color(0xff38efd0),_gold=Color(0xffffc34c),_ink=Color(0xff081426);
const _symbols=['♠','♥','♣','♦'];
const _ranks=['7','8','9','J','Q','K','10','A'];
_Data _read(DocumentSnapshot<_Data>? doc)=>
    jsonDecode(doc?.data()?['state'] as String? ?? '{}') as _Data;
DocumentReference<_Data> _table(String room)=>
    FirebaseFirestore.instance.doc('rooms/$room/baloot/live');

class BalootInvite extends StatelessWidget {
  const BalootInvite(this.room,this.open,{super.key});
  final String room;
  final VoidCallback open;
  @override
  Widget build(BuildContext context)=>StreamBuilder<DocumentSnapshot<_Data>>(
    stream:_table(room).snapshots(),
    builder:(_,snapshot){
      final state=_read(snapshot.data);
      final count=(state['players'] as List?)?.whereType<String>().length??0;
      if(count==0)return const SizedBox.shrink();
      return ActionChip(backgroundColor:_ink,label:Text('بلوت • $count/4',style:const TextStyle(color:_mint)),onPressed:open);
    });
}

class RoomBaloot extends StatefulWidget {
  const RoomBaloot(this.room,this.close,{super.key});
  final String room;
  final VoidCallback close;
  @override
  State<RoomBaloot> createState()=>_RoomBalootState();
}

class _RoomBalootState extends State<RoomBaloot>{
  late final uid=FirebaseAuth.instance.currentUser!.uid;
  late final ref=_table(widget.room);
  late final table=ref.snapshots();
  late final hand=ref.collection('hands').doc(uid).snapshots();
  bool busy=false;
  late final Timer clock;
  @override
  void initState(){
    super.initState();
    clock=Timer.periodic(const Duration(seconds:2),(_){if(mounted)setState((){});});
  }
  @override
  void dispose(){clock.cancel();super.dispose();}

  Future<void> send(_Data m,String action,{int? seat,int? value})async{
    if(busy)return;
    setState(()=>busy=true);
    try{
      final user=FirebaseAuth.instance.currentUser;
      if(user==null||user.uid!=uid)throw 'سجّل الدخول من جديد';
      final token=await user.getIdToken();
      final response=await http.post(Uri.https('roqksa-agora.j222j2222.workers.dev','/room-baloot'),
        headers:{'Authorization':'Bearer $token','Content-Type':'application/json'},
        body:jsonEncode({'roomId':widget.room,'action':action,'seat':seat,
          'value':value,'revision':m['revision']??0})).timeout(const Duration(seconds:18));
      if(response.statusCode!=200)throw (jsonDecode(utf8.decode(response.bodyBytes))['error']??'تعذّر اللعب').toString();
      if(mounted&&action=='leave')widget.close();
    }catch(e){
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e is String?e:'تعذّر الاتصال بالطاولة')));
    }finally{if(mounted)setState(()=>busy=false);}
  }

  @override
  Widget build(BuildContext context)=>Directionality(textDirection:TextDirection.rtl,
    child:Material(color:_ink,child:StreamBuilder<DocumentSnapshot<_Data>>(
      stream:table,builder:(_,snap){
        if(snap.hasError)return Center(child:TextButton(onPressed:widget.close,child:const Text('تعذّر فتح الطاولة • رجوع')));
        if(!snap.hasData)return Center(child:TextButton(onPressed:widget.close,child:const Text('تحميل الطاولة • رجوع')));
        final m=_read(snap.data);
        final players=m['players'] as List? ?? List.filled(4,null);
        final mine=players.indexOf(uid);
        return StreamBuilder<DocumentSnapshot<_Data>>(
          stream:mine<0?null:hand,builder:(_,cards){
            final own=mine<0 ? <String,dynamic>{} : _read(cards.data);
            return LayoutBuilder(builder:(_,box){
              final lobby=(m['phase']??'lobby')=='lobby';
              return Center(child:MediaQuery.withClampedTextScaling(maxScaleFactor:1.0,child:FittedBox(fit:BoxFit.contain,child:SizedBox(
                width:390,height:lobby?448:405,
                child:Column(children:[
                  if(lobby)Stack(children:[
                    SizedBox(width:390,height:268,child:ValueListenableBuilder(
                      valueListenable:themeBoard('baloot'),builder:(_,bytes,child)=>bytes==null?
                        Image.asset('assets/games/room-baloot.webp',fit:BoxFit.cover):
                        Image.memory(bytes,fit:BoxFit.cover))),
                    Positioned(top:1,right:3,child:tools()),
                    Positioned(top:1,left:3,child:closeButton()),
                  ])else ...[
                    Row(children:[tools(),Expanded(child:Text('بلوت الكشتة   ${(m["score"] as List).join("  /  ")}',
                      textAlign:TextAlign.center,style:const TextStyle(color:_gold,fontSize:16,fontWeight:FontWeight.bold))),closeButton()]),
                    Expanded(child:match(m,own,mine)),
                  ],
                  seats(m,players,mine,lobby),
                ])))));
            });
          });
      })));
  Widget tools()=>const Material(color:Color(0x99070f1a),borderRadius:BorderRadius.all(Radius.circular(14)),
    child:IconTheme(data:IconThemeData(color:_gold),child:ThemeTools('baloot')));
  Widget closeButton()=>IconButton(tooltip:'تصغير',style:IconButton.styleFrom(backgroundColor:Colors.black54),
    onPressed:widget.close,icon:const Icon(Icons.remove,color:Colors.white));

  Widget seats(_Data m,List players,int mine,bool lobby){
    final count=players.whereType<String>().length;
    final ready=count==4;
    final names=m['names'] as List? ?? List.filled(4,'');
    final photos=m['photos'] as List? ?? List.filled(4,'');
    return Column(children:[
      if(lobby)Row(children:[
        const Expanded(child:Divider(color:_mint,indent:15,endIndent:12)),
        Container(margin:const EdgeInsets.symmetric(vertical:5),padding:const EdgeInsets.symmetric(horizontal:12),
          decoration:BoxDecoration(borderRadius:BorderRadius.circular(20),border:Border.all(color:_mint)),
          child:Text('$count/4',textDirection:TextDirection.ltr,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold))),
        const Expanded(child:Divider(color:_mint,indent:12,endIndent:15)),
      ]),
      Row(textDirection:TextDirection.ltr,children:[
        for(int i=0;i<4;i++)Expanded(child:InkWell(
          onTap:players[i]==null&&mine<0&&!busy?()=>send(m,'join',seat:i):null,
          child:Column(children:[
            Container(width:lobby?59:35,height:lobby?59:35,padding:const EdgeInsets.all(2),
              decoration:BoxDecoration(shape:BoxShape.circle,border:Border.all(width:2,
                color:!lobby&&m['turn']==i?_gold:_mint)),
              child:players[i]==null?const Icon(Icons.add,color:_mint,size:36):
                ClipOval(child:(photos[i] as String).startsWith('https://')?
                  Image.network(photos[i] as String,fit:BoxFit.cover,errorBuilder:(_,e,s)=>person()):person())),
            Text(players[i]==null?'انضم':names[i] as String,overflow:TextOverflow.ellipsis,maxLines:1,
              style:TextStyle(color:mine==i?_gold:Colors.white,fontSize:14,height:1.35,fontWeight:FontWeight.bold)),
          ]))),
      ]),
      if(lobby)Padding(padding:const EdgeInsets.fromLTRB(9,8,9,3),child:Row(children:[
        if(mine>=0)IconButton(tooltip:'مغادرة المقعد',onPressed:busy?null:()=>send(m,'leave'),
          icon:const Icon(Icons.logout,color:Colors.white)),
        Expanded(child:InkWell(onTap:busy?null:(){
          if(ready&&mine>=0){send(m,'start');}
          else if(mine<0&&!ready){send(m,'join',seat:players.indexOf(null));}
          else{send(m,'refresh');}
        },child:Container(height:45,alignment:Alignment.center,decoration:BoxDecoration(
          borderRadius:BorderRadius.circular(25),border:Border.all(color:Colors.white54),
          gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,
            colors:ready?const [Color(0xffffdf87),Color(0xffed9a0e)]:const [_mint,Color(0xff00a996)])),
          child:Text(busy?'…':ready?(mine>=0?'ابدأ اللعب ▶':'المقاعد مكتملة • تحديث'):mine<0?'انضم  ＋':'بانتظار اللاعبين',
            style:TextStyle(fontSize:21,color:ready?_ink:Colors.white,fontWeight:FontWeight.w900))))),
      ])),
    ]);
  }
  Widget person()=>const ColoredBox(color:Color(0xff254455),child:Icon(Icons.person,color:Colors.white));
  Widget card(int c,{VoidCallback? tap,bool dim=false}){
    final s=c~/8;
    return InkWell(onTap:tap,child:Container(width:43,height:59,alignment:Alignment.center,
      decoration:BoxDecoration(color:dim?Colors.white54:Colors.white,borderRadius:BorderRadius.circular(6),
        border:Border.all(color:tap!=null?_gold:Colors.black26,width:2)),
      child:Text('${_ranks[c%8]}\n${_symbols[s]}',textAlign:TextAlign.center,
        style:TextStyle(fontSize:20,height:1.1,fontWeight:FontWeight.w900,color:s.isOdd?Colors.red.shade800:Colors.black))));
  }
  Widget match(_Data m,_Data own,int mine){
    final phase=m['phase'],turn=m['turn'] as int,names=m['names'] as List;
    final bid=phase=='bid',done=phase=='round'||phase=='end';
    final myTurn=mine==turn&&!busy&&own['revision']==m['revision'];
    final cards=List<int>.from(own['cards'] as List? ?? [])..sort();
    final allowed=own['allowed'] as List? ?? [];
    final trick=m['trick'] as List;
    final played=trick.isEmpty?m['last'] as List:trick;
    final trump=m['trump'] as int,proposal=m['proposal'] as int;
    final seconds=((m['deadline'] as int)-DateTime.now().millisecondsSinceEpoch)~/1000;
    final contract=bid?'شراء ${m["lap"]}':trump<0?'صن':'حكم ${_symbols[trump]}';
    final score=m['score'] as List;
    final winner=(score[0] as int)>(score[1] as int)?0:1;
    Widget action(String text,String key,[int? choice])=>TextButton(onPressed:busy?null:()=>send(m,key,value:choice),
      style:TextButton.styleFrom(foregroundColor:_gold,minimumSize:const Size(44,36),padding:const EdgeInsets.symmetric(horizontal:6)),
      child:Text(text,style:const TextStyle(fontWeight:FontWeight.bold)));
    return Stack(fit:StackFit.expand,children:[
      ValueListenableBuilder(valueListenable:themeBoard('baloot'),builder:(_,bytes,child)=>bytes==null?
        Image.asset('assets/games/room-baloot.webp',fit:BoxFit.cover):Image.memory(bytes,fit:BoxFit.cover)),
      ColoredBox(color:Colors.black54,child:Column(mainAxisAlignment:MainAxisAlignment.spaceEvenly,children:[
        Text(done?(phase=='end'?'🏆 فاز ${names[winner]} و${names[winner+2]}':m['log'] as String):
          '$contract • دور ${names[turn]} • ${seconds<0?0:seconds} ث',maxLines:1,overflow:TextOverflow.ellipsis,
          style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold,fontSize:16)),
        if(bid)card(m['up'] as int)
        else Row(mainAxisAlignment:MainAxisAlignment.spaceEvenly,children:[
          for(final x in played)Column(children:[card(x['c'] as int),
            SizedBox(width:83,child:Text(names[x['p']] as String,textAlign:TextAlign.center,
              overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontSize:12)))]),
        ]),
        Text(bid?(proposal>=0?'${names[proposal]} طلب الحكم':m['log'] as String):
          '${trick.isEmpty&&played.isNotEmpty?"آخر أكلة • ":""}${m["ann"]}',maxLines:1,overflow:TextOverflow.ellipsis,
          style:const TextStyle(color:_gold,fontSize:12)),
        if(mine>=0 && !done)Text('خويك: ${names[(mine+2)%4]} • رصيد فريقك: ${score[mine%2]}',
          maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontSize:12)),
        if(mine>=0&&!done)Row(mainAxisAlignment:MainAxisAlignment.spaceEvenly,children:[
          for(final c in cards)card(c,dim:myTurn&&!bid&&!allowed.contains(c),
            tap:myTurn&&!bid&&allowed.contains(c)?()=>send(m,'play',value:c):null),
        ]),
        Row(mainAxisAlignment:MainAxisAlignment.center,children:[
          if(mine>=0)IconButton(tooltip:'مغادرة المباراة',onPressed:busy?null:()async{
            final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
              title:const Text('مغادرة المباراة وإعادة الطاولة للانتظار؟'),
              actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),
                TextButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('مغادرة'))]));
            if(yes==true&&mounted)send(m,'leave');
          },icon:const Icon(Icons.logout,color:Colors.white)),
          if(done&&mine>=0)action(phase=='end'?'صكّة جديدة':'التوزيع التالي','start')
          else if(done&&mine<0)action('تحديث المقاعد','refresh')
          else if(bid&&myTurn)...[
            action('صن','bid',-1),
            if(m['lap']==1&& (proposal<0||proposal==mine))
              action(proposal==mine?'تأكيد حكم':'حكم','bid',(m['up'] as int)~/8),
            if(m['lap']==2)for(int s=0;s<4;s++)
              if(s!=(m['up'] as int)~/8)action(_symbols[s],'bid',s),
            if(proposal!=mine)action('بس','bid',-2),
          ]else if(!done&&seconds<0)action('تحرير المقعد المتأخر','timeout')
          else Text(mine<0?'مشاهدة':myTurn?'ارمِ ورقتك':'بانتظار اللعب',style:const TextStyle(color:Colors.white)),
        ]),
      ])),
    ]);
  }
}
