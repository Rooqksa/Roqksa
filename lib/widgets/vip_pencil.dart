import 'dart:convert';
import 'page_colors.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const _gold=Color(0xFFF2CD8A);

class VipPencils extends StatefulWidget {
  const VipPencils({super.key,required this.child, this.testing=false});
  final Widget child;
  final bool testing;
  @override
  State<VipPencils> createState()=>_VipPencilsState();
}

class _VipPencilsState extends State<VipPencils>{
  Map<String,String> labels=const {};
  String? owner;
  bool editing=false;
  bool get canEdit{
    if(widget.testing)return false;
    final uid=FirebaseAuth.instance.currentUser?.uid;
    return uid!=null && (uid==owner ||
      context.getInheritedWidgetOfExactType<PageColorsScope>()?.isOwner==true);
  }
  @override
  void initState(){
    super.initState();
    if(!widget.testing) load();
  }
  Future<void> load() async {
    try{await request(null,null);}catch(_){
      if(!mounted)return;
      final token=await FirebaseAuth.instance.currentUser?.getIdTokenResult();
      if(mounted && token?.claims?['roqksaOwner']==true){
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content:const Text('تعذّر تحميل تعديلات VIP'),
          action:SnackBarAction(label:'إعادة المحاولة',onPressed:load)));
      }
    }
  }
  Future<void> request(String? key,String? value) async {
    final user=FirebaseAuth.instance.currentUser;
    if(user==null||key!=null&&!canEdit)throw StateError('المالك فقط');
    final token=await user.getIdToken();
    final res=await http.post(Uri.https('roqksa-agora.j222j2222.workers.dev','/vip/labels'),
      headers:{'Authorization':'Bearer $token','Content-Type':'application/json'},
      body:jsonEncode({'action':key==null?'read':'save','key':key,'value':value,'previous':labels[key]}))
      .timeout(const Duration(seconds:15));
    if(!mounted||FirebaseAuth.instance.currentUser?.uid!=user.uid)return;
    if(res.statusCode==409)throw StateError('تغيّر النص. أعد فتح الصفحة قبل الحفظ.');
    if(res.statusCode!=200)throw StateError('تعذّر الحفظ. تحقق من الاتصال وصلاحية المالك.');
    final data=jsonDecode(utf8.decode(res.bodyBytes)) as Map<String,dynamic>;
    setState((){
      owner=data['owner']==true?user.uid:null;
      labels=Map<String,String>.from(data['labels'] as Map);
    });
  }
  Future<void> edit(String key,String original) async {
    if(editing||!canEdit)return;
    editing=true;
    final initial=labels[key]??original;
    var draft=initial;
    final long=key=='rules';
    bool saving=false;
    String? error;
    try{
      await showDialog<void>(context:context,barrierDismissible:false,builder:(dialog)=>
        StatefulBuilder(builder:(ctx,update){
          Future<void> save(String? text) async {
            if(saving||text!=null&&text.trim().isEmpty)return;
            update((){saving=true;error=null;});
            try{
              await request(key,text?.trim());
              if(ctx.mounted)Navigator.pop(ctx);
            }catch(e){
              if(ctx.mounted)update((){saving=false;error=e is StateError?e.message:'تعذّر الحفظ. حاول مرة أخرى.';});
            }
          }
          return Directionality(textDirection:TextDirection.rtl,child:AlertDialog(
            title:const Text('تعديل VIP للجميع'),
            content:SingleChildScrollView(child:TextFormField(initialValue:initial,
              enabled:!saving,autofocus:true,maxLength:long?1600:100,maxLines:long?8:1,
              decoration:InputDecoration(errorText:error,hintText:original),
              onChanged:(v)=>update(()=>draft=v))),
            actions:[
              if(labels.containsKey(key))TextButton(onPressed:saving?null:()=>save(null),child:const Text('استعادة الأصل')),
              TextButton(onPressed:saving?null:()=>Navigator.pop(ctx),child:const Text('إلغاء')),
              FilledButton(onPressed:saving||draft.trim().isEmpty?null:()=>save(draft),
                child:Text(saving?'جارٍ الحفظ…':'حفظ')),
            ]));
        }));
    }finally{editing=false;}
  }
  @override
  Widget build(BuildContext context){
    final scope=PageColorsScope.of(context);
    final allowed=!widget.testing && (scope?.isOwner==true || canEdit);
    return VipCopy(labels:labels,edit:allowed?edit:null,child:widget.child);
  }
}

class VipCopy extends InheritedWidget {
  const VipCopy({super.key,required this.labels,required this.edit,required super.child});
  final Map<String,String> labels;
  final void Function(String,String)? edit;
  static VipCopy? of(BuildContext context)=>context.dependOnInheritedWidgetOfExactType<VipCopy>();
  static bool owner(BuildContext context)=>of(context)?.edit!=null;
  static String read(BuildContext context,String id,String fallback)=>of(context)?.labels[id]??fallback;
  @override
  bool updateShouldNotify(VipCopy old)=>labels!=old.labels||edit!=old.edit;
}

class VipPen extends StatelessWidget{
  const VipPen(this.id,this.original,{super.key,this.action,this.tooltip});
  final String id,original;
  final VoidCallback? action;
  final String? tooltip;
  @override
  Widget build(BuildContext context){
    final edit=VipCopy.of(context)?.edit;
    if(edit==null)return const SizedBox.shrink();
    return Tooltip(message:tooltip??'تعديل $original',child:Material(color:_gold,shape:const CircleBorder(),
      child:InkWell(customBorder:const CircleBorder(),onTap:action??()=>edit(id,original),
        child:const Padding(padding:EdgeInsets.all(6),child:Icon(Icons.edit_rounded,size:14,color:Color(0xFF241903))))));
  }
}

class VipLabel extends StatelessWidget{
  const VipLabel(this.id,this.original,{super.key,this.style,this.textAlign,this.suffix='',this.fit=false});
  final String id,original,suffix;
  final TextStyle? style;
  final TextAlign? textAlign;
  final bool fit;
  @override
  Widget build(BuildContext context){
    final value=VipCopy.read(context,id,original)+suffix;
    final text=Text(value,style:style,textAlign:textAlign);
    final owner=VipCopy.owner(context);
    if(fit){
      final label=FittedBox(fit:BoxFit.scaleDown,child:text);
      return owner?Row(mainAxisSize:MainAxisSize.min,children:[Flexible(child:label),const SizedBox(width:4),VipPen(id,original)]):label;
    }
    if(!owner)return text;
    return Text.rich(TextSpan(children:[TextSpan(text:'$value '),
      WidgetSpan(alignment:PlaceholderAlignment.middle,child:VipPen(id,original))]),style:style,textAlign:textAlign);
  }
}
